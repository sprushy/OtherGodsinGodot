"""Exercise the release generator and the shipping Godot reader against the same files."""
import json
import os
import plistlib
import random
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/ci"))
from build_desktop_deltas import prepare, sha256, write_patch


class DesktopDeltaTest(unittest.TestCase):
    def exercise(self, platform):
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            game_data = random.Random(771).randbytes(4 * 1024 * 1024)
            engine = os.environ.get("GODOT_EXE") or "godot"
            for version in (1, 3):
                root = folder / str(version)
                if platform == "macos":
                    root /= "Other Gods.app"
                root.mkdir(parents=True)
                if platform == "macos":
                    data = root / "Contents/Resources/Game.pck"
                    data.parent.mkdir(parents=True)
                    executable = root / "Contents/MacOS/Game"
                    executable.parent.mkdir()
                    if sys.platform == "darwin":
                        subprocess.run(
                            ["clang", "-x", "c", "-", "-o", str(executable)],
                            input="int main(void) { return 0; }",
                            text=True,
                            check=True,
                            capture_output=True,
                        )
                    else:
                        executable.write_bytes(b"fixture executable")
                    executable.chmod(0o755)
                    (root / "Contents/Info.plist").write_bytes(plistlib.dumps({
                        "CFBundleIdentifier": "com.sprushy.othergods.test", "CFBundleExecutable": "Game",
                        "CFBundlePackageType": "APPL", "CFBundleVersion": str(version),
                    }))
                else:
                    data = root / "OtherGods.exe"
                data.write_bytes(game_data if version == 1 else b"a new header" + game_data)
                (data.parent / ("removed.txt" if version == 1 else "added.txt")).write_text(str(version))
                archive = folder / f"{version}.zip"
                if platform == "macos" and sys.platform == "darwin":
                    (data.parent / "data-link").symlink_to(data.name)
                    subprocess.run(["codesign", "--force", "--sign", "-", root], check=True)
                    subprocess.run(["ditto", "-c", "-k", "--keepParent", root, archive], check=True)
                else:
                    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as out:
                        for path in root.rglob("*"):
                            if path.is_file():
                                out.write(path, path.relative_to(root.parent if platform == "macos" else root))
                canonical = folder / "target.zip"
                current, locations = prepare(archive, canonical, platform, f"v1.0.{version}")
                if version == 1:
                    base, install, old_data = current, root, data

            write_patch(folder, archive.stat().st_size, canonical, sha256(canonical), current, locations, base)
            patch = next(folder.glob("*.delta"))
            self.assertLess(patch.stat().st_size, archive.stat().st_size // 4)
            if platform == "windows":
                old_data = old_data.rename(install / "Player's copy.exe")
            rebuilt = folder / "rebuilt.zip"
            replay = [engine, "--headless", "--path", str(ROOT), "--script",
                      "scripts/ci/desktop_delta_apply_test.gd", "--", str(patch), str(rebuilt),
                      str(install), str(old_data) if platform == "windows" else "-"]
            subprocess.run(replay, check=True, timeout=90)
            self.assertEqual(sha256(rebuilt), sha256(canonical))
            with zipfile.ZipFile(archive) as original, zipfile.ZipFile(rebuilt) as result:
                self.assertEqual(original.namelist(), result.namelist())
                for entry in original.infolist():
                    self.assertEqual(original.read(entry), result.read(entry.filename))
                    self.assertEqual(entry.external_attr, result.getinfo(entry.filename).external_attr)
            if platform == "macos" and sys.platform == "darwin":
                staged = folder / "stage"
                subprocess.run(["ditto", "-x", "-k", rebuilt, staged], check=True)
                subprocess.run(["codesign", "--verify", "--deep", "--strict", staged / root.name], check=True)
                self.assertTrue((staged / root.name / "Contents/Resources/data-link").is_symlink())

            # A damaged block in the old installation must reject the patch
            # before the installer ever sees the reconstructed archive.
            with old_data.open("r+b") as file:
                file.seek(len(game_data) // 2)
                file.write(b"changed")
            self.assertEqual(subprocess.run(replay, timeout=90).returncode, 1)
            descriptor = json.loads(patch.with_suffix(".delta.json").read_text())
            self.assertEqual(descriptor["size"], patch.stat().st_size)
            self.assertEqual(descriptor["base"], "v1.0.1")
            self.assertEqual(descriptor["target"], "v1.0.3")

            subprocess.run(replay[:-4] + ["fallback", str(patch), str(rebuilt), "-"], check=True, timeout=90)
            self.assertFalse(patch.exists())
            self.assertFalse(rebuilt.exists())

    def test_windows(self):
        self.exercise("windows")

    def test_macos(self):
        self.exercise("macos")


if __name__ == "__main__":
    unittest.main()
