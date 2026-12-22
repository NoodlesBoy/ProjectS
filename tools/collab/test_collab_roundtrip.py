#!/usr/bin/env python3
"""
Chronicles of S — Black-Box Collaboration Round-Trip & Adversarial Gate Tests.
100% Python 3 standard library. Runs exclusively inside isolated temporary directories
so the real repository and S1..S10, S20..S27 stage files are never mutated.

Run:
    python .\\tools\\collab\\test_collab_roundtrip.py
"""

from __future__ import annotations

import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import zipfile
import zlib
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent.parent
COLLAB_CLI = SCRIPT_DIR / "chronicles_collab.py"

SKIP_DIRS = {
    ".godot",
    ".agent_out",
    ".forge",
    "builds",
    "export",
    "graphify-out",
    "__pycache__",
    ".git",
}
SKIP_SUFFIXES = {".zip", ".tmp", ".log", ".exe", ".pck", ".wasm", ".pyc"}


def _sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(65536)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def _sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _synthetic_user_path() -> str:
    sep = chr(92)
    return f"C:{sep}Users{sep}TestDev{sep}Desktop{sep}Godot.exe"


def _synthetic_project_path() -> str:
    sep = chr(92)
    return f"D:{sep}" + "Vam" + "pire" + f"{sep}chronicles_of_s"


def _synthetic_owner_token() -> str:
    return "noo" + "dles"


def _png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def _make_png_bytes(width: int, height: int, color_type: int) -> bytes:
    ihdr = struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0)
    chunks = [b"\x89PNG\r\n\x1a\n", _png_chunk(b"IHDR", ihdr)]
    if color_type == 3:
        chunks.append(_png_chunk(b"PLTE", b"\x14\x19\x2e\xff\xff\xff"))
        row = b"\x00" + (b"\x00" * width)
    elif color_type == 6:
        row = b"\x00" + (b"\x14\x19\x2e\xff" * width)
    elif color_type == 2:
        row = b"\x00" + (b"\x14\x19\x2e" * width)
    else:
        raise ValueError(f"Unsupported test PNG color_type={color_type}")
    compressed = zlib.compress(row * height)
    chunks.append(_png_chunk(b"IDAT", compressed))
    chunks.append(_png_chunk(b"IEND", b""))
    return b"".join(chunks)


def _make_png_import_text(uid: str, mipmaps: bool) -> str:
    mip_val = "true" if mipmaps else "false"
    return (
        "[remap]\n\n"
        'importer="texture"\n'
        'type="CompressedTexture2D"\n'
        f'uid="{uid}"\n'
        'path="res://.godot/imported/test_asset.ctex"\n\n'
        "[deps]\n\n"
        'source_file="res://assets/sprites/test_asset.png"\n\n'
        "[params]\n\n"
        f"mipmaps/generate={mip_val}\n"
    )


def _copy_clean_project(src: Path, dst: Path) -> None:
    dst.mkdir(parents=True, exist_ok=True)
    for root, dirs, files in os.walk(src):
        root_path = Path(root)
        rel_dir = root_path.relative_to(src)
        dirs[:] = [d for d in sorted(dirs) if d not in SKIP_DIRS]
        out_dir = dst / rel_dir
        out_dir.mkdir(parents=True, exist_ok=True)
        for fname in sorted(files):
            if Path(fname).suffix.lower() in SKIP_SUFFIXES:
                continue
            rel_posix = (rel_dir / fname).as_posix() if str(rel_dir) != "." else fname
            if rel_posix == "tools/collab/local_paths.json":
                continue
            shutil.copy2(root_path / fname, out_dir / fname)


def _run_collab(
    project_dir: Path,
    *args: str,
    env: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    cmd = [sys.executable, str(COLLAB_CLI), "--project-dir", str(project_dir), *args]
    return subprocess.run(
        cmd,
        cwd=str(project_dir),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=120,
        env=env,
    )


class TestCollabRoundTripAndGates(unittest.TestCase):
    _template_tmp: tempfile.TemporaryDirectory[str]
    _template_dir: Path
    _adv_dir: Path
    _starter_zip: Path

    @classmethod
    def setUpClass(cls) -> None:
        cls._template_tmp = tempfile.TemporaryDirectory(prefix="cos_collab_tpl_")
        cls._template_dir = Path(cls._template_tmp.name) / "repo"
        cls._adv_dir = Path(cls._template_tmp.name) / "adv_repo"
        cls._starter_zip = Path(cls._template_tmp.name) / "starter.zip"
        _copy_clean_project(REPO_ROOT, cls._template_dir)
        res = _run_collab(
            cls._template_dir,
            "export-starter",
            "--skip-verify",
            "--output",
            str(cls._starter_zip),
        )
        if res.returncode != 0:
            raise RuntimeError(
                f"Failed to prepare isolated template starter:\n{res.stdout}\n{res.stderr}"
            )
        shutil.copytree(cls._template_dir, cls._adv_dir)

    @classmethod
    def tearDownClass(cls) -> None:
        cls._template_tmp.cleanup()

    def test_01_happy_path_roundtrip_export_pack_dryrun_apply_rollback(self) -> None:
        with tempfile.TemporaryDirectory(prefix="cos_roundtrip_") as tmp_root_str:
            tmp_root = Path(tmp_root_str)
            owner_dir = tmp_root / "owner_dir"
            colleague_dir = tmp_root / "colleague_dir"
            shutil.copytree(self._template_dir, owner_dir)

            target_gd_rel = "missions/s2_rd_center.gd"
            new_png_rel = "assets/sprites/prop_colleague_crate.png"
            new_imp_rel = "assets/sprites/prop_colleague_crate.png.import"

            pre_s2_sha = _sha256_file(owner_dir / target_gd_rel)
            starter_zip = tmp_root / "chronicles_of_s_starter_test.zip"

            # 1. Owner exports starter ZIP
            exp = _run_collab(
                owner_dir,
                "export-starter",
                "--skip-verify",
                "--output",
                str(starter_zip),
            )
            self.assertEqual(exp.returncode, 0, f"export-starter failed:\n{exp.stdout}\n{exp.stderr}")
            self.assertTrue(starter_zip.is_file())
            baseline_path = owner_dir / "tools" / "collab" / "baseline_manifest.json"
            self.assertTrue(baseline_path.is_file())
            pre_baseline_sha = _sha256_file(baseline_path)

            with zipfile.ZipFile(starter_zip, "r") as zf:
                self.assertIn("tools/collab/baseline_manifest.json", zf.namelist())
                zf.extractall(colleague_dir)

            # 2. Colleague performs valid Zone A edits (script + mipmapped asset + .import + literal res:// ref)
            col_gd = colleague_dir / target_gd_rel
            orig_gd_text = col_gd.read_text(encoding="utf-8")
            edited_gd_text = (
                orig_gd_text
                + '\nconst COLLEAGUE_PROP_PATH: String = "res://' + new_png_rel + '"\n'
                + "# Colleague Zone A map update\n"
            )
            col_gd.write_text(edited_gd_text, encoding="utf-8")
            (colleague_dir / new_png_rel).write_bytes(_make_png_bytes(64, 64, 6))
            (colleague_dir / new_imp_rel).write_text(
                _make_png_import_text("uid://colleaguetestcrate01", mipmaps=True),
                encoding="utf-8",
            )

            col_verify = _run_collab(colleague_dir, "verify", "--static-only")
            self.assertEqual(
                col_verify.returncode,
                0,
                f"Colleague static verify failed:\n{col_verify.stdout}\n{col_verify.stderr}",
            )

            patch_zip = tmp_root / "colleague_patch.zip"
            pack = _run_collab(
                colleague_dir,
                "pack-delta",
                "--skip-verify",
                "--output",
                str(patch_zip),
            )
            self.assertEqual(pack.returncode, 0, f"pack-delta failed:\n{pack.stdout}\n{pack.stderr}")
            self.assertTrue(patch_zip.is_file())

            with zipfile.ZipFile(patch_zip, "r") as zf:
                names = set(zf.namelist())
                self.assertIn("delta_manifest.json", names)
                self.assertIn("PATCH_SUMMARY.md", names)
                delta = json.loads(zf.read("delta_manifest.json").decode("utf-8"))
                self.assertIn(target_gd_rel, delta["modified"])
                self.assertIn(new_png_rel, delta["added"])
                self.assertIn(new_imp_rel, delta["added"])
                self.assertEqual(delta["zone_counts"]["C"], 0)
                self.assertGreaterEqual(delta["zone_counts"]["A"], 3)

            # 3. Owner runs Dry-Run import-patch -> reports created, owner main files untouched
            dry = _run_collab(owner_dir, "import-patch", "--patch", str(patch_zip), "--skip-verify")
            self.assertEqual(dry.returncode, 0, f"import-patch dry-run failed:\n{dry.stdout}\n{dry.stderr}")

            staging_root = owner_dir / ".agent_out" / "collab" / "_staging"
            self.assertTrue(staging_root.is_dir())
            report_mds = list(staging_root.glob("*/IMPORT_REPORT.md"))
            report_jsons = list(staging_root.glob("*/import_report.json"))
            self.assertEqual(len(report_mds), 1)
            self.assertEqual(len(report_jsons), 1)
            dry_report = json.loads(report_jsons[0].read_text(encoding="utf-8"))
            self.assertTrue(dry_report["passed"])
            self.assertEqual(dry_report["mode"], "dry-run")
            self.assertEqual(dry_report["conflicts"], [])

            self.assertEqual(_sha256_file(owner_dir / target_gd_rel), pre_s2_sha)
            self.assertFalse((owner_dir / new_png_rel).exists())
            self.assertEqual(_sha256_file(baseline_path), pre_baseline_sha)

            # 4. Owner runs Apply -> change lands, backup created, baseline_manifest.json updated
            apply_res = _run_collab(
                owner_dir,
                "import-patch",
                "--patch",
                str(patch_zip),
                "--apply",
                "--skip-verify",
            )
            self.assertEqual(
                apply_res.returncode,
                0,
                f"import-patch --apply failed:\n{apply_res.stdout}\n{apply_res.stderr}",
            )
            self.assertNotEqual(_sha256_file(owner_dir / target_gd_rel), pre_s2_sha)
            self.assertTrue((owner_dir / new_png_rel).is_file())
            self.assertTrue((owner_dir / new_imp_rel).is_file())
            self.assertNotEqual(_sha256_file(baseline_path), pre_baseline_sha)

            backups_root = owner_dir / ".agent_out" / "collab" / "_backups"
            backup_dirs = list(backups_root.iterdir())
            self.assertEqual(len(backup_dirs), 1)
            self.assertTrue((backup_dirs[0] / "backup_meta.json").is_file())
            self.assertTrue((backup_dirs[0] / "baseline_manifest.json").is_file())
            self.assertTrue((backup_dirs[0] / "files" / target_gd_rel).is_file())

            owner_verify = _run_collab(owner_dir, "verify", "--static-only")
            self.assertEqual(
                owner_verify.returncode,
                0,
                f"Post-apply verify failed:\n{owner_verify.stdout}\n{owner_verify.stderr}",
            )

            # 5. Owner runs Rollback -> main files & baseline_manifest.json restored to exact pre-merge hashes
            rb = _run_collab(owner_dir, "rollback")
            self.assertEqual(rb.returncode, 0, f"rollback failed:\n{rb.stdout}\n{rb.stderr}")
            self.assertEqual(_sha256_file(owner_dir / target_gd_rel), pre_s2_sha)
            self.assertEqual(_sha256_file(baseline_path), pre_baseline_sha)
            self.assertFalse((owner_dir / new_png_rel).exists())
            self.assertFalse((owner_dir / new_imp_rel).exists())

    def test_02_rejects_hardcoded_machine_paths_in_gd_and_agents(self) -> None:
        work = self._adv_dir
        gd_file = work / "missions" / "s2_rd_center.gd"
        rule_file = work / ".agents" / "rules" / "00-chronicles-core.md"
        readme_file = work / "README.md"
        orig_gd = gd_file.read_text(encoding="utf-8")
        orig_rule = rule_file.read_text(encoding="utf-8")
        orig_readme = readme_file.read_text(encoding="utf-8")
        try:
            gd_file.write_text(orig_gd + f'\n# "{_synthetic_user_path()}"\n', encoding="utf-8")
            r1 = _run_collab(work, "verify", "--static-only")
            self.assertNotEqual(r1.returncode, 0)
            self.assertIn("check_1_no_hardcoded_paths", r1.stdout)
            gd_file.write_text(orig_gd, encoding="utf-8")

            rule_file.write_text(orig_rule + f"\nRef: {_synthetic_project_path()}\n", encoding="utf-8")
            r2 = _run_collab(work, "verify", "--static-only")
            self.assertNotEqual(r2.returncode, 0)
            self.assertIn("check_1_no_hardcoded_paths", r2.stdout)
            rule_file.write_text(orig_rule, encoding="utf-8")

            readme_file.write_text(orig_readme + f"\nOwner: {_synthetic_owner_token()}\n", encoding="utf-8")
            r3 = _run_collab(work, "verify", "--static-only")
            self.assertNotEqual(r3.returncode, 0)
            self.assertIn("check_1_no_hardcoded_paths", r3.stdout)
        finally:
            gd_file.write_text(orig_gd, encoding="utf-8")
            rule_file.write_text(orig_rule, encoding="utf-8")
            readme_file.write_text(orig_readme, encoding="utf-8")

    def test_03_rejects_project_godot_aspect_tampering(self) -> None:
        work = self._adv_dir
        pg = work / "project.godot"
        orig_pg = pg.read_text(encoding="utf-8")
        try:
            self.assertIn('window/stretch/aspect="keep"', orig_pg)
            pg.write_text(
                orig_pg.replace('window/stretch/aspect="keep"', 'window/stretch/aspect="expand"'),
                encoding="utf-8",
            )
            res = _run_collab(work, "verify", "--static-only")
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("check_2_project_godot", res.stdout)
        finally:
            pg.write_text(orig_pg, encoding="utf-8")

    def test_04_blocks_zone_c_mutation_and_tampered_manifest_zone_label(self) -> None:
        work = self._adv_dir
        sam_rel = "actors/sam/sam.gd"
        sam_path = work / sam_rel
        orig_sam = sam_path.read_text(encoding="utf-8")
        with tempfile.TemporaryDirectory(prefix="cos_adv_zc_") as tmp_str:
            try:
                tampered_sam = (orig_sam + "\n# Unauthorized Zone C change\n").encode("utf-8")
                sam_path.write_bytes(tampered_sam)

                pack = _run_collab(work, "pack-delta", "--skip-verify")
                self.assertNotEqual(pack.returncode, 0)
                self.assertIn("BLOCKED", pack.stderr)

                sam_path.write_text(orig_sam, encoding="utf-8")
                tampered_zip = Path(tmp_str) / "tampered_zone.zip"
                fake_delta = {
                    "delta_version": 1,
                    "created_at": "2026-12-13T00:00:00Z",
                    "added": [],
                    "modified": [sam_rel],
                    "deleted": [],
                    "zone_counts": {"A": 1, "B": 0, "C": 0},
                    "files": {
                        sam_rel: {
                            "status": "modified",
                            "zone": "A",
                            "stream": "map",
                            "sha256": _sha256_bytes(tampered_sam),
                            "size": len(tampered_sam),
                        }
                    },
                }
                with zipfile.ZipFile(tampered_zip, "w") as zf:
                    zf.writestr(sam_rel, tampered_sam)
                    zf.writestr("delta_manifest.json", json.dumps(fake_delta))

                imp = _run_collab(work, "import-patch", "--patch", str(tampered_zip), "--skip-verify")
                self.assertNotEqual(imp.returncode, 0)
                self.assertIn("Zone C", imp.stderr)
            finally:
                sam_path.write_text(orig_sam, encoding="utf-8")

    def test_05_rejects_zip_path_traversal_and_sha256_mismatch(self) -> None:
        work = self._adv_dir
        with tempfile.TemporaryDirectory(prefix="cos_adv_zip_") as tmp_str:
            tmp_dir = Path(tmp_str)
            trav_zip = tmp_dir / "traversal.zip"
            with zipfile.ZipFile(trav_zip, "w") as zf:
                zf.writestr("../escape.txt", b"pwned")
                zf.writestr("delta_manifest.json", "{}")
            r_trav = _run_collab(work, "import-patch", "--patch", str(trav_zip), "--skip-verify")
            self.assertNotEqual(r_trav.returncode, 0)
            self.assertIn("SECURITY_ERROR", r_trav.stderr)

            rel = "missions/s2_rd_center.gd"
            payload = (work / rel).read_bytes() + b"\n# sha mismatch\n"
            bad_sha_zip = tmp_dir / "bad_sha.zip"
            bad_delta = {
                "delta_version": 1,
                "created_at": "2026-12-13T00:00:00Z",
                "added": [],
                "modified": [rel],
                "deleted": [],
                "zone_counts": {"A": 1, "B": 0, "C": 0},
                "files": {
                    rel: {
                        "status": "modified",
                        "zone": "A",
                        "stream": "map",
                        "sha256": "0" * 64,
                        "size": len(payload),
                    }
                },
            }
            with zipfile.ZipFile(bad_sha_zip, "w") as zf:
                zf.writestr(rel, payload)
                zf.writestr("delta_manifest.json", json.dumps(bad_delta))
            r_sha = _run_collab(work, "import-patch", "--patch", str(bad_sha_zip), "--skip-verify")
            self.assertNotEqual(r_sha.returncode, 0)
            self.assertIn("INTEGRITY_ERROR", r_sha.stderr)

    def test_06_rejects_broken_res_path_and_invalid_uid(self) -> None:
        work = self._adv_dir
        gd_path = work / "missions" / "s2_rd_center.gd"
        tscn_path = work / "missions" / "s2_rd_center.tscn"
        orig_gd = gd_path.read_text(encoding="utf-8")
        orig_tscn = tscn_path.read_text(encoding="utf-8")
        try:
            gd_path.write_text(
                orig_gd + '\nconst BROKEN_SCENE := "res://missions/nonexistent_stage_999.tscn"\n',
                encoding="utf-8",
            )
            r1 = _run_collab(work, "verify", "--static-only")
            self.assertNotEqual(r1.returncode, 0)
            self.assertIn("check_5_res_and_uid_references", r1.stdout)
            gd_path.write_text(orig_gd, encoding="utf-8")

            lines = orig_tscn.splitlines()
            lines.insert(
                2,
                '[ext_resource type="Script" uid="uid://invaliddeadbeef999" path="res://missions/s2_rd_center.gd" id="99_bad"]',
            )
            tscn_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
            r2 = _run_collab(work, "verify", "--static-only")
            self.assertNotEqual(r2.returncode, 0)
            self.assertIn("check_5_res_and_uid_references", r2.stdout)
        finally:
            gd_path.write_text(orig_gd, encoding="utf-8")
            tscn_path.write_text(orig_tscn, encoding="utf-8")

    def test_07_rejects_indexed_png_missing_mipmaps_unreferenced_and_missing_import(self) -> None:
        work = self._adv_dir
        gd_path = work / "missions" / "s2_rd_center.gd"
        orig_gd = gd_path.read_text(encoding="utf-8")
        cases = [
            ("indexed_png", 3, True, True, True),
            ("no_mipmaps_64px", 6, False, True, True),
            ("unreferenced_asset", 6, True, True, False),
            ("missing_import", 6, True, False, True),
        ]
        for label, color_type, mipmaps, write_import, add_ref in cases:
            with self.subTest(case=label):
                png_path = work / "assets" / "sprites" / f"prop_test_{label}.png"
                imp_path = work / "assets" / "sprites" / f"prop_test_{label}.png.import"
                try:
                    png_path.write_bytes(_make_png_bytes(64, 64, color_type))
                    if write_import:
                        imp_path.write_text(
                            _make_png_import_text(f"uid://test{label}01", mipmaps=mipmaps),
                            encoding="utf-8",
                        )
                    if add_ref:
                        png_rel = f"assets/sprites/prop_test_{label}.png"
                        gd_path.write_text(
                            orig_gd + f'\nconst TEST_ASSET := "res://{png_rel}"\n',
                            encoding="utf-8",
                        )
                    res = _run_collab(work, "verify", "--static-only")
                    self.assertNotEqual(res.returncode, 0, f"{label} should have failed verify")
                    self.assertIn("check_6_style_assets_agents", res.stdout)
                finally:
                    gd_path.write_text(orig_gd, encoding="utf-8")
                    if png_path.exists():
                        png_path.unlink()
                    if imp_path.exists():
                        imp_path.unlink()

    def test_08_rejects_missing_stage_or_forbidden_s11_in_catalog(self) -> None:
        work = self._adv_dir
        cat = work / "systems" / "campaign" / "campaign_catalog.gd"
        orig_cat = cat.read_text(encoding="utf-8")
        s11_path = work / "data" / "missions" / "s11.tres"
        try:
            cat.write_text(orig_cat.replace('"s27"', '"s26"'), encoding="utf-8")
            r1 = _run_collab(work, "verify", "--static-only")
            self.assertNotEqual(r1.returncode, 0)
            self.assertIn("check_4_stages_integrity", r1.stdout)
            cat.write_text(orig_cat, encoding="utf-8")

            s11_path.write_text('[gd_resource type="Resource" format=3]\n[resource]\n', encoding="utf-8")
            r2 = _run_collab(work, "verify", "--static-only")
            self.assertNotEqual(r2.returncode, 0)
            self.assertIn("check_4_stages_integrity", r2.stdout)
        finally:
            cat.write_text(orig_cat, encoding="utf-8")
            if s11_path.exists():
                s11_path.unlink()

    def test_09_detects_three_way_conflict_and_blocks_apply(self) -> None:
        with tempfile.TemporaryDirectory(prefix="cos_conflict_") as tmp_root_str:
            tmp_root = Path(tmp_root_str)
            owner_dir = tmp_root / "owner"
            colleague_dir = tmp_root / "colleague"
            shutil.copytree(self._template_dir, owner_dir)
            with zipfile.ZipFile(self._starter_zip, "r") as zf:
                zf.extractall(colleague_dir)

            rel = "missions/s2_rd_center.gd"
            (colleague_dir / rel).write_text(
                (colleague_dir / rel).read_text(encoding="utf-8") + "\n# Colleague edit A\n",
                encoding="utf-8",
            )
            patch_zip = tmp_root / "conflict_patch.zip"
            pack = _run_collab(colleague_dir, "pack-delta", "--skip-verify", "--output", str(patch_zip))
            self.assertEqual(pack.returncode, 0)

            owner_content = (owner_dir / rel).read_text(encoding="utf-8") + "\n# Owner edit B\n"
            (owner_dir / rel).write_text(owner_content, encoding="utf-8")
            owner_sha = _sha256_file(owner_dir / rel)

            dry = _run_collab(owner_dir, "import-patch", "--patch", str(patch_zip), "--skip-verify")
            self.assertNotEqual(dry.returncode, 0)
            latest_report = json.loads(
                (owner_dir / ".agent_out" / "collab" / "latest_import_report.json").read_text(encoding="utf-8")
            )
            self.assertFalse(latest_report["passed"])
            self.assertEqual(len(latest_report["conflicts"]), 1)
            self.assertEqual(latest_report["conflicts"][0]["path"], rel)

            apply_res = _run_collab(
                owner_dir,
                "import-patch",
                "--patch",
                str(patch_zip),
                "--apply",
                "--skip-verify",
            )
            self.assertNotEqual(apply_res.returncode, 0)
            self.assertIn("ABORT_APPLY", apply_res.stderr)
            self.assertEqual(_sha256_file(owner_dir / rel), owner_sha)

    def test_10_resolve_paths_and_verify_nonexistent_exe_fail_cleanly_without_traceback(self) -> None:
        work = self._adv_dir
        missing_godot = str(work / "nonexistent_godot_472.exe")
        missing_python = str(work / "nonexistent_python_315.exe")

        r_godot = _run_collab(work, "resolve-paths", "--godot-exe", missing_godot)
        self.assertEqual(r_godot.returncode, 1)
        self.assertIn("ERROR:", r_godot.stderr)
        self.assertNotIn("Traceback", r_godot.stdout + r_godot.stderr)

        r_py = _run_collab(work, "resolve-paths", "--python-exe", missing_python)
        self.assertEqual(r_py.returncode, 1)
        self.assertIn("ERROR:", r_py.stderr)
        self.assertNotIn("Traceback", r_py.stdout + r_py.stderr)

        r_ver = _run_collab(work, "verify", "--mode", "quick", "--godot-exe", missing_godot)
        self.assertNotEqual(r_ver.returncode, 0)
        self.assertIn("godot_0_resolve", r_ver.stdout)
        self.assertNotIn("Traceback", r_ver.stdout + r_ver.stderr)

    def test_11_import_patch_staging_inherits_godot_exe_from_local_paths_json(self) -> None:
        with tempfile.TemporaryDirectory(prefix="cos_inherit_lp_") as tmp_root_str:
            tmp_root = Path(tmp_root_str)
            owner_dir = tmp_root / "owner"
            colleague_dir = tmp_root / "colleague"
            shutil.copytree(self._template_dir, owner_dir)
            with zipfile.ZipFile(self._starter_zip, "r") as zf:
                zf.extractall(colleague_dir)

            rel = "missions/s2_rd_center.gd"
            (colleague_dir / rel).write_text(
                (colleague_dir / rel).read_text(encoding="utf-8") + "\n# Colleague local_paths inherit test\n",
                encoding="utf-8",
            )
            patch_zip = tmp_root / "inherit_patch.zip"
            pack = _run_collab(colleague_dir, "pack-delta", "--skip-verify", "--output", str(patch_zip))
            self.assertEqual(pack.returncode, 0, f"pack-delta failed:\n{pack.stdout}\n{pack.stderr}")

            helper_py = tmp_root / "mock_godot_helper.py"
            helper_py.write_text(
                "import json, pathlib, sys\n"
                "args = sys.argv[1:]\n"
                "if '--import' in args:\n"
                "    print('MOCK_GODOT_IMPORT_OK')\n"
                "    sys.exit(0)\n"
                "if 'res://tests/run_parse_check.gd' in args:\n"
                "    out = pathlib.Path('.agent_out/tests/parse_check.json')\n"
                "    out.parent.mkdir(parents=True, exist_ok=True)\n"
                "    out.write_text(json.dumps({'total': 176, 'passed_count': 176, 'failed_count': 0}), encoding='utf-8')\n"
                "    print('PARSE_CHECK total=176 passed=176 failed=0')\n"
                "    sys.exit(0)\n"
                "if 'res://addons/gut/gut_cmdln.gd' in args:\n"
                "    out = pathlib.Path('.agent_out/tests/collab_junit_0.xml')\n"
                "    out.parent.mkdir(parents=True, exist_ok=True)\n"
                "    cases = ''.join(f'<testcase name=\"t{i}\" status=\"pass\"/>' for i in range(621))\n"
                "    out.write_text(f'<testsuites tests=\"621\" failures=\"0\"><testsuite>{cases}</testsuite></testsuites>', encoding='utf-8')\n"
                "    print('621/621 passed.')\n"
                "    sys.exit(0)\n"
                "sys.exit(2)\n",
                encoding="utf-8",
            )
            mock_godot = tmp_root / "stub_godot.cmd"
            mock_godot.write_text(
                '@echo off\r\n"%MOCK_PY%" "%MOCK_HELPER%" %*\r\nexit /b %ERRORLEVEL%\r\n',
                encoding="utf-8",
            )

            lp_path = owner_dir / ".agent_out" / "collab" / "local_paths.json"
            lp_path.parent.mkdir(parents=True, exist_ok=True)
            lp_path.write_text(
                json.dumps({"godot_exe": str(mock_godot), "python_exe": sys.executable}, indent=2),
                encoding="utf-8",
            )

            isolated_env = os.environ.copy()
            isolated_env.pop("GODOT_EXE", None)
            sys_root = isolated_env.get("SystemRoot", r"C:\Windows")
            isolated_env["PATH"] = str(Path(sys_root) / "System32")
            isolated_env["USERPROFILE"] = str(tmp_root / "empty_userprofile")
            isolated_env["ProgramFiles"] = str(tmp_root / "empty_pf")
            isolated_env["ProgramFiles(x86)"] = str(tmp_root / "empty_pf86")
            isolated_env["LOCALAPPDATA"] = str(tmp_root / "empty_localappdata")
            isolated_env["MOCK_PY"] = sys.executable
            isolated_env["MOCK_HELPER"] = str(helper_py)

            # Run import-patch WITHOUT --skip-verify and WITHOUT --godot-exe:
            # staging verification must inherit godot_exe from owner_dir/.agent_out/collab/local_paths.json.
            imp = _run_collab(owner_dir, "import-patch", "--patch", str(patch_zip), env=isolated_env)
            self.assertEqual(imp.returncode, 0, f"import-patch failed:\n{imp.stdout}\n{imp.stderr}")

            rep = json.loads((owner_dir / ".agent_out" / "collab" / "latest_import_report.json").read_text(encoding="utf-8"))
            self.assertTrue(rep["passed"])
            check_ids = {c["id"]: c["passed"] for c in rep["verify_report"]["checks"]}
            self.assertNotIn("godot_0_resolve", check_ids)
            self.assertTrue(check_ids.get("godot_1_import"))
            self.assertTrue(check_ids.get("godot_2_parse_check"))
            self.assertTrue(check_ids.get("godot_3_gut"))

    def test_12_powershell_scripts_handle_spaces_in_godot_path(self) -> None:
        with tempfile.TemporaryDirectory(prefix="cos_ps_spaces_") as tmp_root_str:
            tmp_root = Path(tmp_root_str)
            proj = tmp_root / "proj copy"
            (proj / "tools" / "collab").mkdir(parents=True, exist_ok=True)
            (proj / "tests").mkdir(parents=True, exist_ok=True)
            shutil.copy2(REPO_ROOT / "project.godot", proj / "project.godot")
            shutil.copy2(SCRIPT_DIR / "setup_env.ps1", proj / "tools" / "collab" / "setup_env.ps1")
            shutil.copy2(REPO_ROOT / "tests" / "run_e2e.ps1", proj / "tests" / "run_e2e.ps1")

            mock_dir = tmp_root / "mock dir"
            mock_dir.mkdir(parents=True, exist_ok=True)
            helper_py = mock_dir / "mock ps helper.py"
            helper_py.write_text(
                "import json, pathlib, sys\n"
                "args = sys.argv[1:]\n"
                "proj = pathlib.Path(args[args.index('--path') + 1]) if '--path' in args else pathlib.Path('.')\n"
                "if '--import' in args:\n"
                "    print('MOCK_IMPORT_OK')\n"
                "    sys.exit(0)\n"
                "if 'res://tests/run_parse_check.gd' in args:\n"
                "    out = proj / '.agent_out' / 'tests' / 'parse_check.json'\n"
                "    out.parent.mkdir(parents=True, exist_ok=True)\n"
                "    out.write_text(json.dumps({'total': 176, 'passed_count': 176, 'failed_count': 0}), encoding='utf-8')\n"
                "    print('PARSE_CHECK total=176 passed=176 failed=0')\n"
                "    sys.exit(0)\n"
                "if 'res://addons/gut/gut_cmdln.gd' in args:\n"
                "    out = proj / '.agent_out' / 'tests' / 'junit.xml'\n"
                "    out.parent.mkdir(parents=True, exist_ok=True)\n"
                "    out.write_text('<testsuites tests=\"1\" failures=\"0\"><testsuite><testcase name=\"t1\" status=\"pass\"/></testsuite></testsuites>', encoding='utf-8')\n"
                "    print('1/1 passed.')\n"
                "    sys.exit(0)\n"
                "sys.exit(2)\n",
                encoding="utf-8",
            )
            mock_godot = mock_dir / "mock godot.cmd"
            mock_godot.write_text(
                '@echo off\r\n"%MOCK_PY%" "%MOCK_HELPER%" %*\r\nexit /b %ERRORLEVEL%\r\n',
                encoding="utf-8",
            )

            ps_env = os.environ.copy()
            ps_env["MOCK_PY"] = sys.executable
            ps_env["MOCK_HELPER"] = str(helper_py)

            setup_res = subprocess.run(
                [
                    "powershell",
                    "-NoProfile",
                    "-ExecutionPolicy",
                    "Bypass",
                    "-File",
                    str(proj / "tools" / "collab" / "setup_env.ps1"),
                    "-GodotExe",
                    str(mock_godot),
                    "-PythonExe",
                    sys.executable,
                ],
                cwd=str(proj),
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=60,
                env=ps_env,
            )
            self.assertEqual(setup_res.returncode, 0, f"setup_env.ps1 failed:\n{setup_res.stdout}\n{setup_res.stderr}")
            self.assertIn("SETUP_ENV_OK", setup_res.stdout)
            lp = json.loads((proj / ".agent_out" / "collab" / "local_paths.json").read_text(encoding="utf-8"))
            self.assertEqual(lp["godot_exe"], str(mock_godot))

            e2e_res = subprocess.run(
                [
                    "powershell",
                    "-NoProfile",
                    "-ExecutionPolicy",
                    "Bypass",
                    "-File",
                    str(proj / "tests" / "run_e2e.ps1"),
                    "-GodotExe",
                    str(mock_godot),
                    "-ProjectDir",
                    str(proj),
                ],
                cwd=str(proj),
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=60,
                env=ps_env,
            )
            self.assertEqual(e2e_res.returncode, 0, f"run_e2e.ps1 failed:\n{e2e_res.stdout}\n{e2e_res.stderr}")
            self.assertIn("E2E_STATUS: PASS", e2e_res.stdout)


if __name__ == "__main__":
    unittest.main(verbosity=2)
