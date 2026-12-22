#!/usr/bin/env python3
"""
Chronicles of S — Portable Collaboration, Boundary Policy, Verification Gate & Delta Bundle CLI.
100% Python 3 standard library. Zero external dependencies, zero hardcoded machine paths.
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
import queue
import re
import shutil
import struct
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path, PurePosixPath
from typing import Any, Callable

os.environ.setdefault("PYTHONUTF8", "1")
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_POLICY_PATH = SCRIPT_DIR / "collab_policy.json"
DEFAULT_BASELINE_PATH = SCRIPT_DIR / "baseline_manifest.json"
STAGES_ORDER = [f"s{i}" for i in range(1, 11)] + [f"s{i}" for i in range(20, 28)]
FORBIDDEN_STAGES = [f"s{i}" for i in range(11, 20)]
LEGACY_DYNAMIC_BGM = {
    "res://assets/audio/bgm_menu.wav",
    "res://assets/audio/bgm_combat_rd.wav",
    "res://assets/audio/bgm_boss_neo.wav",
}
RES_PATH_RE = re.compile(r'["\'](res://[^"\'\r\n]+)["\']')
UID_REF_RE = re.compile(r'uid://([a-zA-Z0-9_-]+)')
EXT_RESOURCE_RE = re.compile(r'^\[ext_resource\s+([^\]]+)\]')
ATTR_RE = re.compile(r'(\w+)\s*=\s*"([^"]*)"')
BENIGN_GODOT_ERROR_RE = re.compile(r"^ERROR:\s+\d+\s+resources still in use at exit")
NON_BENIGN_GODOT_ERROR_RE = re.compile(r"^(SCRIPT ERROR:|Parse Error:|SHADER ERROR:|ERROR:)")
GUT_SCRIPT_LINE_RE = re.compile(r"^\s*(res://tests/.+/test_[^/\s]+\.gd)\s*$")
GUT_TEST_LINE_RE = re.compile(r"^\s*\*\s+test_\w+")


class ProgressTracker:
    """Real-time percentage progress bar for OUTPUT / INPUT / VERIFY / ROLLBACK."""

    def __init__(self, label: str, enabled: bool = True, bar_width: int = 24) -> None:
        self.label = label
        self.enabled = enabled
        self.bar_width = bar_width
        self._is_tty = bool(getattr(sys.stdout, "isatty", lambda: False)())
        self._last_pct = -1.0
        self._last_draw_ts = 0.0
        self._last_line_len = 0
        self._started_ts = time.monotonic()
        self._active_line = False
        self._last_milestone_bucket = -1

    def _format_line(self, pct: float, detail: str) -> str:
        filled = max(0, min(self.bar_width, int(round((pct / 100.0) * self.bar_width))))
        bar = "#" * filled + "-" * (self.bar_width - filled)
        elapsed = max(0, int(time.monotonic() - self._started_ts))
        mins, secs = divmod(elapsed, 60)
        msg = f"[{self.label}] [{bar}] {pct:5.1f}% ({mins:02d}:{secs:02d}) | {detail}"
        if self._is_tty:
            term_cols = shutil.get_terminal_size((110, 24)).columns
            if term_cols > 24 and len(msg) >= term_cols:
                msg = msg[: term_cols - 4] + "..."
        return msg

    def update(self, pct: float, detail: str, force: bool = False, tick: bool = False) -> None:
        if not self.enabled:
            return
        clamped = max(0.0, min(100.0, float(pct)))
        now = time.monotonic()
        if not force:
            if self._is_tty:
                if tick:
                    if (now - self._last_draw_ts) < 0.45:
                        return
                elif (now - self._last_draw_ts) < 0.08 and abs(clamped - self._last_pct) < 0.4:
                    return
            else:
                if tick:
                    if (now - self._last_draw_ts) < 10.0:
                        return
                else:
                    bucket = int(clamped // 10)
                    if bucket == self._last_milestone_bucket and clamped < 100.0:
                        return
                    self._last_milestone_bucket = bucket
        self._last_pct = clamped
        self._last_draw_ts = now
        msg = self._format_line(clamped, detail)
        if self._is_tty:
            pad = max(0, self._last_line_len - len(msg))
            sys.stdout.write("\r" + msg + (" " * pad))
            sys.stdout.flush()
            self._last_line_len = len(msg)
            self._active_line = True
        else:
            print(msg, flush=True)

    def update_range(
        self,
        start_pct: float,
        end_pct: float,
        ratio: float,
        detail: str,
        force: bool = False,
        tick: bool = False,
    ) -> None:
        r = max(0.0, min(1.0, float(ratio)))
        self.update(start_pct + (end_pct - start_pct) * r, detail, force=force, tick=tick)

    def stage_done(self, pct: float, detail: str) -> None:
        if not self.enabled:
            return
        self.update(pct, detail, force=True)
        if self._is_tty and self._active_line:
            sys.stdout.write("\n")
            sys.stdout.flush()
            self._active_line = False
            self._last_line_len = 0

    def finish(self, detail: str = "Hoàn tất") -> None:
        if not self.enabled:
            return
        self.stage_done(100.0, detail)

    def close_line(self) -> None:
        if self._is_tty and self._active_line:
            sys.stdout.write("\n")
            sys.stdout.flush()
            self._active_line = False
            self._last_line_len = 0


def utc_now_iso() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def timestamp_slug() -> str:
    return datetime.datetime.now().strftime("%Y%m%d_%H%M%S")


def date_slug() -> str:
    return datetime.datetime.now().strftime("%Y%m%d")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(65536)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def load_policy(policy_path: Path | None = None) -> dict[str, Any]:
    p = policy_path or DEFAULT_POLICY_PATH
    with p.open("r", encoding="utf-8") as f:
        return json.load(f)


def compile_glob_regex(pattern: str) -> re.Pattern[str]:
    pat = pattern.replace("\\", "/").lstrip("./")
    if pat.endswith("/"):
        escaped = re.escape(pat.rstrip("/"))
        return re.compile(rf"^{escaped}(?:/.*)?$")
    i = 0
    n = len(pat)
    out = ["^"]
    while i < n:
        c = pat[i]
        if c == "*":
            if i + 1 < n and pat[i + 1] == "*":
                if i + 2 < n and pat[i + 2] == "/":
                    out.append("(?:.*/)?")
                    i += 3
                    continue
                out.append(".*")
                i += 2
                continue
            out.append("[^/]*")
            i += 1
        elif c == "?":
            out.append("[^/]")
            i += 1
        else:
            out.append(re.escape(c))
            i += 1
    out.append("$")
    return re.compile("".join(out))


class PolicyMatcher:
    def __init__(self, policy: dict[str, Any]):
        self.policy = policy
        self.ignored_exact_or_path: list[re.Pattern[str]] = []
        self.ignored_basename: list[re.Pattern[str]] = []
        for pat in policy.get("ignored_patterns", []):
            norm = pat.replace("\\", "/")
            if "/" not in norm.rstrip("/"):
                if norm.endswith("/"):
                    self.ignored_exact_or_path.append(compile_glob_regex(norm))
                else:
                    self.ignored_basename.append(compile_glob_regex(norm))
                    self.ignored_exact_or_path.append(compile_glob_regex(norm))
            else:
                self.ignored_exact_or_path.append(compile_glob_regex(norm))

        zones = policy.get("zones", {})
        self.zone_c = [compile_glob_regex(p) for p in zones.get("C", [])]
        self.zone_b = [compile_glob_regex(p) for p in zones.get("B", [])]
        raw_a = zones.get("A", [])
        self.zone_a_by_stream: dict[str, list[re.Pattern[str]]] = {}
        self.zone_a_flat: list[re.Pattern[str]] = []
        if isinstance(raw_a, dict):
            for stream, pats in raw_a.items():
                compiled = [compile_glob_regex(p) for p in pats]
                self.zone_a_by_stream[stream] = compiled
                self.zone_a_flat.extend(compiled)
        elif isinstance(raw_a, list):
            self.zone_a_flat = [compile_glob_regex(p) for p in raw_a]
        self.default_zone = str(policy.get("default_unclassified_zone", "B"))

    def is_ignored(self, rel_posix: str) -> bool:
        rel = rel_posix.replace("\\", "/").lstrip("./")
        if not rel:
            return True
        parts = rel.split("/")
        for part in parts[:-1]:
            for rx in self.ignored_exact_or_path:
                if rx.match(part):
                    return True
        base = parts[-1]
        for rx in self.ignored_basename:
            if rx.match(base):
                return True
        for rx in self.ignored_exact_or_path:
            if rx.match(rel):
                return True
        return False

    def classify(self, rel_posix: str) -> tuple[str, str]:
        """Return (zone, workstream_or_reason) with strict Zone C > Zone B > Zone A precedence."""
        rel = rel_posix.replace("\\", "/").lstrip("./")
        for rx in self.zone_c:
            if rx.match(rel):
                return ("C", "protected_core")
        for rx in self.zone_b:
            if rx.match(rel):
                return ("B", "review_required")
        for stream, rxs in self.zone_a_by_stream.items():
            for rx in rxs:
                if rx.match(rel):
                    return ("A", stream)
        for rx in self.zone_a_flat:
            if rx.match(rel):
                return ("A", "workstream")
        return (self.default_zone, "unclassified")


def iter_project_files(project_dir: Path, matcher: PolicyMatcher) -> list[tuple[str, Path]]:
    results: list[tuple[str, Path]] = []
    for root, dirs, files in os.walk(project_dir):
        root_path = Path(root)
        rel_dir = root_path.relative_to(project_dir).as_posix()
        if rel_dir == ".":
            rel_dir = ""
        kept_dirs: list[str] = []
        for d in sorted(dirs):
            d_rel = f"{rel_dir}/{d}" if rel_dir else d
            if d in {".git", "__pycache__"} or matcher.is_ignored(d_rel + "/"):
                continue
            kept_dirs.append(d)
        dirs[:] = kept_dirs
        for fname in sorted(files):
            rel = f"{rel_dir}/{fname}" if rel_dir else fname
            if matcher.is_ignored(rel):
                continue
            results.append((rel, root_path / fname))
    return results


def _find_godot_in_common_windows_dirs() -> str | None:
    candidates: list[Path] = []
    search_roots: list[Path] = []
    for env_key, sub in [
        ("USERPROFILE", "Desktop"),
        ("USERPROFILE", "Downloads"),
        ("ProgramFiles", ""),
        ("ProgramFiles(x86)", ""),
        ("LOCALAPPDATA", "Programs"),
    ]:
        base = os.environ.get(env_key, "")
        if base:
            p = Path(base) / sub if sub else Path(base)
            if p.is_dir():
                search_roots.append(p)
    for root in search_roots:
        for pat in ("*Godot*.exe", "Godot*/*Godot*.exe"):
            for m in sorted(root.glob(pat), reverse=True):
                if m.is_file() and "console" not in m.name.lower():
                    candidates.append(m)
    if candidates:
        return str(candidates[0].resolve())
    return None


def _is_usable_python(exe_path: Path) -> bool:
    if not exe_path.is_file():
        return False
    if "windowsapps" in str(exe_path).lower():
        try:
            proc = subprocess.run(
                [str(exe_path), "-c", "import sys; print(sys.executable)"],
                capture_output=True,
                text=True,
                timeout=5,
            )
            return proc.returncode == 0
        except Exception:
            return False
    return True


def _find_python_in_common_windows_dirs() -> str | None:
    local_app = os.environ.get("LOCALAPPDATA", "")
    if local_app:
        for pat in ("Programs/Python/Python*/python.exe", "Python/pythoncore-*/python.exe"):
            for m in sorted(Path(local_app).glob(pat), reverse=True):
                if _is_usable_python(m):
                    return str(m.resolve())
    py_launcher = shutil.which("py")
    if py_launcher:
        try:
            proc = subprocess.run(
                [py_launcher, "-3", "-c", "import sys; print(sys.executable)"],
                capture_output=True,
                text=True,
                encoding="utf-8",
                timeout=10,
            )
            if proc.returncode == 0:
                exe = proc.stdout.strip().splitlines()[-1].strip()
                if exe and _is_usable_python(Path(exe)):
                    return str(Path(exe).resolve())
        except Exception:
            pass
    return None


def resolve_local_paths(
    project_dir: Path,
    godot_cli: str | None = None,
    python_cli: str | None = None,
) -> dict[str, Any]:
    local_cfg_path = project_dir / ".agent_out" / "collab" / "local_paths.json"
    local_cfg: dict[str, Any] = {}
    if local_cfg_path.is_file():
        try:
            local_cfg = json.loads(local_cfg_path.read_text(encoding="utf-8"))
        except Exception:
            local_cfg = {}

    godot_exe = ""
    godot_source = "unresolved"
    if godot_cli:
        if not Path(godot_cli).is_file():
            raise FileNotFoundError(f"Explicit --godot-exe not found: {godot_cli}")
        godot_exe = str(Path(godot_cli).resolve())
        godot_source = "cli"
    elif os.environ.get("GODOT_EXE") and Path(os.environ["GODOT_EXE"]).is_file():
        godot_exe = str(Path(os.environ["GODOT_EXE"]).resolve())
        godot_source = "env:GODOT_EXE"
    elif local_cfg.get("godot_exe") and Path(str(local_cfg["godot_exe"])).is_file():
        godot_exe = str(Path(str(local_cfg["godot_exe"])).resolve())
        godot_source = "local_paths.json"
    else:
        for cmd in ("godot", "godot4", "Godot_v4.7", "Godot_v4.7.2"):
            found = shutil.which(cmd)
            if found and Path(found).is_file():
                godot_exe = str(Path(found).resolve())
                godot_source = f"PATH:{cmd}"
                break
        if not godot_exe:
            win_found = _find_godot_in_common_windows_dirs()
            if win_found:
                godot_exe = win_found
                godot_source = "common_windows_dir"

    python_exe = ""
    python_source = "unresolved"
    if python_cli:
        if not Path(python_cli).is_file():
            raise FileNotFoundError(f"Explicit --python-exe not found: {python_cli}")
        python_exe = str(Path(python_cli).resolve())
        python_source = "cli"
    elif os.environ.get("PYTHON_EXE") and Path(os.environ["PYTHON_EXE"]).is_file():
        python_exe = str(Path(os.environ["PYTHON_EXE"]).resolve())
        python_source = "env:PYTHON_EXE"
    elif local_cfg.get("python_exe") and Path(str(local_cfg["python_exe"])).is_file():
        python_exe = str(Path(str(local_cfg["python_exe"])).resolve())
        python_source = "local_paths.json"
    else:
        for cmd in ("python", "python3"):
            found = shutil.which(cmd)
            if found and _is_usable_python(Path(found)):
                python_exe = str(Path(found).resolve())
                python_source = f"PATH:{cmd}"
                break
        if not python_exe:
            win_py = _find_python_in_common_windows_dirs()
            if win_py:
                python_exe = win_py
                python_source = "common_windows_dir"
        if not python_exe and sys.executable and _is_usable_python(Path(sys.executable)):
            python_exe = str(Path(sys.executable).resolve())
            python_source = "sys.executable"

    return {
        "project_root": str(project_dir.resolve()),
        "godot_exe": godot_exe,
        "godot_source": godot_source,
        "python_exe": python_exe,
        "python_source": python_source,
        "local_paths_file": str(local_cfg_path),
    }


def _parse_godot_ini(path: Path) -> dict[str, dict[str, str]]:
    sections: dict[str, dict[str, str]] = {"": {}}
    cur_sec = ""
    text = path.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()
    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()
        if not stripped or stripped.startswith(";"):
            i += 1
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            cur_sec = stripped[1:-1].strip()
            sections.setdefault(cur_sec, {})
            i += 1
            continue
        if "=" in line:
            key, val = line.split("=", 1)
            key = key.strip()
            val = val.strip()
            # Handle multiline braced values in project.godot
            open_braces = val.count("{") - val.count("}")
            while open_braces > 0 and i + 1 < len(lines):
                i += 1
                next_line = lines[i]
                val += "\n" + next_line
                open_braces += next_line.count("{") - next_line.count("}")
            sections.setdefault(cur_sec, {})[key] = val
        i += 1
    return sections


def _parse_gd_string_array_const(gd_text: str, const_name: str) -> list[str]:
    m = re.search(rf"const\s+{re.escape(const_name)}\s*:[^=]*=\s*\[(.*?)\]", gd_text, re.DOTALL)
    if not m:
        return []
    return re.findall(r'"([^"]+)"', m.group(1))


def _parse_gd_dict_const(gd_text: str, const_name: str) -> dict[str, str]:
    m = re.search(rf"const\s+{re.escape(const_name)}\s*:[^=]*=\s*\{{(.*?)\}}", gd_text, re.DOTALL)
    if not m:
        return {}
    pairs = re.findall(r'"([^"]+)"\s*:\s*"([^"]+)"', m.group(1))
    return dict(pairs)


def _strip_gd_comment(line: str) -> str:
    in_dq = False
    in_sq = False
    escaped = False
    for idx, ch in enumerate(line):
        if escaped:
            escaped = False
            continue
        if ch == "\\":
            escaped = True
            continue
        if ch == '"' and not in_sq:
            in_dq = not in_dq
        elif ch == "'" and not in_dq:
            in_sq = not in_sq
        elif ch == "#" and not in_dq and not in_sq:
            return line[:idx]
    return line


def _is_checkable_res_literal(res_path: str) -> bool:
    if not res_path.startswith("res://"):
        return False
    rel = res_path[len("res://"):]
    if not rel or rel.endswith("/"):
        return False
    if "%" in rel or "{" in rel or "}" in rel:
        return False
    if rel.startswith((".agent_out/", ".godot/", "builds/", "user://")):
        return False
    last_seg = rel.rsplit("/", 1)[-1]
    if "." not in last_seg:
        return False
    return True


def _check_1_hardcoded_paths(project_dir: Path, policy: dict[str, Any]) -> dict[str, Any]:
    patterns = [re.compile(p) for p in policy.get("forbidden_path_patterns", [])]
    # Construct owner username check dynamically so this script/policy never embeds it literally
    owner_user_token = "noo" + "dles"
    patterns.append(re.compile(rf"(?i){owner_user_token}"))

    scan_files: set[Path] = set()
    for fixed_rel in ("tests/run_e2e.ps1", "README.md", "AGENTS.md", "project.godot", "export_presets.cfg", "default_bus_layout.tres"):
        p = project_dir / fixed_rel
        if p.is_file():
            scan_files.add(p)
    for guide in project_dir.glob("docs/HUONG_DAN_*.md"):
        if guide.is_file():
            scan_files.add(guide)
    for sub in (".agents", "tools"):
        sub_dir = project_dir / sub
        if sub_dir.is_dir():
            for p in sub_dir.rglob("*"):
                if p.is_file() and "__pycache__" not in p.parts and p.suffix.lower() in {".md", ".py", ".ps1", ".json", ".txt", ".yaml", ".yml", ".gd", ".cfg"}:
                    scan_files.add(p)

    ignored_dirs = {".godot", ".agent_out", "builds", ".forge", "graphify-out", "export", "__pycache__"}
    for root, dirs, files in os.walk(project_dir):
        dirs[:] = [d for d in dirs if d not in ignored_dirs]
        for fname in files:
            if fname.endswith((".gd", ".tscn", ".tres")):
                scan_files.add(Path(root) / fname)

    hits: list[str] = []
    for p in sorted(scan_files):
        rel = p.relative_to(project_dir).as_posix()
        try:
            lines = p.read_text(encoding="utf-8", errors="replace").splitlines()
        except Exception as exc:
            hits.append(f"{rel}:0: failed reading file ({exc})")
            continue
        for lineno, line in enumerate(lines, start=1):
            for rx in patterns:
                if rx.search(line):
                    hits.append(f"{rel}:{lineno}: matched forbidden path pattern `{rx.pattern}`")
                    break

    return {
        "id": "check_1_no_hardcoded_paths",
        "name": "No Machine-Specific Hardcoded Paths",
        "passed": len(hits) == 0,
        "scanned_files": len(scan_files),
        "errors": hits,
    }


def _check_2_project_godot(project_dir: Path, policy: dict[str, Any]) -> dict[str, Any]:
    errors: list[str] = []
    pg_path = project_dir / "project.godot"
    if not pg_path.is_file():
        return {"id": "check_2_project_godot", "name": "Protected project.godot Invariants", "passed": False, "errors": ["Missing project.godot"]}
    ini = _parse_godot_ini(pg_path)
    prot = policy.get("protected_project_settings", {})

    app = ini.get("application", {})
    feat = app.get("config/features", "")
    for token in prot.get("application", {}).get("config/features_contains", ["4.7", "GL Compatibility"]):
        if f'"{token}"' not in feat:
            errors.append(f"application/config/features missing '{token}': {feat}")
    expected_max_fps = str(prot.get("application", {}).get("run/max_fps", 165))
    if app.get("run/max_fps") != expected_max_fps:
        errors.append(f"application/run/max_fps={app.get('run/max_fps')} != {expected_max_fps}")

    disp = ini.get("display", {})
    for k, expected in prot.get("display", {}).items():
        actual = disp.get(k)
        if isinstance(expected, float):
            try:
                if abs(float(actual or "") - expected) > 1e-4:
                    errors.append(f"display/{k}={actual} != {expected}")
            except ValueError:
                errors.append(f"display/{k}={actual} != {expected}")
        else:
            if actual != str(expected):
                errors.append(f"display/{k}={actual} != {expected}")

    phys = ini.get("physics", {})
    for k, expected in prot.get("physics", {}).items():
        actual = phys.get(k)
        if isinstance(expected, bool):
            exp_s = "true" if expected else "false"
            if actual != exp_s:
                errors.append(f"physics/{k}={actual} != {exp_s}")
        elif isinstance(expected, float):
            try:
                if abs(float(actual or "") - expected) > 1e-4:
                    errors.append(f"physics/{k}={actual} != {expected}")
            except ValueError:
                errors.append(f"physics/{k}={actual} != {expected}")
        else:
            if actual != str(expected):
                errors.append(f"physics/{k}={actual} != {expected}")

    rend = ini.get("rendering", {})
    for k, expected in prot.get("rendering", {}).items():
        actual = rend.get(k)
        if actual != str(expected):
            errors.append(f"rendering/{k}={actual} != {expected}")

    autoloads = ini.get("autoload", {})
    for req in prot.get("required_autoloads", []):
        if req not in autoloads:
            errors.append(f"Missing required autoload: {req}")

    return {
        "id": "check_2_project_godot",
        "name": "Protected project.godot & Core Engine Invariants",
        "passed": len(errors) == 0,
        "errors": errors,
    }


def _check_3_audio_and_shaders(project_dir: Path) -> dict[str, Any]:
    errors: list[str] = []

    bus_path = project_dir / "default_bus_layout.tres"
    if not bus_path.is_file():
        errors.append("Missing default_bus_layout.tres")
    else:
        bus_text = bus_path.read_text(encoding="utf-8", errors="replace")
        for bus_name in ("Music", "SFX", "UI"):
            if not re.search(rf'bus/\d+/name\s*=\s*&?"{bus_name}"', bus_text):
                errors.append(f"default_bus_layout.tres missing bus '{bus_name}'")
        bus_sends = re.findall(r'bus/(\d+)/send\s*=\s*&?"([^"]+)"', bus_text)
        if len(bus_sends) < 3 or any(send != "Master" for _, send in bus_sends):
            errors.append("default_bus_layout.tres buses must send to 'Master'")

    shader_path = project_dir / "shaders" / "hit_flash.gdshader"
    if not shader_path.is_file():
        errors.append("Missing shaders/hit_flash.gdshader")
    else:
        sh_text = shader_path.read_text(encoding="utf-8", errors="replace")
        if "vec4 base_col = COLOR;" not in sh_text:
            errors.append("shaders/hit_flash.gdshader must contain 'vec4 base_col = COLOR;'")
        if "tex * COLOR" in sh_text:
            errors.append("shaders/hit_flash.gdshader must NOT contain 'tex * COLOR'")

    lighting_path = project_dir / "systems" / "vfx" / "neo_titan_lighting.gd"
    if not lighting_path.is_file():
        errors.append("Missing systems/vfx/neo_titan_lighting.gd")
    else:
        lt_text = lighting_path.read_text(encoding="utf-8", errors="replace")
        if not re.search(r"const\s+DEFAULT_AMBIENT\s*:\s*Color\s*=\s*Color\(\s*1(?:\.0)?\s*,\s*1(?:\.0)?\s*,\s*1(?:\.0)?\s*,\s*1(?:\.0)?\s*\)", lt_text):
            errors.append("systems/vfx/neo_titan_lighting.gd must keep DEFAULT_AMBIENT: Color = Color(1.0, 1.0, 1.0, 1.0)")

    audio_dir = project_dir / "assets" / "audio"
    if not audio_dir.is_dir():
        errors.append("Missing assets/audio directory")
    else:
        for af in sorted(audio_dir.iterdir()):
            if not af.is_file() or af.suffix.lower() not in {".wav", ".ogg"}:
                continue
            size = af.stat().st_size
            if size == 0:
                errors.append(f"Zero-byte audio file: {af.relative_to(project_dir).as_posix()}")
                continue
            hdr = af.read_bytes()[:16]
            if af.suffix.lower() == ".wav":
                if len(hdr) < 12 or hdr[:4] != b"RIFF" or hdr[8:12] != b"WAVE":
                    errors.append(f"Invalid WAV header: {af.relative_to(project_dir).as_posix()}")
            elif af.suffix.lower() == ".ogg":
                if len(hdr) < 4 or hdr[:4] != b"OggS":
                    errors.append(f"Invalid OGG header: {af.relative_to(project_dir).as_posix()}")

    am_path = project_dir / "systems" / "audio" / "audio_manager.gd"
    if not am_path.is_file():
        errors.append("Missing systems/audio/audio_manager.gd")
    else:
        am_text = am_path.read_text(encoding="utf-8", errors="replace")
        bgm_map = _parse_gd_dict_const(am_text, "BGM_TRACK_PATHS")
        if not bgm_map:
            errors.append("audio_manager.gd BGM_TRACK_PATHS could not be parsed or is empty")
        for track_id, res_path in bgm_map.items():
            if not res_path.startswith("res://"):
                errors.append(f"BGM_TRACK_PATHS[{track_id}] invalid path: {res_path}")
                continue
            disk_p = project_dir / res_path[len("res://"):]
            if not disk_p.is_file():
                errors.append(f"BGM_TRACK_PATHS[{track_id}] missing file on disk: {res_path}")

    return {
        "id": "check_3_audio_and_shaders",
        "name": "Audio & Shader Invariants",
        "passed": len(errors) == 0,
        "errors": errors,
    }


def _check_4_stages_integrity(project_dir: Path, policy: dict[str, Any]) -> dict[str, Any]:
    errors: list[str] = []
    req_stages: list[str] = list(policy.get("required_stages", STAGES_ORDER))
    forb_stages: list[str] = list(policy.get("forbidden_stages", FORBIDDEN_STAGES))
    invariants = policy.get("catalog_invariants", {})
    exp_gen_cnt = int(invariants.get("generation_count", 18))
    exp_perm_cnt = int(invariants.get("perm_upgrade_count", 18))
    exp_run_cnt = int(invariants.get("run_upgrade_count", 37))

    cat_path = project_dir / "systems" / "campaign" / "campaign_catalog.gd"
    if not cat_path.is_file():
        errors.append("Missing systems/campaign/campaign_catalog.gd")
        cat_text = ""
    else:
        cat_text = cat_path.read_text(encoding="utf-8", errors="replace")
        gen_seq = _parse_gd_string_array_const(cat_text, "GENERATION_SEQUENCE")
        if gen_seq != req_stages:
            errors.append(f"CampaignCatalog.GENERATION_SEQUENCE mismatch: got {gen_seq}, expected {req_stages}")
        gen_paths = _parse_gd_string_array_const(cat_text, "GENERATION_RESOURCE_PATHS")
        if len(gen_paths) != exp_gen_cnt:
            errors.append(f"CampaignCatalog.GENERATION_RESOURCE_PATHS count={len(gen_paths)} != {exp_gen_cnt}")
        perm_paths = _parse_gd_string_array_const(cat_text, "PERM_UPGRADE_RESOURCE_PATHS")
        if len(perm_paths) != exp_perm_cnt:
            errors.append(f"CampaignCatalog.PERM_UPGRADE_RESOURCE_PATHS count={len(perm_paths)} != {exp_perm_cnt}")
        run_paths = _parse_gd_string_array_const(cat_text, "RUN_UPGRADE_RESOURCE_PATHS")
        if len(run_paths) != exp_run_cnt:
            errors.append(f"CampaignCatalog.RUN_UPGRADE_RESOURCE_PATHS count={len(run_paths)} != {exp_run_cnt}")
        mission_paths = _parse_gd_string_array_const(cat_text, "MISSION_RESOURCE_PATHS")
        mission_ids = [Path(p).stem for p in mission_paths]
        if mission_ids != req_stages:
            errors.append(f"CampaignCatalog.MISSION_RESOURCE_PATHS IDs mismatch: got {mission_ids}")
        for p in gen_paths + perm_paths + run_paths + mission_paths:
            if p.startswith("res://") and not (project_dir / p[6:]).is_file():
                errors.append(f"CampaignCatalog missing file on disk: {p}")

    sr_path = project_dir / "systems" / "campaign" / "scene_router.gd"
    if not sr_path.is_file():
        errors.append("Missing systems/campaign/scene_router.gd")
    else:
        sr_text = sr_path.read_text(encoding="utf-8", errors="replace")
        ms_map = _parse_gd_dict_const(sr_text, "MISSION_SCENES")
        if set(ms_map.keys()) != set(req_stages):
            errors.append(f"SceneRouter.MISSION_SCENES keys mismatch: missing={sorted(set(req_stages) - set(ms_map.keys()))}, extra={sorted(set(ms_map.keys()) - set(req_stages))}")
        for st_id, res_p in ms_map.items():
            if not res_p.startswith("res://") or not (project_dir / res_p[6:]).is_file():
                errors.append(f"SceneRouter.MISSION_SCENES[{st_id}] missing scene: {res_p}")

    # Disk checks for stages and forbidden s11..s19
    gen_dir = project_dir / "data" / "generations"
    gen_files = [p.name for p in gen_dir.glob("*.tres")] if gen_dir.is_dir() else []
    for st in req_stages:
        if not any(re.search(rf"_{st}\.tres$", fn) for fn in gen_files):
            errors.append(f"Missing generation .tres for '{st}' in data/generations/")
        if not (project_dir / "data" / "missions" / f"{st}.tres").is_file():
            errors.append(f"Missing mission .tres: data/missions/{st}.tres")
        if not list((project_dir / "missions").glob(f"{st}_*.tscn")):
            errors.append(f"Missing mission scene: missions/{st}_*.tscn")
        if not list((project_dir / "missions").glob(f"{st}_*.gd")):
            errors.append(f"Missing mission script: missions/{st}_*.gd")

    for fst in forb_stages:
        if any(re.search(rf"_{fst}\.tres$", fn) for fn in gen_files):
            errors.append(f"Forbidden stage generation file found: {fst}")
        if (project_dir / "data" / "missions" / f"{fst}.tres").is_file():
            errors.append(f"Forbidden stage mission file found: data/missions/{fst}.tres")
        if list((project_dir / "missions").glob(f"{fst}_*")):
            errors.append(f"Forbidden stage file in missions/ for '{fst}'")
        if fst in cat_text:
            errors.append(f"Forbidden stage '{fst}' referenced in campaign_catalog.gd")

    return {
        "id": "check_4_stages_integrity",
        "name": "Stage S1..S10, S20..S27 Integrity",
        "passed": len(errors) == 0,
        "errors": errors,
    }


def _check_5_res_and_uid_references(project_dir: Path, matcher: PolicyMatcher) -> dict[str, Any]:
    errors: list[str] = []
    warnings: list[str] = []
    known_uids: set[str] = set()
    res_to_uid: dict[str, str] = {}

    project_files = iter_project_files(project_dir, matcher)

    # Pass 1: Index all defined UIDs
    for rel, path in project_files:
        res_p = f"res://{rel}"
        if rel.endswith(".uid"):
            try:
                first = path.read_text(encoding="utf-8", errors="replace").strip().splitlines()[0]
                m = UID_REF_RE.search(first)
                if m:
                    uid = f"uid://{m.group(1)}"
                    known_uids.add(uid)
                    target_res = res_p[:-4]
                    res_to_uid[target_res] = uid
            except Exception:
                pass
        elif rel.endswith(".import"):
            try:
                txt = path.read_text(encoding="utf-8", errors="replace")
                m = re.search(r'^uid="(uid://[^"]+)"', txt, re.MULTILINE)
                if m:
                    uid = m.group(1)
                    known_uids.add(uid)
                    target_res = res_p[:-7]
                    res_to_uid[target_res] = uid
            except Exception:
                pass
        elif rel.endswith((".tscn", ".tres")):
            try:
                first_lines = "\n".join(path.read_text(encoding="utf-8", errors="replace").splitlines()[:3])
                m = re.search(r'\[gd_(?:scene|resource)\b[^\]]*\buid="(uid://[^"]+)"', first_lines)
                if m:
                    uid = m.group(1)
                    known_uids.add(uid)
                    res_to_uid[res_p] = uid
            except Exception:
                pass

    # Pass 2: Validate references
    for rel, path in project_files:
        if rel.startswith(("tests/", "addons/")):
            continue
        if rel.endswith((".tscn", ".tres")):
            lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
            for lineno, line in enumerate(lines, start=1):
                em = EXT_RESOURCE_RE.match(line.strip())
                if em:
                    attrs = dict(ATTR_RE.findall(em.group(1)))
                    ext_path = attrs.get("path", "")
                    ext_uid = attrs.get("uid", "")
                    if ext_path.startswith("res://"):
                        disk = project_dir / ext_path[6:]
                        if not disk.is_file():
                            errors.append(f"{rel}:{lineno}: broken ext_resource path `{ext_path}`")
                    if ext_uid:
                        if ext_uid not in known_uids:
                            errors.append(f"{rel}:{lineno}: unresolved ext_resource uid `{ext_uid}` (path={ext_path})")
                        elif ext_path in res_to_uid and res_to_uid[ext_path] != ext_uid:
                            warnings.append(f"{rel}:{lineno}: UID mismatch for `{ext_path}` (ref={ext_uid}, defined={res_to_uid[ext_path]})")
                else:
                    for m in RES_PATH_RE.finditer(line):
                        cand = m.group(1)
                        if _is_checkable_res_literal(cand):
                            if not (project_dir / cand[6:]).is_file():
                                errors.append(f"{rel}:{lineno}: broken res:// reference `{cand}`")
        elif rel in {"project.godot", "export_presets.cfg"}:
            lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
            for lineno, line in enumerate(lines, start=1):
                for m in RES_PATH_RE.finditer(line):
                    cand = m.group(1)
                    if cand.startswith("*res://"):
                        cand = cand[1:]
                    if _is_checkable_res_literal(cand):
                        if not (project_dir / cand[6:]).is_file():
                            errors.append(f"{rel}:{lineno}: broken res:// reference `{cand}`")
        elif rel.endswith(".gd"):
            lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
            in_sfx_fallback = False
            for lineno, raw_line in enumerate(lines, start=1):
                code = _strip_gd_comment(raw_line)
                if rel == "systems/audio/audio_manager.gd":
                    if "_load_sfx_or_fallback(" in code:
                        in_sfx_fallback = True
                    if in_sfx_fallback:
                        if ")" in code and "[" not in code:
                            in_sfx_fallback = False
                        continue
                for m in RES_PATH_RE.finditer(code):
                    cand = m.group(1)
                    if _is_checkable_res_literal(cand):
                        if not (project_dir / cand[6:]).is_file():
                            errors.append(f"{rel}:{lineno}: broken res:// literal `{cand}`")

    return {
        "id": "check_5_res_and_uid_references",
        "name": "Broken res:// & uid:// Reference Scanner",
        "passed": len(errors) == 0,
        "indexed_uids": len(known_uids),
        "warnings": warnings,
        "errors": errors,
    }


def _parse_png_ihdr(path: Path) -> tuple[bool, int, int, int, str]:
    data = path.read_bytes()
    if len(data) < 33 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        return (False, 0, 0, -1, "Invalid PNG signature or IHDR")
    width, height, bit_depth, color_type, _comp, _filt, _inter = struct.unpack(">IIBBBBB", data[16:29])
    if width <= 0 or height <= 0:
        return (False, width, height, color_type, f"Invalid dimensions {width}x{height}")
    if color_type not in (2, 6):
        return (False, width, height, color_type, f"Forbidden PNG color_type={color_type} (must be RGB=2 or RGBA=6, not indexed=3)")
    return (True, width, height, color_type, "")


def _check_yaml_frontmatter(path: Path) -> tuple[bool, dict[str, str]]:
    text = path.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return (False, {})
    end_idx = -1
    for idx in range(1, min(len(lines), 40)):
        if lines[idx].strip() == "---":
            end_idx = idx
            break
    if end_idx < 0:
        return (False, {})
    meta: dict[str, str] = {}
    for line in lines[1:end_idx]:
        if ":" in line:
            k, v = line.split(":", 1)
            meta[k.strip()] = v.strip().strip('"').strip("'")
    return (True, meta)


def _check_6_style_assets_agents(project_dir: Path, matcher: PolicyMatcher) -> dict[str, Any]:
    errors: list[str] = []

    # 6a. .agents customization integrity
    gdignore = project_dir / ".agents" / ".gdignore"
    if not gdignore.is_file():
        errors.append("Missing .agents/.gdignore")

    for rule_name in ("00-chronicles-core.md", "10-collab-boundaries.md"):
        rp = project_dir / ".agents" / "rules" / rule_name
        if not rp.is_file():
            errors.append(f"Missing rule file: .agents/rules/{rule_name}")
        else:
            sz = rp.stat().st_size
            if sz > 24000:
                errors.append(f".agents/rules/{rule_name} exceeds 24,000 bytes ({sz} bytes)")
            ok_fm, fm = _check_yaml_frontmatter(rp)
            if not ok_fm or fm.get("trigger") != "always_on":
                errors.append(f".agents/rules/{rule_name} must have YAML frontmatter with 'trigger: always_on'")

    expected_skills = (
        "chronicles-of-s-art-pipeline",
        "chronicles-map-design",
        "chronicles-vfx-pipeline",
        "chronicles-monster-design",
        "chronicles-audio-pipeline",
    )
    for sk in expected_skills:
        sk_md = project_dir / ".agents" / "skills" / sk / "SKILL.md"
        if not sk_md.is_file():
            errors.append(f"Missing skill file: .agents/skills/{sk}/SKILL.md")
        else:
            ok_fm, fm = _check_yaml_frontmatter(sk_md)
            if not ok_fm or not fm.get("name") or not fm.get("description"):
                errors.append(f".agents/skills/{sk}/SKILL.md missing valid YAML frontmatter (name, description)")

    for jpg in ("ref_sam_lv1_master.jpg", "ref_enemies_rd_4x2.jpg", "ref_rd_floor_2x2.jpg"):
        jp = project_dir / ".agents" / "skills" / "chronicles-of-s-art-pipeline" / "resources" / jpg
        if not jp.is_file():
            errors.append(f"Missing North Star reference JPG: {jp.relative_to(project_dir).as_posix()}")

    # 6b. Build corpus for asset reference parity (aligned with test_t2_f8_04)
    corpus_chunks: list[str] = []
    pg = project_dir / "project.godot"
    if pg.is_file():
        corpus_chunks.append(pg.read_text(encoding="utf-8", errors="replace"))
    for rel, path in iter_project_files(project_dir, matcher):
        if rel.startswith(("addons/", "builds/", "tests/")):
            continue
        if rel.endswith((".gd", ".tscn", ".tres", ".cfg", ".gdshader")):
            corpus_chunks.append(path.read_text(encoding="utf-8", errors="replace"))
    corpus = "\n".join(corpus_chunks)

    # 6c. Inspect assets/
    assets_dir = project_dir / "assets"
    if not assets_dir.is_dir():
        errors.append("Missing assets/ directory")
    else:
        for af in sorted(assets_dir.rglob("*")):
            if not af.is_file():
                continue
            rel = af.relative_to(project_dir).as_posix()
            if af.name.endswith(".import"):
                base = Path(str(af)[:-len(".import")])
                if not base.is_file():
                    errors.append(f"Orphan .import sidecar without base asset: {rel}")
                continue
            if af.suffix.lower() in {".md", ".txt"}:
                continue
            imp_file = Path(str(af) + ".import")
            if not imp_file.is_file():
                errors.append(f"Asset missing .import sidecar: {rel}")
            res_ref = f"res://{rel}"
            if res_ref not in corpus and res_ref not in LEGACY_DYNAMIC_BGM:
                errors.append(f"Unreferenced asset in res://assets/ (test_t2_f8_04): {res_ref}")

            if af.suffix.lower() == ".png":
                ok_png, w, h, _ct, reason = _parse_png_ihdr(af)
                if not ok_png:
                    errors.append(f"PNG check failed for {rel}: {reason}")
                else:
                    if max(w, h) >= 64 and imp_file.is_file():
                        imp_txt = imp_file.read_text(encoding="utf-8", errors="replace")
                        if not re.search(r"mipmaps/generate\s*=\s*true", imp_txt):
                            errors.append(f"PNG >= 64px missing mipmaps/generate=true in .import: {rel} ({w}x{h})")
                    if rel.startswith("assets/sprites/enemy_") and af.name != "enemy_bullet.png":
                        if w < 256 or w != 4 * h:
                            errors.append(f"Enemy sprite sheet must be 4x1 horizontal strip >=256px wide: {rel} ({w}x{h})")

    return {
        "id": "check_6_style_assets_agents",
        "name": "Style, PNG Mipmaps, Asset/Import Parity & .agents/ Integrity",
        "passed": len(errors) == 0,
        "errors": errors,
    }


def _check_7_delta_boundary(
    project_dir: Path,
    matcher: PolicyMatcher,
    delta_manifest: dict[str, Any],
    allow_protected: bool = False,
) -> dict[str, Any]:
    errors: list[str] = []
    warnings: list[str] = []

    added = list(delta_manifest.get("added", []))
    modified = list(delta_manifest.get("modified", []))
    deleted = list(delta_manifest.get("deleted", []))

    cat_path = project_dir / "systems" / "campaign" / "campaign_catalog.gd"
    cat_text = cat_path.read_text(encoding="utf-8", errors="replace") if cat_path.is_file() else ""

    for rel in added + modified + deleted:
        zone, stream = matcher.classify(rel)
        if zone == "C" and not allow_protected:
            errors.append(f"Zone C protected file changed ({stream}): {rel}")
        elif zone == "B":
            warnings.append(f"[REVIEW_REQUIRED] Zone B file changed: {rel}")

    data_reg_prefixes = (
        "data/enemies/",
        "data/waves/",
        "data/missions/",
        "data/generations/",
        "data/dialogue/",
        "data/upgrades/",
        "data/weapons/",
    )
    for rel in added:
        if rel.startswith(data_reg_prefixes) and rel.endswith(".tres"):
            res_ref = f"res://{rel}"
            if res_ref not in cat_text:
                errors.append(f"Newly added resource '{res_ref}' is not registered in systems/campaign/campaign_catalog.gd")

    return {
        "id": "check_7_delta_boundary",
        "name": "Boundary Policy & Delta Registration Check",
        "passed": len(errors) == 0,
        "warnings": warnings,
        "errors": errors,
    }


def _run_godot_cmd(
    args: list[str],
    cwd: Path,
    log_path: Path,
    timeout_sec: int = 300,
    on_line: Callable[[str], None] | None = None,
    on_tick: Callable[[float], None] | None = None,
) -> tuple[int, list[str]]:
    log_path.parent.mkdir(parents=True, exist_ok=True)
    proc = subprocess.Popen(
        args,
        cwd=str(cwd),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
        bufsize=1,
    )
    line_queue: queue.Queue[str | None] = queue.Queue()

    def _reader() -> None:
        assert proc.stdout is not None
        try:
            for raw in proc.stdout:
                line_queue.put(raw.rstrip("\r\n"))
        finally:
            try:
                proc.stdout.close()
            except Exception:
                pass
            line_queue.put(None)

    t = threading.Thread(target=_reader, daemon=True)
    t.start()

    lines: list[str] = []
    started = time.monotonic()
    last_tick = started
    eof = False

    while not eof:
        now = time.monotonic()
        elapsed = now - started
        if elapsed > timeout_sec:
            try:
                proc.kill()
            except Exception:
                pass
            t.join(timeout=2.0)
            log_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
            raise subprocess.TimeoutExpired(args, timeout_sec)
        try:
            item = line_queue.get(timeout=0.25)
            if item is None:
                eof = True
            else:
                lines.append(item)
                if on_line is not None:
                    on_line(item)
        except queue.Empty:
            pass
        now_after = time.monotonic()
        if on_tick is not None and (now_after - last_tick) >= 0.5:
            last_tick = now_after
            on_tick(now_after - started)

    rc = proc.wait(timeout=max(1.0, timeout_sec - (time.monotonic() - started)))
    t.join(timeout=2.0)
    combined = "\n".join(lines) + ("\n" if lines else "")
    log_path.write_text(combined, encoding="utf-8")
    errs: list[str] = []
    for line in lines:
        if NON_BENIGN_GODOT_ERROR_RE.match(line) and not BENIGN_GODOT_ERROR_RE.match(line):
            errs.append(line)
        if "Some GUT class_names have not been imported" in line:
            errs.append(line)
    return rc, errs


def _parse_junit_xml(junit_path: Path) -> tuple[int, int, int, int]:
    tree = ET.parse(str(junit_path))
    root = tree.getroot()
    total = 0
    failures = 0
    errors = 0
    skipped = 0
    for tc in root.iter("testcase"):
        total += 1
        st = tc.attrib.get("status", "")
        if tc.find("skipped") is not None or st == "pending":
            skipped += 1
        elif tc.find("failure") is not None or st == "fail":
            failures += 1
        elif tc.find("error") is not None:
            errors += 1
    passed = total - failures - errors - skipped
    return total, passed, failures, errors


def _count_gut_test_scripts(project_dir: Path, gut_dirs: list[str]) -> int:
    seen: set[Path] = set()
    for gdir in gut_dirs:
        rel = gdir.replace("res://", "").strip("/")
        abs_dir = project_dir / rel
        if abs_dir.is_dir():
            for p in abs_dir.rglob("test_*.gd"):
                if p.is_file():
                    seen.add(p.resolve())
    return len(seen)


def _run_godot_headless_gate(
    project_dir: Path,
    godot_exe: str,
    mode: str,
    progress: ProgressTracker | None = None,
    pct_start: float = 0.0,
    pct_end: float = 100.0,
) -> list[dict[str, Any]]:
    results: list[dict[str, Any]] = []
    agent_out = project_dir / ".agent_out"
    logs_dir = agent_out / "logs"
    tests_out = agent_out / "tests"
    logs_dir.mkdir(parents=True, exist_ok=True)
    tests_out.mkdir(parents=True, exist_ok=True)
    gdignore = agent_out / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")

    span = max(0.1, pct_end - pct_start)
    p_imp_end = pct_start + span * 0.14
    p_parse_end = pct_start + span * 0.24
    p_gut_end = pct_end

    # 1. Clean-checkout double --import pass
    imported_dir = project_dir / ".godot" / "imported"
    needs_double = not imported_dir.is_dir()
    import_errs_total: list[str] = []
    if needs_double:
        if progress is not None:
            progress.update(pct_start, "Godot --import (lượt 1/2 pre-warm)...", force=True)
        _run_godot_cmd(
            [godot_exe, "--headless", "--path", str(project_dir), "--import", "--quit"],
            project_dir,
            logs_dir / "collab_import_prewarm.log",
            timeout_sec=300,
            on_tick=(lambda _e: progress.update(pct_start + span * 0.05, "Godot --import (lượt 1/2 pre-warm)...", tick=True)) if progress else None,
        )
    if progress is not None:
        imp_start_p = pct_start + (span * 0.07 if needs_double else 0.0)
        progress.update(imp_start_p, "Godot --import --quit...", force=True)
    rc_imp, imp_errs = _run_godot_cmd(
        [godot_exe, "--headless", "--path", str(project_dir), "--import", "--quit"],
        project_dir,
        logs_dir / "collab_import.log",
        timeout_sec=300,
        on_tick=(lambda _e: progress.update(pct_start + span * 0.10, "Godot --import --quit...", tick=True)) if progress else None,
    )
    if rc_imp != 0:
        import_errs_total.append(f"Godot --import exited with {rc_imp}")
    import_errs_total.extend(imp_errs)
    pg_text = (project_dir / "project.godot").read_text(encoding="utf-8", errors="replace")
    if 'window/stretch/aspect="keep"' not in pg_text:
        import_errs_total.append('project.godot lost window/stretch/aspect="keep" after --import')
    results.append({
        "id": "godot_1_import",
        "name": "Godot 4.7.2 Headless --import --quit" + (" (double-pass)" if needs_double else ""),
        "passed": len(import_errs_total) == 0,
        "errors": import_errs_total,
    })
    if progress is not None:
        progress.stage_done(p_imp_end, f"Godot --import: {'PASS' if len(import_errs_total) == 0 else 'FAIL'}")

    # 2. run_parse_check.gd
    parse_json = tests_out / "parse_check.json"
    if parse_json.exists():
        parse_json.unlink()
    if progress is not None:
        progress.update(p_imp_end, "Đang kiểm tra cú pháp GDScript (run_parse_check.gd)...", force=True)
    rc_parse, parse_errs = _run_godot_cmd(
        [godot_exe, "--headless", "--path", str(project_dir), "-s", "res://tests/run_parse_check.gd"],
        project_dir,
        logs_dir / "collab_parse_check.log",
        timeout_sec=180,
        on_tick=(lambda _e: progress.update(p_imp_end + (p_parse_end - p_imp_end) * 0.5, "Đang kiểm tra cú pháp GDScript (run_parse_check.gd)...", tick=True)) if progress else None,
    )
    p_errs: list[str] = []
    passed_cnt = 0
    if rc_parse != 0:
        p_errs.append(f"run_parse_check.gd exited with {rc_parse}")
    p_errs.extend(parse_errs)
    if parse_json.is_file():
        pj = json.loads(parse_json.read_text(encoding="utf-8"))
        failed_cnt = int(pj.get("failed_count", -1))
        passed_cnt = int(pj.get("passed_count", 0))
        if failed_cnt != 0:
            p_errs.append(f"parse_check.json failed_count={failed_cnt}")
        if passed_cnt < 175:
            p_errs.append(f"parse_check.json passed_count={passed_cnt} < 175")
    else:
        p_errs.append("parse_check.json was not generated")
    results.append({
        "id": "godot_2_parse_check",
        "name": "GDScript In-Process Parse Check",
        "passed": len(p_errs) == 0,
        "errors": p_errs,
    })
    if progress is not None:
        progress.stage_done(p_parse_end, f"Parse check GDScript: {'PASS' if len(p_errs) == 0 else 'FAIL'} ({passed_cnt} file)")

    # 3. Sequential GUT suite
    gut_dirs = ["res://tests/contracts", "res://tests/tier1_features"] if mode == "quick" else ["res://tests"]
    min_pass = 269 if mode == "quick" else 616
    total_gut_scripts = _count_gut_test_scripts(project_dir, gut_dirs)
    seen_scripts: set[str] = set()
    state = {"tests": 0, "current": "khởi động GUT..."}
    gut_errs: list[str] = []
    total_passed = 0
    total_tests = 0

    def _update_gut_bar(force: bool = False, tick: bool = False) -> None:
        if progress is None:
            return
        if total_gut_scripts > 0:
            ratio = min(0.99, len(seen_scripts) / float(total_gut_scripts))
            detail = f"GUT ({mode}): {len(seen_scripts)}/{total_gut_scripts} file ({state['tests']} test) | {state['current']}"
        else:
            ratio = min(0.95, state["tests"] / float(max(1, min_pass)))
            detail = f"GUT ({mode}): {state['tests']} test | {state['current']}"
        progress.update_range(p_parse_end, p_gut_end, ratio, detail, force=force, tick=tick)

    def _on_gut_line(line: str) -> None:
        m_script = GUT_SCRIPT_LINE_RE.match(line)
        if m_script:
            script_res = m_script.group(1)
            seen_scripts.add(script_res)
            state["current"] = script_res.rsplit("/", 1)[-1]
            _update_gut_bar(force=False)
            return
        if GUT_TEST_LINE_RE.match(line):
            state["tests"] += 1
            _update_gut_bar(force=False)

    if progress is not None:
        _update_gut_bar(force=True)

    for idx, gdir in enumerate(gut_dirs):
        junit_rel = f"res://.agent_out/tests/collab_junit_{idx}.xml"
        junit_abs = tests_out / f"collab_junit_{idx}.xml"
        if junit_abs.exists():
            junit_abs.unlink()
        rc_gut, g_log_errs = _run_godot_cmd(
            [
                godot_exe,
                "--headless",
                "--path",
                str(project_dir),
                "-s",
                "res://addons/gut/gut_cmdln.gd",
                "-gconfig=",
                f"-gdir={gdir}",
                "-ginclude_subdirs",
                "-gprefix=test_",
                "-gsuffix=.gd",
                "-gexit",
                "-gignore_pause",
                "-gdisable_colors",
                f"-gjunit_xml_file={junit_rel}",
            ],
            project_dir,
            logs_dir / f"collab_gut_{idx}.log",
            timeout_sec=600,
            on_line=_on_gut_line if progress else None,
            on_tick=(lambda _e: _update_gut_bar(tick=True)) if progress else None,
        )
        if rc_gut != 0:
            gut_errs.append(f"GUT ({gdir}) exited with {rc_gut}")
        gut_errs.extend(g_log_errs)
        if not junit_abs.is_file():
            gut_errs.append(f"GUT ({gdir}) did not produce junit XML")
        else:
            t_cnt, p_cnt, f_cnt, e_cnt = _parse_junit_xml(junit_abs)
            total_tests += t_cnt
            total_passed += p_cnt
            if f_cnt != 0 or e_cnt != 0:
                gut_errs.append(f"GUT ({gdir}) failures={f_cnt} errors={e_cnt}")
    if total_passed < min_pass:
        gut_errs.append(f"GUT passing tests={total_passed} < minimum {min_pass}")

    results.append({
        "id": "godot_3_gut",
        "name": f"GUT Sequential Suite ({mode})",
        "passed": len(gut_errs) == 0,
        "total_tests": total_tests,
        "passed_tests": total_passed,
        "errors": gut_errs,
    })
    if progress is not None:
        progress.stage_done(p_gut_end, f"GUT ({mode}): {'PASS' if len(gut_errs) == 0 else 'FAIL'} ({total_passed}/{total_tests} test)")

    return results


def run_verify(
    project_dir: Path,
    policy: dict[str, Any],
    mode: str = "full",
    delta_manifest: dict[str, Any] | None = None,
    allow_protected: bool = False,
    godot_cli: str | None = None,
    progress: ProgressTracker | None = None,
    pct_start: float = 0.0,
    pct_end: float = 100.0,
) -> dict[str, Any]:
    matcher = PolicyMatcher(policy)
    static_steps: list[tuple[str, Callable[[], dict[str, Any]]]] = [
        ("Đường dẫn cứng", lambda: _check_1_hardcoded_paths(project_dir, policy)),
        ("Cấu hình project.godot", lambda: _check_2_project_godot(project_dir, policy)),
        ("Âm thanh & Shader", lambda: _check_3_audio_and_shaders(project_dir)),
        ("Cấu trúc 18 màn S1..S27", lambda: _check_4_stages_integrity(project_dir, policy)),
        ("Tham chiếu res:// & uid://", lambda: _check_5_res_and_uid_references(project_dir, matcher)),
        ("Phong cách & tài nguyên", lambda: _check_6_style_assets_agents(project_dir, matcher)),
    ]
    if delta_manifest is not None:
        static_steps.append(
            ("Ranh giới Zone A/B/C", lambda: _check_7_delta_boundary(project_dir, matcher, delta_manifest, allow_protected=allow_protected))
        )

    static_end = pct_end if mode == "static-only" else pct_start + (pct_end - pct_start) * 0.14
    checks: list[dict[str, Any]] = []
    total_static = len(static_steps)
    for idx, (step_label, fn) in enumerate(static_steps, start=1):
        if progress is not None:
            progress.update_range(
                pct_start,
                static_end,
                (idx - 1) / float(total_static),
                f"Kiểm tra tĩnh ({idx}/{total_static}): {step_label}...",
                force=True,
            )
        checks.append(fn())
    static_ok = all(c["passed"] for c in checks)
    if progress is not None:
        progress.stage_done(static_end, f"Kiểm tra tĩnh ({total_static}/{total_static}): {'PASS' if static_ok else 'FAIL'}")

    godot_checks: list[dict[str, Any]] = []
    if mode in ("quick", "full"):
        try:
            paths = resolve_local_paths(project_dir, godot_cli=godot_cli)
        except FileNotFoundError as exc:
            godot_checks.append({
                "id": "godot_0_resolve",
                "name": "Resolve Godot 4.7.2 Executable",
                "passed": False,
                "errors": [str(exc)],
            })
        else:
            if not paths["godot_exe"]:
                godot_checks.append({
                    "id": "godot_0_resolve",
                    "name": "Resolve Godot 4.7.2 Executable",
                    "passed": False,
                    "errors": ["Godot executable not found. Pass --godot-exe, set GODOT_EXE, or run setup_env.ps1."],
                })
            else:
                godot_checks = _run_godot_headless_gate(
                    project_dir,
                    paths["godot_exe"],
                    mode,
                    progress=progress,
                    pct_start=static_end,
                    pct_end=pct_end,
                )

    all_checks = checks + godot_checks
    overall_pass = all(c["passed"] for c in all_checks)
    return {
        "timestamp": utc_now_iso(),
        "project_dir": str(project_dir.resolve()),
        "mode": mode,
        "static_passed": static_ok,
        "passed": overall_pass,
        "checks": all_checks,
    }


def format_verify_markdown(report: dict[str, Any]) -> str:
    lines = [
        "# Chronicles of S — Verification Report",
        "",
        f"- **Timestamp**: `{report['timestamp']}`",
        f"- **Mode**: `{report['mode']}`",
        f"- **Overall**: `{'PASS' if report['passed'] else 'FAIL'}`",
        "",
        "## Checks",
        "",
    ]
    for c in report["checks"]:
        status = "PASS" if c["passed"] else "FAIL"
        lines.append(f"- **[{status}] {c['name']}** (`{c['id']}`)")
        for w in c.get("warnings", []):
            lines.append(f"  - WARN: {w}")
        for e in c.get("errors", []):
            lines.append(f"  - ERROR: {e}")
    return "\n".join(lines) + "\n"


def build_inventory(
    project_dir: Path,
    matcher: PolicyMatcher,
    progress: ProgressTracker | None = None,
    pct_start: float = 0.0,
    pct_end: float = 100.0,
    stage_label: str = "Đang quét & băm SHA-256",
) -> dict[str, dict[str, Any]]:
    items = iter_project_files(project_dir, matcher)
    total = len(items)
    files_map: dict[str, dict[str, Any]] = {}
    if progress is not None:
        progress.update(pct_start, f"{stage_label} (0/{total} file)...", force=True)
    for idx, (rel, path) in enumerate(items, start=1):
        files_map[rel] = {
            "sha256": sha256_file(path),
            "size": path.stat().st_size,
        }
        if progress is not None and (idx == total or idx % 25 == 0):
            progress.update_range(
                pct_start,
                pct_end,
                idx / float(max(1, total)),
                f"{stage_label} ({idx}/{total} file)",
            )
    if progress is not None:
        progress.stage_done(pct_end, f"{stage_label}: xong {total} file")
    return files_map


def write_baseline_manifest(
    project_dir: Path,
    matcher: PolicyMatcher,
    out_path: Path,
    progress: ProgressTracker | None = None,
    pct_start: float = 0.0,
    pct_end: float = 100.0,
) -> dict[str, Any]:
    files_map = build_inventory(
        project_dir,
        matcher,
        progress=progress,
        pct_start=pct_start,
        pct_end=pct_end,
        stage_label="Đang tạo baseline_manifest.json",
    )
    manifest = {
        "manifest_version": 1,
        "project_name": "Chronicles of S",
        "generated_at": utc_now_iso(),
        "file_count": len(files_map),
        "files": files_map,
    }
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return manifest


def cmd_resolve_paths(args: argparse.Namespace) -> int:
    project_dir = Path(args.project_dir).resolve()
    try:
        info = resolve_local_paths(project_dir, godot_cli=args.godot_exe, python_cli=args.python_exe)
    except FileNotFoundError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    if args.save:
        cfg_path = Path(info["local_paths_file"])
        cfg_path.parent.mkdir(parents=True, exist_ok=True)
        payload = {
            "godot_exe": info["godot_exe"],
            "python_exe": info["python_exe"],
            "updated_at": utc_now_iso(),
        }
        cfg_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(info, indent=2, ensure_ascii=False))
    return 0


def cmd_verify(args: argparse.Namespace) -> int:
    project_dir = Path(args.project_dir).resolve()
    policy = load_policy(Path(args.policy) if args.policy else None)
    mode = args.mode
    if args.static_only:
        mode = "static-only"
    elif args.quick:
        mode = "quick"

    delta_manifest = None
    if args.delta:
        delta_manifest = json.loads(Path(args.delta).read_text(encoding="utf-8"))

    prog = ProgressTracker("VERIFY", enabled=not getattr(args, "quiet", False))
    report = run_verify(
        project_dir=project_dir,
        policy=policy,
        mode=mode,
        delta_manifest=delta_manifest,
        allow_protected=args.allow_protected,
        godot_cli=args.godot_exe,
        progress=prog,
        pct_start=0.0,
        pct_end=100.0,
    )
    prog.finish(f"Kiểm tra ({mode}): {'PASS' if report['passed'] else 'FAIL'}")
    if args.report_json:
        rj = Path(args.report_json)
        rj.parent.mkdir(parents=True, exist_ok=True)
        rj.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    if args.report_md:
        rm = Path(args.report_md)
        rm.parent.mkdir(parents=True, exist_ok=True)
        rm.write_text(format_verify_markdown(report), encoding="utf-8")

    print(format_verify_markdown(report))
    return 0 if report["passed"] else 1


def cmd_export_starter(args: argparse.Namespace) -> int:
    project_dir = Path(args.project_dir).resolve()
    policy = load_policy(Path(args.policy) if args.policy else None)
    matcher = PolicyMatcher(policy)
    prog = ProgressTracker("OUTPUT", enabled=not getattr(args, "quiet", False))

    if not args.skip_verify:
        report = run_verify(
            project_dir,
            policy,
            mode="full",
            godot_cli=args.godot_exe,
            progress=prog,
            pct_start=0.0,
            pct_end=72.0,
        )
        prog.close_line()
        print(format_verify_markdown(report))
        if not report["passed"]:
            print("ABORT: Verification gate failed. Fix issues or pass --skip-verify.", file=sys.stderr)
            return 1
        base_start, base_end, zip_start = 72.0, 82.0, 82.0
    else:
        base_start, base_end, zip_start = 0.0, 30.0, 30.0

    baseline_path = Path(args.baseline) if args.baseline else (project_dir / "tools" / "collab" / "baseline_manifest.json")
    manifest = write_baseline_manifest(
        project_dir,
        matcher,
        baseline_path,
        progress=prog,
        pct_start=base_start,
        pct_end=base_end,
    )

    out_zip = Path(args.output) if args.output else (project_dir / f"chronicles_of_s_starter_{date_slug()}.zip")
    out_zip.parent.mkdir(parents=True, exist_ok=True)

    rel_keys = sorted(manifest["files"].keys())
    total_files = len(rel_keys) + 1
    written_bytes = 0
    prog.update(zip_start, f"Đang nén OUTPUT ZIP (0/{total_files} file, 0.0 MB)...", force=True)
    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for idx, rel in enumerate(rel_keys, start=1):
            fpath = project_dir / rel
            zf.write(fpath, arcname=rel)
            written_bytes += manifest["files"][rel].get("size", 0)
            if idx == len(rel_keys) or idx % 15 == 0:
                mb = written_bytes / (1024.0 * 1024.0)
                prog.update_range(
                    zip_start,
                    99.5,
                    idx / float(max(1, total_files)),
                    f"Đang nén OUTPUT ZIP ({idx}/{total_files} file, {mb:.1f} MB)",
                )
        zf.write(baseline_path, arcname="tools/collab/baseline_manifest.json")

    zip_mb = out_zip.stat().st_size / (1024.0 * 1024.0)
    prog.finish(f"Xuất OUTPUT hoàn tất: {out_zip.name} ({zip_mb:.1f} MB, {manifest['file_count']} file)")
    print(f"STARTER_EXPORTED zip={out_zip} files={manifest['file_count']} baseline={baseline_path}")
    return 0


def _compute_delta(
    current_files: dict[str, dict[str, Any]],
    baseline_files: dict[str, dict[str, Any]],
    matcher: PolicyMatcher,
) -> dict[str, Any]:
    added = sorted(k for k in current_files if k not in baseline_files)
    deleted = sorted(k for k in baseline_files if k not in current_files)
    modified = sorted(
        k for k in current_files
        if k in baseline_files and current_files[k]["sha256"] != baseline_files[k]["sha256"]
    )
    entries: dict[str, dict[str, Any]] = {}
    zone_counts = {"A": 0, "B": 0, "C": 0}
    for status, rel_list in (("added", added), ("modified", modified), ("deleted", deleted)):
        for rel in rel_list:
            zone, stream = matcher.classify(rel)
            zone_counts[zone] = zone_counts.get(zone, 0) + 1
            meta: dict[str, Any] = {"status": status, "zone": zone, "stream": stream}
            if status in ("added", "modified"):
                meta["sha256"] = current_files[rel]["sha256"]
                meta["size"] = current_files[rel]["size"]
            else:
                meta["baseline_sha256"] = baseline_files[rel]["sha256"]
            entries[rel] = meta

    return {
        "delta_version": 1,
        "created_at": utc_now_iso(),
        "added": added,
        "modified": modified,
        "deleted": deleted,
        "zone_counts": zone_counts,
        "files": entries,
    }


def _format_patch_summary(delta: dict[str, Any]) -> str:
    lines = [
        "# Chronicles of S — Colleague Delta Patch Summary",
        "",
        f"- **Created**: `{delta['created_at']}`",
        f"- **Added**: `{len(delta['added'])}`",
        f"- **Modified**: `{len(delta['modified'])}`",
        f"- **Deleted**: `{len(delta['deleted'])}`",
        f"- **Zones**: A=`{delta['zone_counts'].get('A', 0)}`, B=`{delta['zone_counts'].get('B', 0)}` (`[REVIEW_REQUIRED]`), C=`{delta['zone_counts'].get('C', 0)}`",
        "",
    ]
    for rel, info in sorted(delta["files"].items()):
        tag = " [REVIEW_REQUIRED]" if info["zone"] == "B" else (" [PROTECTED]" if info["zone"] == "C" else "")
        lines.append(f"- `[{info['status'].upper()}]` `Zone {info['zone']}{tag}` `{rel}` ({info['stream']})")
    return "\n".join(lines) + "\n"


def cmd_pack_delta(args: argparse.Namespace) -> int:
    project_dir = Path(args.project_dir).resolve()
    policy = load_policy(Path(args.policy) if args.policy else None)
    matcher = PolicyMatcher(policy)
    prog = ProgressTracker("OUTPUT", enabled=not getattr(args, "quiet", False))

    baseline_path = Path(args.baseline) if args.baseline else (project_dir / "tools" / "collab" / "baseline_manifest.json")
    if not baseline_path.is_file():
        print(f"ERROR: Baseline manifest not found: {baseline_path}", file=sys.stderr)
        return 1
    baseline = json.loads(baseline_path.read_text(encoding="utf-8"))
    baseline_files = baseline.get("files", {})

    inv_end = 65.0 if args.skip_verify else 15.0
    current_files = build_inventory(
        project_dir,
        matcher,
        progress=prog,
        pct_start=0.0,
        pct_end=inv_end,
        stage_label="Đang quét thay đổi so với baseline",
    )
    delta = _compute_delta(current_files, baseline_files, matcher)
    delta["baseline_generated_at"] = baseline.get("generated_at", "")

    if delta["zone_counts"].get("C", 0) > 0 and not args.allow_protected:
        prog.close_line()
        print("BLOCKED: Protected Zone C files were modified:", file=sys.stderr)
        for rel, info in sorted(delta["files"].items()):
            if info["zone"] == "C":
                print(f"  - [{info['status']}] {rel} ({info['stream']})", file=sys.stderr)
        print("Revert Zone C changes or pass --allow-protected (owner diagnostics only).", file=sys.stderr)
        return 1

    zip_start = inv_end
    if not args.skip_verify:
        report = run_verify(
            project_dir=project_dir,
            policy=policy,
            mode="full",
            delta_manifest=delta,
            allow_protected=args.allow_protected,
            godot_cli=args.godot_exe,
            progress=prog,
            pct_start=15.0,
            pct_end=88.0,
        )
        prog.close_line()
        print(format_verify_markdown(report))
        if not report["passed"]:
            print("ABORT: Verification gate failed. Patch ZIP was NOT created.", file=sys.stderr)
            return 1
        zip_start = 88.0

    out_zip = Path(args.output) if args.output else (project_dir / f"chronicles_of_s_patch_{timestamp_slug()}.zip")
    out_zip.parent.mkdir(parents=True, exist_ok=True)
    summary_md = _format_patch_summary(delta)

    pack_list = delta["added"] + delta["modified"]
    total_pack = max(1, len(pack_list))
    written_bytes = 0
    prog.update(zip_start, f"Đang nén OUTPUT Patch ZIP (0/{len(pack_list)} file)...", force=True)
    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for idx, rel in enumerate(pack_list, start=1):
            fpath = project_dir / rel
            zf.write(fpath, arcname=rel)
            written_bytes += fpath.stat().st_size
            mb = written_bytes / (1024.0 * 1024.0)
            prog.update_range(
                zip_start,
                99.5,
                idx / float(total_pack),
                f"Đang nén OUTPUT Patch ZIP ({idx}/{len(pack_list)} file, {mb:.2f} MB)",
            )
        zf.writestr("delta_manifest.json", json.dumps(delta, indent=2, ensure_ascii=False) + "\n")
        zf.writestr("PATCH_SUMMARY.md", summary_md)

    zip_mb = out_zip.stat().st_size / (1024.0 * 1024.0)
    prog.finish(f"Đóng gói OUTPUT Patch hoàn tất: {out_zip.name} ({zip_mb:.2f} MB)")
    print(f"DELTA_PACKED zip={out_zip} added={len(delta['added'])} modified={len(delta['modified'])} deleted={len(delta['deleted'])}")
    return 0


def _validate_zip_entry_name(name: str) -> str:
    if "\x00" in name:
        raise ValueError(f"Unsafe ZIP entry containing null byte: {name!r}")
    if name.startswith(("/", "\\")) or "\\" in name:
        raise ValueError(f"Unsafe ZIP entry path (leading slash or backslash): {name}")
    if re.match(r"^[A-Za-z]:", name):
        raise ValueError(f"Unsafe ZIP entry with drive letter: {name}")
    posix = PurePosixPath(name)
    if ".." in posix.parts:
        raise ValueError(f"Unsafe ZIP entry with path traversal '..': {name}")
    norm = posix.as_posix()
    if norm in ("", "."):
        raise ValueError(f"Invalid empty ZIP entry: {name!r}")
    return norm


def _copy_clean_project_to_staging(
    project_dir: Path,
    staging_dir: Path,
    progress: ProgressTracker | None = None,
    pct_start: float = 0.0,
    pct_end: float = 100.0,
) -> None:
    if staging_dir.exists():
        shutil.rmtree(staging_dir)
    staging_dir.mkdir(parents=True, exist_ok=True)
    skip_dirs = {".godot", ".agent_out", ".forge", "builds", "export", "graphify-out", "__pycache__", ".git"}
    pairs: list[tuple[Path, Path]] = []
    for root, dirs, files in os.walk(project_dir):
        root_path = Path(root)
        rel_dir = root_path.relative_to(project_dir)
        dirs[:] = [d for d in sorted(dirs) if d not in skip_dirs]
        dest_dir = staging_dir / rel_dir
        dest_dir.mkdir(parents=True, exist_ok=True)
        for fname in sorted(files):
            if fname.endswith((".zip", ".tmp", ".log", ".exe", ".pck", ".wasm", ".pyc")):
                continue
            if (rel_dir / fname).as_posix() == "tools/collab/local_paths.json":
                continue
            pairs.append((root_path / fname, dest_dir / fname))
    total = len(pairs)
    if progress is not None:
        progress.update(pct_start, f"Đang tạo Staging cách ly (0/{total} file)...", force=True)
    for idx, (src, dst) in enumerate(pairs, start=1):
        shutil.copy2(src, dst)
        if progress is not None and (idx == total or idx % 35 == 0):
            progress.update_range(
                pct_start,
                pct_end,
                idx / float(max(1, total)),
                f"Đang tạo Staging cách ly ({idx}/{total} file)",
            )
    if progress is not None:
        progress.stage_done(pct_end, f"Staging cách ly sẵn sàng ({total} file)")


def _format_import_report_md(rep: dict[str, Any]) -> str:
    lines = [
        "# Chronicles of S — Patch Import Report",
        "",
        f"- **Timestamp**: `{rep['timestamp']}`",
        f"- **Patch ZIP**: `{rep['patch_zip']}`",
        f"- **Mode**: `{rep['mode']}`",
        f"- **Status**: `{'PASS' if rep['passed'] else 'FAIL'}`",
        f"- **Conflicts**: `{len(rep['conflicts'])}`",
        f"- **Zone Summary (re-classified)**: A=`{rep['zone_counts']['A']}`, B=`{rep['zone_counts']['B']}` (`[REVIEW_REQUIRED]`), C=`{rep['zone_counts']['C']}`",
        "",
    ]
    if rep["conflicts"]:
        lines.append("## 3-Way Conflicts")
        lines.append("")
        for c in rep["conflicts"]:
            lines.append(f"- `{c['path']}`: {c['reason']}")
        lines.append("")
    if rep["review_required"]:
        lines.append("## Zone B [REVIEW_REQUIRED]")
        lines.append("")
        for r in rep["review_required"]:
            lines.append(f"- `{r}`")
        lines.append("")
    if rep["protected_hits"]:
        lines.append("## Zone C [PROTECTED]")
        lines.append("")
        for p in rep["protected_hits"]:
            lines.append(f"- `{p}`")
        lines.append("")
    if rep.get("verify_report"):
        lines.append(format_verify_markdown(rep["verify_report"]))
    return "\n".join(lines) + "\n"


def cmd_import_patch(args: argparse.Namespace) -> int:
    project_dir = Path(args.project_dir).resolve()
    policy = load_policy(Path(args.policy) if args.policy else None)
    matcher = PolicyMatcher(policy)
    patch_zip = Path(args.patch).resolve()
    if not patch_zip.is_file():
        print(f"ERROR: Patch ZIP not found: {patch_zip}", file=sys.stderr)
        return 1

    prog = ProgressTracker("INPUT", enabled=not getattr(args, "quiet", False))
    prog.update(0.0, f"Đang đọc & kiểm tra bảo mật INPUT ZIP ({patch_zip.name})...", force=True)

    # 1. ZIP Security, Integrity & Re-classification
    payloads: dict[str, bytes] = {}
    try:
        with zipfile.ZipFile(patch_zip, "r") as zf:
            file_infos = [i for i in zf.infolist() if not i.is_dir()]
            total_entries = max(1, len(file_infos))
            for idx, info in enumerate(file_infos, start=1):
                is_symlink = ((info.external_attr >> 16) & 0o170000) == 0o120000
                if is_symlink:
                    raise ValueError(f"Unsafe symlink entry in ZIP: {info.filename}")
                norm = _validate_zip_entry_name(info.filename)
                payloads[norm] = zf.read(info)
                prog.update_range(0.0, 6.0, idx / float(total_entries), f"Đang đọc INPUT ZIP ({idx}/{len(file_infos)} file)")
    except Exception as exc:
        prog.close_line()
        print(f"SECURITY_ERROR: {exc}", file=sys.stderr)
        return 1

    if "delta_manifest.json" not in payloads:
        prog.close_line()
        print("ERROR: Patch ZIP missing delta_manifest.json", file=sys.stderr)
        return 1

    try:
        raw_delta = json.loads(payloads["delta_manifest.json"].decode("utf-8"))
    except Exception as exc:
        prog.close_line()
        print(f"ERROR: Invalid delta_manifest.json: {exc}", file=sys.stderr)
        return 1

    added = [_validate_zip_entry_name(p) for p in raw_delta.get("added", [])]
    modified = [_validate_zip_entry_name(p) for p in raw_delta.get("modified", [])]
    deleted = [_validate_zip_entry_name(p) for p in raw_delta.get("deleted", [])]
    declared_files = raw_delta.get("files", {})

    expected_payload_keys = set(added) | set(modified)
    actual_payload_keys = set(payloads.keys()) - {"delta_manifest.json", "PATCH_SUMMARY.md"}
    if actual_payload_keys != expected_payload_keys:
        prog.close_line()
        extra = sorted(actual_payload_keys - expected_payload_keys)
        missing = sorted(expected_payload_keys - actual_payload_keys)
        print(f"INTEGRITY_ERROR: ZIP entries mismatch delta_manifest.json (extra={extra}, missing={missing})", file=sys.stderr)
        return 1

    check_list = added + modified
    for idx, rel in enumerate(check_list, start=1):
        exp_sha = declared_files.get(rel, {}).get("sha256", "")
        act_sha = sha256_bytes(payloads[rel])
        if not exp_sha or act_sha != exp_sha:
            prog.close_line()
            print(f"INTEGRITY_ERROR: SHA-256 mismatch for '{rel}' (expected={exp_sha}, actual={act_sha})", file=sys.stderr)
            return 1
        prog.update_range(6.0, 9.0, idx / float(max(1, len(check_list))), f"Đang kiểm tra SHA-256 ({idx}/{len(check_list)} file)")
    prog.stage_done(9.0, f"Đọc & kiểm tra SHA-256 INPUT ZIP: PASS ({len(check_list)} file thêm/sửa, {len(deleted)} xóa)")

    # Re-classify strictly from actual entries (never trust zone labels in delta_manifest.json)
    reclassified_counts = {"A": 0, "B": 0, "C": 0}
    review_required: list[str] = []
    protected_hits: list[str] = []
    for rel in added + modified + deleted:
        zone, stream = matcher.classify(rel)
        reclassified_counts[zone] = reclassified_counts.get(zone, 0) + 1
        if zone == "B":
            review_required.append(f"{rel} ({stream})")
        elif zone == "C":
            protected_hits.append(f"{rel} ({stream})")

    if protected_hits and not args.allow_protected:
        prog.close_line()
        print("BLOCKED: Incoming patch touches Zone C protected files:", file=sys.stderr)
        for p in protected_hits:
            print(f"  - {p}", file=sys.stderr)
        return 1

    # 2. Check 3-way conflicts against baseline_manifest.json
    prog.update(10.0, "Đang đối chiếu xung đột 3 chiều (3-way conflict)...", force=True)
    baseline_path = project_dir / "tools" / "collab" / "baseline_manifest.json"
    baseline_files: dict[str, dict[str, Any]] = {}
    if baseline_path.is_file():
        baseline_files = json.loads(baseline_path.read_text(encoding="utf-8")).get("files", {})

    conflicts: list[dict[str, str]] = []
    for rel in added:
        cur_p = project_dir / rel
        if cur_p.is_file():
            if sha256_file(cur_p) != sha256_bytes(payloads[rel]):
                conflicts.append({"path": rel, "reason": "Added in patch, but already exists on owner with different content"})
    for rel in modified:
        cur_p = project_dir / rel
        base_sha = baseline_files.get(rel, {}).get("sha256", "")
        if not cur_p.is_file():
            conflicts.append({"path": rel, "reason": "Modified in patch, but missing in owner workspace"})
        else:
            cur_sha = sha256_file(cur_p)
            inc_sha = sha256_bytes(payloads[rel])
            if base_sha and cur_sha != base_sha and cur_sha != inc_sha:
                conflicts.append({"path": rel, "reason": "3-way conflict: modified on both owner and colleague since baseline"})
    for rel in deleted:
        cur_p = project_dir / rel
        base_sha = baseline_files.get(rel, {}).get("sha256", "")
        if cur_p.is_file() and base_sha and sha256_file(cur_p) != base_sha:
            conflicts.append({"path": rel, "reason": "3-way conflict: deleted in patch, but modified by owner since baseline"})
    prog.stage_done(12.0, f"Đối chiếu xung đột 3 chiều: {len(conflicts)} xung đột")

    # 3. Isolated Dry-Run in Staging
    if not args.apply:
        stg_end = 94.0 if args.skip_verify else 25.0
        stg_ver_end = 99.0
    else:
        stg_end = 50.0 if args.skip_verify else 22.0
        stg_ver_end = 56.0

    patch_id = f"{patch_zip.stem}_{timestamp_slug()}"
    staging_dir = Path(args.staging_dir).resolve() if args.staging_dir else (project_dir / ".agent_out" / "collab" / "_staging" / patch_id)
    _copy_clean_project_to_staging(project_dir, staging_dir, progress=prog, pct_start=12.0, pct_end=stg_end)

    for rel in added + modified:
        dest = staging_dir / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(payloads[rel])
    for rel in deleted:
        dest = staging_dir / rel
        if dest.is_file():
            dest.unlink()

    trusted_delta = {
        "added": added,
        "modified": modified,
        "deleted": deleted,
    }
    verify_report: dict[str, Any] | None = None
    if not args.skip_verify:
        resolved_godot: str | None = args.godot_exe
        if not resolved_godot:
            try:
                parent_paths = resolve_local_paths(project_dir, godot_cli=args.godot_exe)
                if parent_paths.get("godot_exe"):
                    resolved_godot = str(parent_paths["godot_exe"])
            except FileNotFoundError:
                resolved_godot = args.godot_exe
        verify_report = run_verify(
            project_dir=staging_dir,
            policy=policy,
            mode="full",
            delta_manifest=trusted_delta,
            allow_protected=args.allow_protected,
            godot_cli=resolved_godot,
            progress=prog,
            pct_start=stg_end,
            pct_end=stg_ver_end,
        )

    gate_ok = (len(conflicts) == 0) and (True if verify_report is None else bool(verify_report["passed"]))
    import_report: dict[str, Any] = {
        "timestamp": utc_now_iso(),
        "patch_zip": str(patch_zip),
        "staging_dir": str(staging_dir),
        "mode": "apply" if args.apply else "dry-run",
        "passed": gate_ok,
        "conflicts": conflicts,
        "zone_counts": reclassified_counts,
        "review_required": review_required,
        "protected_hits": protected_hits,
        "added": added,
        "modified": modified,
        "deleted": deleted,
        "verify_report": verify_report,
    }

    report_md = _format_import_report_md(import_report)
    (staging_dir / "import_report.json").write_text(json.dumps(import_report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (staging_dir / "IMPORT_REPORT.md").write_text(report_md, encoding="utf-8")

    latest_dir = project_dir / ".agent_out" / "collab"
    latest_dir.mkdir(parents=True, exist_ok=True)
    (latest_dir / "latest_import_report.json").write_text(json.dumps(import_report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (latest_dir / "latest_import_report.md").write_text(report_md, encoding="utf-8")
    if args.report_dir:
        rdir = Path(args.report_dir).resolve()
        rdir.mkdir(parents=True, exist_ok=True)
        (rdir / "import_report.json").write_text(json.dumps(import_report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        (rdir / "IMPORT_REPORT.md").write_text(report_md, encoding="utf-8")

    if not args.apply:
        prog.finish(f"Kiểm tra thử INPUT (dry-run): {'PASS' if gate_ok else 'FAIL'} — Dự án chính chưa bị chạm")
        print(report_md)
        return 0 if gate_ok else 1

    prog.close_line()
    print(report_md)

    if not gate_ok and not args.force:
        print("ABORT_APPLY: Staging dry-run gate failed or conflicts exist. Main project untouched. Pass --force to override.", file=sys.stderr)
        return 1

    # 4. Apply Merge with Backup Snapshot
    apply_start = stg_end if args.skip_verify else stg_ver_end
    apply_end = 78.0 if args.skip_verify else 64.0
    backup_ts = timestamp_slug()
    backup_dir = project_dir / ".agent_out" / "collab" / "_backups" / backup_ts
    backup_files_dir = backup_dir / "files"
    backup_files_dir.mkdir(parents=True, exist_ok=True)

    actually_added: list[str] = []
    overwritten: list[str] = []
    actually_deleted: list[str] = []

    total_ops = max(1, len(added) + len(modified) + len(deleted))
    op_idx = 0
    prog.update(apply_start, f"Đang sao lưu & gộp INPUT vào dự án chính (0/{total_ops} file)...", force=True)

    for rel in added + modified:
        target = project_dir / rel
        if target.is_file():
            b_dest = backup_files_dir / rel
            b_dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(target, b_dest)
            overwritten.append(rel)
        else:
            actually_added.append(rel)

    for rel in deleted:
        target = project_dir / rel
        if target.is_file():
            b_dest = backup_files_dir / rel
            b_dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(target, b_dest)
            actually_deleted.append(rel)

    had_baseline = baseline_path.is_file()
    if had_baseline:
        shutil.copy2(baseline_path, backup_dir / "baseline_manifest.json")

    backup_meta = {
        "created_at": utc_now_iso(),
        "patch_zip": str(patch_zip),
        "had_baseline_manifest": had_baseline,
        "added_files": actually_added,
        "overwritten_files": overwritten,
        "deleted_files": actually_deleted,
    }
    (backup_dir / "backup_meta.json").write_text(json.dumps(backup_meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # Write changes to main project
    for rel in added + modified:
        target = project_dir / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payloads[rel])
        op_idx += 1
        prog.update_range(apply_start, apply_end, op_idx / float(total_ops), f"Đang ghi file INPUT vào dự án chính ({op_idx}/{total_ops} file)")
    for rel in deleted:
        target = project_dir / rel
        if target.is_file():
            target.unlink()
        op_idx += 1
        prog.update_range(apply_start, apply_end, op_idx / float(total_ops), f"Đang cập nhật file INPUT ({op_idx}/{total_ops} file)")
    prog.stage_done(apply_end, f"Đã sao lưu & áp {op_idx} thay đổi vào dự án chính")

    # Post-merge verification
    post_ok = True
    base_refresh_start = apply_end
    if not args.skip_verify:
        post_report = run_verify(
            project_dir=project_dir,
            policy=policy,
            mode="full",
            delta_manifest=trusted_delta,
            allow_protected=args.allow_protected,
            godot_cli=args.godot_exe,
            progress=prog,
            pct_start=apply_end,
            pct_end=94.0,
        )
        (backup_dir / "post_merge_verify.json").write_text(json.dumps(post_report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        prog.close_line()
        print(format_verify_markdown(post_report))
        post_ok = bool(post_report["passed"])
        base_refresh_start = 94.0

    if not post_ok and not args.force:
        print(f"POST_MERGE_VERIFY_FAILED: Baseline manifest NOT refreshed. Run `rollback --backup-dir {backup_dir}` to revert.", file=sys.stderr)
        return 1

    # Only after post-merge --import succeeds (or --skip-verify/--force) refresh baseline_manifest.json
    write_baseline_manifest(project_dir, matcher, baseline_path, progress=prog, pct_start=base_refresh_start, pct_end=99.5)
    prog.finish("Nhập INPUT & làm mới baseline hoàn tất")
    print(f"PATCH_APPLIED backup={backup_dir} baseline_refreshed={baseline_path}")
    return 0


def cmd_rollback(args: argparse.Namespace) -> int:
    project_dir = Path(args.project_dir).resolve()
    backups_root = project_dir / ".agent_out" / "collab" / "_backups"
    if args.backup_dir:
        backup_dir = Path(args.backup_dir).resolve()
    else:
        if not backups_root.is_dir():
            print("ERROR: No backups directory found.", file=sys.stderr)
            return 1
        candidates = sorted([d for d in backups_root.iterdir() if d.is_dir()], reverse=True)
        if not candidates:
            print("ERROR: No backup snapshots found.", file=sys.stderr)
            return 1
        backup_dir = candidates[0]

    meta_path = backup_dir / "backup_meta.json"
    if not meta_path.is_file():
        print(f"ERROR: Missing backup_meta.json in {backup_dir}", file=sys.stderr)
        return 1
    meta = json.loads(meta_path.read_text(encoding="utf-8"))

    prog = ProgressTracker("ROLLBACK", enabled=not getattr(args, "quiet", False))
    added_list = list(meta.get("added_files", []))
    restore_list = list(meta.get("overwritten_files", [])) + list(meta.get("deleted_files", []))
    total_rb = max(1, len(added_list) + len(restore_list))
    done_rb = 0

    removed_count = 0
    for rel in added_list:
        target = project_dir / rel
        if target.is_file():
            target.unlink()
            removed_count += 1
        done_rb += 1
        prog.update_range(0.0, 95.0, done_rb / float(total_rb), f"Đang hoàn tác ({done_rb}/{total_rb} file)")

    restored_count = 0
    files_dir = backup_dir / "files"
    for rel in restore_list:
        src = files_dir / rel
        if src.is_file():
            dst = project_dir / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)
            restored_count += 1
        done_rb += 1
        prog.update_range(0.0, 95.0, done_rb / float(total_rb), f"Đang khôi phục ({done_rb}/{total_rb} file)")

    baseline_bak = backup_dir / "baseline_manifest.json"
    baseline_dst = project_dir / "tools" / "collab" / "baseline_manifest.json"
    if meta.get("had_baseline_manifest") and baseline_bak.is_file():
        shutil.copy2(baseline_bak, baseline_dst)

    prog.finish(f"Hoàn tác xong (khôi phục {restored_count}, gỡ {removed_count} file)")
    print(f"ROLLBACK_COMPLETE backup={backup_dir} restored={restored_count} removed={removed_count}")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Chronicles of S Collaboration & Verification CLI")
    parser.add_argument("--project-dir", default=str(SCRIPT_DIR.parent.parent), help="Project root directory")
    parser.add_argument("--policy", default=None, help="Path to collab_policy.json")
    parser.add_argument("--quiet", action="store_true", help="Disable live percentage progress output")
    sub = parser.add_subparsers(dest="command", required=True)

    p_res = sub.add_parser("resolve-paths", help="Resolve Godot & Python executable paths")
    p_res.add_argument("--godot-exe", default=None)
    p_res.add_argument("--python-exe", default=None)
    p_res.add_argument("--save", action="store_true", help="Save resolved paths to .agent_out/collab/local_paths.json")

    p_ver = sub.add_parser("verify", help="Run static and Godot headless verification gates")
    p_ver.add_argument("--mode", choices=["full", "quick", "static-only"], default="full")
    p_ver.add_argument("--static-only", action="store_true")
    p_ver.add_argument("--quick", action="store_true")
    p_ver.add_argument("--delta", default=None, help="Optional delta_manifest.json for boundary checks")
    p_ver.add_argument("--allow-protected", action="store_true")
    p_ver.add_argument("--godot-exe", default=None)
    p_ver.add_argument("--report-json", default=None)
    p_ver.add_argument("--report-md", default=None)

    p_exp = sub.add_parser("export-starter", help="Generate baseline_manifest.json and export clean starter ZIP")
    p_exp.add_argument("--output", default=None)
    p_exp.add_argument("--baseline", default=None)
    p_exp.add_argument("--skip-verify", action="store_true")
    p_exp.add_argument("--godot-exe", default=None)

    p_pack = sub.add_parser("pack-delta", help="Diff workspace against baseline_manifest.json and pack delta ZIP")
    p_pack.add_argument("--output", default=None)
    p_pack.add_argument("--baseline", default=None)
    p_pack.add_argument("--skip-verify", action="store_true")
    p_pack.add_argument("--allow-protected", action="store_true")
    p_pack.add_argument("--godot-exe", default=None)

    p_imp = sub.add_parser("import-patch", help="Dry-run (default) or apply colleague delta ZIP")
    p_imp.add_argument("--patch", required=True)
    p_imp.add_argument("--apply", action="store_true")
    p_imp.add_argument("--force", action="store_true")
    p_imp.add_argument("--skip-verify", action="store_true")
    p_imp.add_argument("--allow-protected", action="store_true")
    p_imp.add_argument("--staging-dir", default=None)
    p_imp.add_argument("--report-dir", default=None)
    p_imp.add_argument("--godot-exe", default=None)

    p_rb = sub.add_parser("rollback", help="Restore latest (or specified) pre-merge backup snapshot")
    p_rb.add_argument("--backup-dir", default=None)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        if args.command == "resolve-paths":
            return cmd_resolve_paths(args)
        if args.command == "verify":
            return cmd_verify(args)
        if args.command == "export-starter":
            return cmd_export_starter(args)
        if args.command == "pack-delta":
            return cmd_pack_delta(args)
        if args.command == "import-patch":
            return cmd_import_patch(args)
        if args.command == "rollback":
            return cmd_rollback(args)
    except FileNotFoundError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 2


if __name__ == "__main__":
    sys.exit(main())
