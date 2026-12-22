#!/usr/bin/env python3
"""
Portable HD Art Sheet Processor for Chronicles of S.
Implements chroma keying (exterior + interior punch + despill + RGB edge bleed),
gutter/CC sprite-sheet slicing, 2x2 seamless tile harmonization/border-locking,
and .png.import mipmap verification.

Dependencies: Pillow, numpy (install via: pip install pillow numpy)
"""

from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path
import re
import sys
from typing import Iterable, List, Optional, Tuple

try:
    import numpy as np
    from PIL import Image
except ImportError as exc:
    missing = getattr(exc, "name", None) or str(exc)
    sys.stderr.write(
        f"[ERROR] Missing required Python package ({missing}).\n"
        "Install dependencies with:\n"
        "  pip install pillow numpy\n"
    )
    sys.exit(2)


def parse_wh(spec: str) -> Tuple[int, int]:
    m = re.fullmatch(r"\s*(\d+)\s*[xX×,]\s*(\d+)\s*", spec)
    if not m:
        raise argparse.ArgumentTypeError(f"Expected WxH dimensions (e.g. 256x256), got '{spec}'")
    w, h = int(m.group(1)), int(m.group(2))
    if w <= 0 or h <= 0:
        raise argparse.ArgumentTypeError(f"Dimensions must be positive, got '{spec}'")
    return w, h


def bleed_edge_rgb_into_transparent(arr: np.ndarray, iterations: int = 3) -> np.ndarray:
    """Propagate RGB from opaque border pixels into alpha==0 neighbors to eliminate mipmap/bilinear fringes."""
    out = arr.copy()
    alpha = out[..., 3]
    valid = alpha > 8
    rgb = out[..., :3].astype(np.float32)

    for _ in range(max(1, iterations)):
        need = ~valid
        if not np.any(need):
            break
        acc = np.zeros_like(rgb)
        cnt = np.zeros(alpha.shape, dtype=np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                src_y0 = max(0, -dy)
                src_y1 = alpha.shape[0] - max(0, dy)
                src_x0 = max(0, -dx)
                src_x1 = alpha.shape[1] - max(0, dx)
                dst_y0 = max(0, dy)
                dst_y1 = alpha.shape[0] - max(0, -dy)
                dst_x0 = max(0, dx)
                dst_x1 = alpha.shape[1] - max(0, -dx)

                v_slice = valid[src_y0:src_y1, src_x0:src_x1]
                rgb_slice = rgb[src_y0:src_y1, src_x0:src_x1]
                acc[dst_y0:dst_y1, dst_x0:dst_x1][v_slice] += rgb_slice[v_slice]
                cnt[dst_y0:dst_y1, dst_x0:dst_x1][v_slice] += 1.0

        fill_mask = need & (cnt > 0.0)
        if not np.any(fill_mask):
            break
        rgb[fill_mask] = acc[fill_mask] / cnt[fill_mask, None]
        valid = valid | fill_mask

    out[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
    out[alpha == 0, 3] = 0
    return out


def detect_key_color(arr: np.ndarray) -> str:
    h, w, _ = arr.shape
    pts = [
        arr[0, 0, :3],
        arr[0, w - 1, :3],
        arr[h - 1, 0, :3],
        arr[h - 1, w - 1, :3],
    ]
    med = np.median(np.stack(pts, axis=0), axis=0)
    r, g, b = float(med[0]), float(med[1]), float(med[2])
    if g > max(r, b) + 25.0:
        return "green"
    if min(r, b) > g + 25.0:
        return "magenta"
    return "green" if g >= min(r, b) else "magenta"


def _chroma_masks(rgb: np.ndarray, key: str) -> Tuple[np.ndarray, np.ndarray]:
    """Return (strict_interior_mask, relaxed_exterior_mask)."""
    r = rgb[..., 0].astype(np.int32)
    g = rgb[..., 1].astype(np.int32)
    b = rgb[..., 2].astype(np.int32)
    if key == "green":
        strict = (g > 110) & ((g - np.maximum(r, b)) > 36) & (b < 145)
        relaxed = (g > 90) & ((g - np.maximum(r, b)) > 20) & (b < 165)
    elif key == "magenta":
        strict = (r > 135) & (b > 135) & ((np.minimum(r, b) - g) > 42)
        relaxed = (r > 110) & (b > 110) & ((np.minimum(r, b) - g) > 22)
    else:
        raise ValueError(f"Unsupported key color: {key}")
    return strict, relaxed


def _exterior_flood_fill(candidate: np.ndarray) -> np.ndarray:
    h, w = candidate.shape
    visited = np.zeros((h, w), dtype=bool)
    q: deque[Tuple[int, int]] = deque()

    for x in range(w):
        if candidate[0, x] and not visited[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if candidate[h - 1, x] and not visited[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(1, h - 1):
        if candidate[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if candidate[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        if cy > 0 and candidate[cy - 1, cx] and not visited[cy - 1, cx]:
            visited[cy - 1, cx] = True
            q.append((cy - 1, cx))
        if cy + 1 < h and candidate[cy + 1, cx] and not visited[cy + 1, cx]:
            visited[cy + 1, cx] = True
            q.append((cy + 1, cx))
        if cx > 0 and candidate[cy, cx - 1] and not visited[cy, cx - 1]:
            visited[cy, cx - 1] = True
            q.append((cy, cx - 1))
        if cx + 1 < w and candidate[cy, cx + 1] and not visited[cy, cx + 1]:
            visited[cy, cx + 1] = True
            q.append((cy, cx + 1))
    return visited


def _dilate_bool(mask: np.ndarray) -> np.ndarray:
    h, w = mask.shape
    out = mask.copy()
    out[1:, :] |= mask[:-1, :]
    out[:-1, :] |= mask[1:, :]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out


def key_sprite_array(
    arr: np.ndarray,
    key: str = "auto",
    interior_punch: bool = True,
    soft_ramp: bool = False,
) -> np.ndarray:
    out = arr.copy()
    if out.shape[2] == 3:
        alpha = np.full(out.shape[:2], 255, dtype=np.uint8)
        out = np.dstack([out, alpha])

    resolved_key = detect_key_color(out) if key == "auto" else key
    strict_mask, relaxed_mask = _chroma_masks(out[..., :3], resolved_key)
    already_transparent = out[..., 3] == 0
    exterior = _exterior_flood_fill(relaxed_mask | already_transparent)

    bg_mask = exterior | (strict_mask if interior_punch else False)
    alpha_f = out[..., 3].astype(np.float32) / 255.0
    alpha_f[bg_mask] = 0.0

    edge_band = _dilate_bool(bg_mask) & (~bg_mask)
    r = out[..., 0].astype(np.float32)
    g = out[..., 1].astype(np.float32)
    b = out[..., 2].astype(np.float32)

    if soft_ramp:
        ramp_band = _dilate_bool(edge_band) & (~bg_mask)
        if resolved_key == "green":
            dom = g - np.maximum(r, b)
            frac = np.clip(1.0 - (dom - 10.0) / 28.0, 0.0, 1.0)
        else:
            dom = np.minimum(r, b) - g
            frac = np.clip(1.0 - (dom - 12.0) / 32.0, 0.0, 1.0)
        alpha_f[ramp_band] = np.minimum(alpha_f[ramp_band], frac[ramp_band])

    # Edge despill
    despill_mask = edge_band | (alpha_f < 0.99)
    if resolved_key == "green":
        cap_g = np.maximum(r, b)
        g = np.where(despill_mask & (g > cap_g), cap_g, g)
    else:
        cap_rb = g + 8.0
        r = np.where(despill_mask & (r > cap_rb) & (b > cap_rb), cap_rb, r)
        b = np.where(despill_mask & (r > cap_rb) & (b > cap_rb), cap_rb, b)

    out[..., 0] = np.clip(np.round(r), 0, 255).astype(np.uint8)
    out[..., 1] = np.clip(np.round(g), 0, 255).astype(np.uint8)
    out[..., 2] = np.clip(np.round(b), 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(np.round(alpha_f * 255.0), 0, 255).astype(np.uint8)
    out = bleed_edge_rgb_into_transparent(out, iterations=3)
    return out


def resize_rgba_lanczos(img: Image.Image, target_wh: Tuple[int, int]) -> Image.Image:
    arr = np.asarray(img.convert("RGBA"), dtype=np.uint8)
    bled = bleed_edge_rgb_into_transparent(arr, iterations=3)
    pil_bled = Image.fromarray(bled, mode="RGBA")
    resized = pil_bled.resize(target_wh, Image.Resampling.LANCZOS)
    arr_after = bleed_edge_rgb_into_transparent(np.asarray(resized, dtype=np.uint8), iterations=2)
    return Image.fromarray(arr_after, mode="RGBA")


def cmd_key_sprite(args: argparse.Namespace) -> int:
    in_path = Path(args.input)
    if not in_path.is_file():
        sys.stderr.write(f"[ERROR] Input file not found: {in_path}\n")
        return 1

    img = Image.open(in_path).convert("RGBA")
    arr = np.asarray(img, dtype=np.uint8)
    keyed = key_sprite_array(
        arr,
        key=args.key,
        interior_punch=not args.no_interior_punch,
        soft_ramp=args.soft_ramp,
    )
    out_img = Image.fromarray(keyed, mode="RGBA")

    if args.size is not None:
        out_img = resize_rgba_lanczos(out_img, args.size)
    elif args.max_dim is not None and args.max_dim > 0:
        w, h = out_img.size
        scale = float(args.max_dim) / float(max(w, h))
        nw = max(1, int(round(w * scale)))
        nh = max(1, int(round(h * scale)))
        out_img = resize_rgba_lanczos(out_img, (nw, nh))

    if args.canvas is not None:
        cw, ch = args.canvas
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        ow, oh = out_img.size
        if ow > cw or oh > ch:
            fit = min(cw / max(1, ow), ch / max(1, oh))
            out_img = resize_rgba_lanczos(
                out_img, (max(1, int(round(ow * fit))), max(1, int(round(oh * fit))))
            )
            ow, oh = out_img.size
        canvas.alpha_composite(out_img, ((cw - ow) // 2, (ch - oh) // 2))
        arr_c = bleed_edge_rgb_into_transparent(np.asarray(canvas, dtype=np.uint8), iterations=2)
        out_img = Image.fromarray(arr_c, mode="RGBA")

    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_img.save(out_path, format="PNG")
    print(f"OK key-sprite -> {out_path} ({out_img.size[0]}x{out_img.size[1]} RGBA)")
    return 0


def _find_gutter_cuts(proj: np.ndarray, count: int, total_len: int) -> Optional[List[int]]:
    """Find count-1 empty-gutter cut positions near evenly spaced dividers."""
    cuts = [0]
    window = max(6, int(round(total_len / max(1, count) * 0.25)))
    for i in range(1, count):
        nom = int(round(i * total_len / count))
        lo = max(cuts[-1] + 2, nom - window)
        hi = min(total_len - 2, nom + window)
        if lo >= hi:
            return None
        seg = proj[lo:hi]
        zeros = np.where(seg == 0)[0]
        if len(zeros) == 0:
            return None
        # Choose zero index closest to nominal divider
        best_idx = int(zeros[np.argmin(np.abs((lo + zeros) - nom))])
        cuts.append(lo + best_idx)
    cuts.append(total_len)
    return cuts


def _label_connected_components(mask: np.ndarray) -> Tuple[np.ndarray, List[Tuple[float, float, int, int, int, int]]]:
    """8-connected component labeling using BFS; returns (labels, stats[(cx, cy, x0, y0, x1, y1)])."""
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    stats: List[Tuple[float, float, int, int, int, int]] = []
    cur = 0
    for y in range(h):
        for x in range(w):
            if not mask[y, x] or labels[y, x] != 0:
                continue
            cur += 1
            q: deque[Tuple[int, int]] = deque([(y, x)])
            labels[y, x] = cur
            sx = sy = cnt = 0
            x0 = x1 = x
            y0 = y1 = y
            while q:
                cy, cx = q.popleft()
                sx += cx
                sy += cy
                cnt += 1
                if cx < x0:
                    x0 = cx
                if cx > x1:
                    x1 = cx
                if cy < y0:
                    y0 = cy
                if cy > y1:
                    y1 = cy
                for ny in range(max(0, cy - 1), min(h, cy + 2)):
                    for nx in range(max(0, cx - 1), min(w, cx + 2)):
                        if mask[ny, nx] and labels[ny, nx] == 0:
                            labels[ny, nx] = cur
                            q.append((ny, nx))
            stats.append((sx / cnt, sy / cnt, x0, y0, x1 + 1, y1 + 1))
    return labels, stats


def _extract_cells(
    arr: np.ndarray, cols: int, rows: int, mode: str
) -> List[Optional[np.ndarray]]:
    h, w, _ = arr.shape
    alpha_mask = arr[..., 3] > 12

    if mode == "fixed":
        x_cuts = [int(round(i * w / cols)) for i in range(cols + 1)]
        y_cuts = [int(round(i * h / rows)) for i in range(rows + 1)]
        return [arr[y_cuts[r]:y_cuts[r + 1], x_cuts[c]:x_cuts[c + 1]] for r in range(rows) for c in range(cols)]

    if mode in ("gutter", "auto"):
        col_proj = np.sum(alpha_mask, axis=0)
        row_proj = np.sum(alpha_mask, axis=1)
        x_cuts = _find_gutter_cuts(col_proj, cols, w)
        y_cuts = _find_gutter_cuts(row_proj, rows, h)
        if x_cuts is not None and y_cuts is not None:
            return [arr[y_cuts[r]:y_cuts[r + 1], x_cuts[c]:x_cuts[c + 1]] for r in range(rows) for c in range(cols)]
        if mode == "gutter":
            raise RuntimeError("Could not find clean empty gutters for all grid dividers; try --mode cc or fixed.")

    # Connected-component mode on 2x downsampled mask
    small_mask_img = Image.fromarray((alpha_mask.astype(np.uint8) * 255), mode="L").resize(
        (max(1, w // 2), max(1, h // 2)), Image.Resampling.NEAREST
    )
    small_mask = np.asarray(small_mask_img) > 127
    labels_s, stats = _label_connected_components(small_mask)
    if not stats:
        return [None] * (cols * rows)

    cell_w_nom = w / float(cols)
    cell_h_nom = h / float(rows)

    # Upsample labels back to full resolution
    labels_full = np.asarray(
        Image.fromarray(labels_s.astype(np.int32), mode="I").resize((w, h), Image.Resampling.NEAREST)
    )
    cells: List[Optional[np.ndarray]] = [None] * (cols * rows)
    cell_masks: List[List[int]] = [[] for _ in range(cols * rows)]
    for comp_idx, (cx_s, cy_s, _x0, _y0, _x1, _y1) in enumerate(stats, start=1):
        cx = cx_s * 2.0
        cy = cy_s * 2.0
        c_idx = min(cols - 1, max(0, int(cx / cell_w_nom)))
        r_idx = min(rows - 1, max(0, int(cy / cell_h_nom)))
        cell_masks[r_idx * cols + c_idx].append(comp_idx)

    for idx, comp_ids in enumerate(cell_masks):
        if not comp_ids:
            continue
        sel = np.isin(labels_full, comp_ids) & alpha_mask
        ys, xs = np.where(sel)
        if len(xs) == 0:
            continue
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        sub = arr[y0:y1, x0:x1].copy()
        sub_mask = sel[y0:y1, x0:x1]
        sub[~sub_mask, 3] = 0
        cells[idx] = bleed_edge_rgb_into_transparent(sub, iterations=2)
    return cells


def _fit_cell_into_target(
    cell_arr: Optional[np.ndarray], target_wh: Tuple[int, int], margin: int
) -> Image.Image:
    tw, th = target_wh
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    if cell_arr is None or cell_arr.size == 0:
        return canvas
    ys, xs = np.where(cell_arr[..., 3] > 8)
    if len(xs) == 0:
        return canvas
    crop = cell_arr[int(ys.min()):int(ys.max()) + 1, int(xs.min()):int(xs.max()) + 1]
    crop = bleed_edge_rgb_into_transparent(crop, iterations=2)
    crop_img = Image.fromarray(crop, mode="RGBA")
    cw, ch = crop_img.size
    avail_w = max(1, tw - 2 * margin)
    avail_h = max(1, th - 2 * margin)
    scale = min(avail_w / max(1, cw), avail_h / max(1, ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    if (nw, nh) != (cw, ch):
        crop_img = resize_rgba_lanczos(crop_img, (nw, nh))
    canvas.alpha_composite(crop_img, ((tw - nw) // 2, (th - nh) // 2))
    bled = bleed_edge_rgb_into_transparent(np.asarray(canvas, dtype=np.uint8), iterations=2)
    return Image.fromarray(bled, mode="RGBA")


def cmd_slice_grid(args: argparse.Namespace) -> int:
    in_path = Path(args.input)
    if not in_path.is_file():
        sys.stderr.write(f"[ERROR] Input file not found: {in_path}\n")
        return 1

    img = Image.open(in_path).convert("RGBA")
    arr = np.asarray(img, dtype=np.uint8)
    if args.key != "none":
        arr = key_sprite_array(arr, key=args.key, interior_punch=True, soft_ramp=args.soft_ramp)

    cells = _extract_cells(arr, args.cols, args.rows, args.mode)
    if args.cell_size is not None:
        tw, th = args.cell_size
    else:
        tw = max(1, arr.shape[1] // args.cols)
        th = max(1, arr.shape[0] // args.rows)

    fitted: List[Image.Image] = [_fit_cell_into_target(c, (tw, th), args.margin) for c in cells]

    if args.out_dir:
        out_dir = Path(args.out_dir)
        out_dir.mkdir(parents=True, exist_ok=True)
        for idx, frame in enumerate(fitted):
            frame.save(out_dir / f"{args.prefix}_{idx:02d}.png", format="PNG")
        print(f"OK slice-grid -> {len(fitted)} frames in {out_dir} ({tw}x{th} RGBA)")

    if args.out or not args.out_dir:
        out_sheet_path = Path(args.out) if args.out else in_path.with_name(f"{in_path.stem}_packed.png")
        out_sheet_path.parent.mkdir(parents=True, exist_ok=True)
        sheet = Image.new("RGBA", (tw * args.cols, th * args.rows), (0, 0, 0, 0))
        for idx, frame in enumerate(fitted):
            r = idx // args.cols
            c = idx % args.cols
            sheet.alpha_composite(frame, (c * tw, r * th))
        sheet_arr = bleed_edge_rgb_into_transparent(np.asarray(sheet, dtype=np.uint8), iterations=2)
        Image.fromarray(sheet_arr, mode="RGBA").save(out_sheet_path, format="PNG")
        print(f"OK slice-grid -> {out_sheet_path} ({tw * args.cols}x{th * args.rows} RGBA)")
    return 0


def _detrend_vertical(tile_rgb: np.ndarray) -> np.ndarray:
    """Remove subtle linear top-to-bottom illumination gradient while preserving mean color."""
    f = tile_rgb.astype(np.float32)
    h = f.shape[0]
    y = np.linspace(-1.0, 1.0, h, dtype=np.float32)[:, None]
    out = f.copy()
    for ch in range(3):
        row_mean = f[..., ch].mean(axis=1)
        slope = float(np.dot(y[:, 0], row_mean - row_mean.mean()) / max(1e-6, float(np.dot(y[:, 0], y[:, 0]))))
        out[..., ch] -= y * slope
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def _harmonize_to_base(tile_rgb: np.ndarray, base_rgb: np.ndarray) -> np.ndarray:
    t = tile_rgb.astype(np.float32)
    b = base_rgb.astype(np.float32)
    out = t.copy()
    for ch in range(3):
        t_mean = float(t[..., ch].mean())
        b_mean = float(b[..., ch].mean())
        t_std = max(1.0, float(t[..., ch].std()))
        b_std = max(1.0, float(b[..., ch].std()))
        ratio = float(np.clip(b_std / t_std, 0.78, 1.28))
        out[..., ch] = (t[..., ch] - t_mean) * ratio + b_mean
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def _make_seamless_tile(tile_rgb: np.ndarray, border: int) -> np.ndarray:
    if border <= 0:
        return tile_rgb
    f = tile_rgb.astype(np.float32)
    h, w, _ = f.shape
    b = min(border, h // 4, w // 4)
    if b <= 0:
        return tile_rgb

    # Horizontal wrap blend
    orig_h = f.copy()
    for i in range(b):
        alpha = 0.5 * (1.0 - i / float(b))
        # Blend left col i with right col w-1-i
        l_col = orig_h[:, i]
        r_col = orig_h[:, w - 1 - i]
        avg = l_col * (1.0 - alpha) + r_col * alpha
        avg_r = r_col * (1.0 - alpha) + l_col * alpha
        f[:, i] = avg
        f[:, w - 1 - i] = avg_r

    # Vertical wrap blend
    orig_v = f.copy()
    for i in range(b):
        alpha = 0.5 * (1.0 - i / float(b))
        t_row = orig_v[i, :]
        b_row = orig_v[h - 1 - i, :]
        f[i, :] = t_row * (1.0 - alpha) + b_row * alpha
        f[h - 1 - i, :] = b_row * (1.0 - alpha) + t_row * alpha

    return np.clip(np.round(f), 0, 255).astype(np.uint8)


def _lock_variant_border(tile_rgb: np.ndarray, base_rgb: np.ndarray, border: int) -> np.ndarray:
    if border <= 0:
        return tile_rgb
    h, w, _ = tile_rgb.shape
    b = min(border, h // 4, w // 4)
    if b <= 0:
        return tile_rgb
    out = tile_rgb.astype(np.float32)
    base = base_rgb.astype(np.float32)
    yy, xx = np.ogrid[:h, :w]
    dist_edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    w_base = np.clip(1.0 - (dist_edge.astype(np.float32) / float(b)), 0.0, 1.0)[..., None]
    out = base * w_base + out * (1.0 - w_base)
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def cmd_process_tile_2x2(args: argparse.Namespace) -> int:
    in_path = Path(args.input)
    if not in_path.is_file():
        sys.stderr.write(f"[ERROR] Input file not found: {in_path}\n")
        return 1

    img = Image.open(in_path).convert("RGB")
    w, h = img.size
    hw, hh = w // 2, h // 2
    ts = args.tile_size

    quads: List[np.ndarray] = []
    for gy in range(2):
        for gx in range(2):
            crop = img.crop((gx * hw, gy * hh, (gx + 1) * hw, (gy + 1) * hh))
            if crop.size != (ts, ts):
                crop = crop.resize((ts, ts), Image.Resampling.LANCZOS)
            arr = np.asarray(crop, dtype=np.uint8)
            if not args.no_detrend:
                arr = _detrend_vertical(arr)
            quads.append(arr)

    base = _make_seamless_tile(quads[0], args.border)
    processed: List[np.ndarray] = [base]
    for q in quads[1:]:
        if not args.no_harmonize:
            q = _harmonize_to_base(q, base)
        q = _make_seamless_tile(q, args.border)
        q = _lock_variant_border(q, base, args.border)
        processed.append(q)

    atlas = Image.new("RGBA", (ts * 2, ts * 2), (0, 0, 0, 255))
    for idx, q in enumerate(processed):
        gx = idx % 2
        gy = idx // 2
        q_rgba = np.dstack([q, np.full((ts, ts), 255, dtype=np.uint8)])
        atlas.paste(Image.fromarray(q_rgba, mode="RGBA"), (gx * ts, gy * ts))

    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_path, format="PNG")
    print(f"OK process-tile-2x2 -> {out_path} ({ts * 2}x{ts * 2} RGBA, tile={ts}px, border={args.border}px)")
    return 0


def _iter_pngs(targets: Iterable[Path], recursive: bool) -> List[Path]:
    found: List[Path] = []
    for t in targets:
        if t.is_file() and t.suffix.lower() == ".png":
            found.append(t)
        elif t.is_dir():
            it = t.rglob("*.png") if recursive else t.glob("*.png")
            found.extend(sorted(p for p in it if p.is_file()))
    return found


def _update_import_mipmaps(imp_path: Path) -> bool:
    txt = imp_path.read_text(encoding="utf-8")
    if re.search(r"(?m)^mipmaps/generate\s*=\s*true\b", txt):
        return False
    if re.search(r"(?m)^mipmaps/generate\s*=", txt):
        new_txt = re.sub(r"(?m)^mipmaps/generate\s*=.*$", "mipmaps/generate=true", txt)
    elif "[params]" in txt:
        new_txt = txt.replace("[params]", "[params]\n\nmipmaps/generate=true", 1)
    else:
        new_txt = txt.rstrip() + "\n\n[params]\n\nmipmaps/generate=true\n"
    imp_path.write_text(new_txt, encoding="utf-8")
    return True


def cmd_ensure_import(args: argparse.Namespace) -> int:
    targets = [Path(p) for p in args.paths]
    pngs = _iter_pngs(targets, args.recursive)
    if not pngs:
        sys.stderr.write("[ERROR] No PNG files found for the given path(s).\n")
        return 1

    issues = 0
    fixed = 0
    for png in pngs:
        with Image.open(png) as im:
            w, h = im.size
            mode = im.mode
        if mode not in ("RGB", "RGBA"):
            print(f"[WARN] Indexed/non-24bit PNG mode={mode}: {png}")
            issues += 1
        if max(w, h) >= 64:
            imp = Path(str(png) + ".import")
            if not imp.is_file():
                print(f"[MISSING_IMPORT] >=64px PNG ({w}x{h}) lacks .import sidecar: {png}")
                issues += 1
            else:
                txt = imp.read_text(encoding="utf-8")
                has_mip = bool(re.search(r"(?m)^mipmaps/generate\s*=\s*true\b", txt))
                if not has_mip:
                    if args.fix:
                        if _update_import_mipmaps(imp):
                            fixed += 1
                            print(f"[FIXED] Enabled mipmaps/generate=true on {imp}")
                    else:
                        print(f"[MISSING_MIPMAPS] {imp} ({w}x{h})")
                        issues += 1

    print(f"ensure-import checked={len(pngs)} fixed={fixed} issues={issues}")
    if args.strict and issues > 0:
        return 1
    return 0


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(
        prog="process_art_sheet.py",
        description="Chronicles of S portable HD sprite & tile processor (Pillow + numpy).",
    )
    sub = p.add_subparsers(dest="command", required=True)

    p_key = sub.add_parser("key-sprite", help="Key chroma background + interior holes, despill, edge bleed, resize.")
    p_key.add_argument("input", help="Input raw sprite PNG path.")
    p_key.add_argument("-o", "--output", required=True, help="Output 24-bit RGBA PNG path.")
    p_key.add_argument("--key", choices=["auto", "green", "magenta"], default="auto", help="Chroma key color.")
    p_key.add_argument("--size", type=parse_wh, default=None, help="Exact Lanczos target size WxH (e.g. 256x256).")
    p_key.add_argument("--max-dim", type=int, default=None, help="Scale longest edge to N pixels proportionally.")
    p_key.add_argument("--canvas", type=parse_wh, default=None, help="Center result onto transparent WxH canvas.")
    p_key.add_argument("--soft-ramp", action="store_true", help="Use fractional anti-aliased alpha ramp for nets/meshes.")
    p_key.add_argument("--no-interior-punch", action="store_true", help="Only flood-fill exterior background.")
    p_key.set_defaults(func=cmd_key_sprite)

    p_slice = sub.add_parser("slice-grid", help="Gutter-aware / connected-component spritesheet slicer.")
    p_slice.add_argument("input", help="Input spritesheet PNG path.")
    p_slice.add_argument("--cols", type=int, required=True, help="Grid columns (e.g. 4 or 8).")
    p_slice.add_argument("--rows", type=int, required=True, help="Grid rows (e.g. 1, 2, or 3).")
    p_slice.add_argument("--mode", choices=["auto", "gutter", "cc", "fixed"], default="auto", help="Slicing strategy.")
    p_slice.add_argument("--key", choices=["none", "auto", "green", "magenta"], default="none", help="Optional chroma key.")
    p_slice.add_argument("--soft-ramp", action="store_true", help="Soft alpha ramp when keying.")
    p_slice.add_argument("--cell-size", type=parse_wh, default=None, help="Output cell WxH (e.g. 256x256).")
    p_slice.add_argument("--margin", type=int, default=8, help="Padding inside each cell when fitting (default: 8).")
    p_slice.add_argument("--out", default=None, help="Packed output spritesheet PNG path.")
    p_slice.add_argument("--out-dir", default=None, help="Optional directory to write individual frame PNGs.")
    p_slice.add_argument("--prefix", default="frame", help="Filename prefix for --out-dir frames.")
    p_slice.set_defaults(func=cmd_slice_grid)

    p_tile = sub.add_parser("process-tile-2x2", help="Detrend, harmonize, and 4px-border-lock a 2x2 seamless tile atlas.")
    p_tile.add_argument("input", help="Input full-bleed 2x2 tile sheet PNG path.")
    p_tile.add_argument("-o", "--output", required=True, help="Output 2x2 RGBA atlas PNG path.")
    p_tile.add_argument("--tile-size", type=int, default=256, help="Size per tile quadrant (default: 256 -> 512x512 atlas).")
    p_tile.add_argument("--border", type=int, default=4, help="Seamless border lock width in pixels (default: 4).")
    p_tile.add_argument("--no-detrend", action="store_true", help="Disable vertical illumination detrending.")
    p_tile.add_argument("--no-harmonize", action="store_true", help="Disable color harmonization to (0,0).")
    p_tile.set_defaults(func=cmd_process_tile_2x2)

    p_imp = sub.add_parser("ensure-import", help="Verify/fix .png.import mipmaps/generate=true and RGBA mode.")
    p_imp.add_argument("paths", nargs="+", help="PNG files or directories to check.")
    p_imp.add_argument("--recursive", action="store_true", help="Recurse into subdirectories.")
    p_imp.add_argument("--fix", action="store_true", help="Update existing .png.import files with mipmaps/generate=true.")
    p_imp.add_argument("--strict", action="store_true", help="Exit non-zero if any missing .import/mipmap/mode issue exists.")
    p_imp.set_defaults(func=cmd_ensure_import)

    return p


def main(argv: Optional[List[str]] = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    return int(args.func(args))


if __name__ == "__main__":
    sys.exit(main())
