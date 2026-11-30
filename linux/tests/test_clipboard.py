"""Integration tests with real Cliphist/ImageMagick and isolated desktop commands.

Run: python3 -m unittest discover -s linux/tests -v
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "linux/hypr/clipboard-paste.sh"

DESKTOP = r'''#!/usr/bin/env python3
import json, os, pathlib, sys
root = pathlib.Path(os.environ["TEST_ROOT"])
name = pathlib.Path(sys.argv[0]).name
if name == "hyprctl":
    changed = os.environ.get("FOCUS_CHANGED") and (root / "menu").exists()
    print(json.dumps({"address": "0x2" if changed else "0x1",
                      "class": os.environ.get("APP", "editor")}))
elif name == "fuzzel":
    if os.environ.get("STREAM_FIRST_LINE"):
        data = sys.stdin.buffer.readline()
        assert not (root / "late-decode").exists(), "picker waited for image decoding"
    else:
        data = sys.stdin.buffer.read()
    (root / "menu").write_bytes(data)
    (root / "args").write_text(json.dumps(sys.argv[1:]))
    for line in data.splitlines():
        if b"\0icon\x1f" in line:
            image = pathlib.Path(os.fsdecode(line.split(b"\0icon\x1f")[1]))
            assert image.read_bytes().startswith(b"\x89PNG\r\n\x1a\n")
            assert image.parent.stat().st_mode & 0o777 == 0o700
    status = int(os.environ.get("PICKER_STATUS", "0"))
    if status:
        sys.exit(status)
    selection = os.environ.get("SELECTION", "text")
    if selection == "invalid":
        print("not-an-id")
    else:
        lines = data.splitlines()
        line = next(x for x in lines if (b"\0icon\x1f" in x) == (selection == "image"))
        sys.stdout.buffer.write(line.split(b"\0")[0] + b"\n")
elif name == "wl-copy":
    (root / "copied").write_bytes(sys.stdin.buffer.read())
elif name == "wtype":
    (root / "keys").write_text(json.dumps(sys.argv[1:]))
'''


@unittest.skipUnless(shutil.which("cliphist") and shutil.which("magick"),
                     "requires cliphist and ImageMagick")
class ClipboardTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="clipboard-test.")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        (self.root / "runtime").mkdir()
        self.env = dict(os.environ, TEST_ROOT=str(self.root),
                        XDG_RUNTIME_DIR=str(self.root / "runtime"),
                        PATH=f"{self.bin}:{os.environ['PATH']}")
        driver = self.bin / "desktop"
        driver.write_text(DESKTOP)
        driver.chmod(0o755)
        for tool in ("hyprctl", "fuzzel", "wl-copy", "wtype"):
            (self.bin / tool).symlink_to(driver)
        # Pass explicit flags so neither the real history nor user config is used.
        import shlex
        cliphist = self.bin / "cliphist"
        cliphist.write_text("#!/bin/sh\nexec " + shlex.quote(shutil.which("cliphist"))
                            + ' -config-path "$TEST_ROOT/config"'
                            + ' -db-path "$TEST_ROOT/db" "$@"\n')
        cliphist.chmod(0o755)
        self.text = b"  clipboard test\nsecond line\twith tab\n\n"
        self.store(self.text)
        image = subprocess.check_output(["magick", "-size", "160x80", "xc:gold", "png:-"])
        self.image = image
        self.store(image)

    def store(self, data):
        subprocess.run(["cliphist", "store"], input=data, env=self.env, check=True)

    def run_picker(self, **env):
        result = subprocess.run(["bash", str(SCRIPT)], env=dict(self.env, **env),
                                capture_output=True, timeout=10)
        self.assertEqual(list((self.root / "runtime").iterdir()), [], "temporary files leaked")
        return result

    def test_text_and_terminal_shortcuts(self):
        for app in ("editor", "com.mitchellh.ghostty", "kitty", "Alacritty", "foot"):
            with self.subTest(app=app):
                result = self.run_picker(APP=app)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual((self.root / "copied").read_bytes(), self.text)
                keys = json.loads((self.root / "keys").read_text())
                self.assertEqual(keys, ["-M", "ctrl", "-k", "v", "-m", "ctrl"] if app == "editor"
                                 else ["-M", "ctrl", "-M", "shift", "-k", "v", "-m", "shift", "-m", "ctrl"])

    def test_image_preview_and_original_bytes(self):
        result = self.run_picker(SELECTION="image")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(b"\0icon\x1f", (self.root / "menu").read_bytes())
        self.assertEqual((self.root / "copied").read_bytes(), self.image)
        args = json.loads((self.root / "args").read_text())
        self.assertIn("image-size-ratio=0.5", args)
        self.assertIn("--only-match", args)
        self.assertNotIn("--image-size-ratio", args)

    def test_cancel_and_custom_actions_do_not_copy_or_paste(self):
        for status in ("2", "10", "19"):
            result = self.run_picker(PICKER_STATUS=status)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse((self.root / "copied").exists())
            self.assertFalse((self.root / "keys").exists())

    def test_picker_failure_is_reported(self):
        result = self.run_picker(PICKER_STATUS="22")
        self.assertEqual(result.returncode, 22)
        self.assertIn(b"fuzzel failed", result.stderr)
        self.assertFalse((self.root / "copied").exists())

    def test_invalid_selection_does_not_copy_or_paste(self):
        self.assertEqual(self.run_picker(SELECTION="invalid").returncode, 0)
        self.assertFalse((self.root / "copied").exists())
        self.assertFalse((self.root / "keys").exists())

    def test_focus_change_prevents_paste(self):
        self.assertEqual(self.run_picker(FOCUS_CHANGED="1").returncode, 0)
        self.assertEqual((self.root / "copied").read_bytes(), self.text)
        self.assertFalse((self.root / "keys").exists())

    def test_empty_history_does_not_open_picker(self):
        subprocess.run(["cliphist", "wipe"], env=self.env, check=True)
        self.assertEqual(self.run_picker().returncode, 0)
        self.assertFalse((self.root / "menu").exists())

    def test_jpeg_preview_preserves_original_bytes(self):
        jpeg = subprocess.check_output(["magick", "-size", "160x80", "xc:blue", "jpeg:-"])
        self.store(jpeg)
        result = self.run_picker(SELECTION="image")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.root / "copied").read_bytes(), jpeg)

    def test_picker_receives_text_before_older_image_is_decoded(self):
        self.store(b"newest text entry")
        wrapper = self.bin / "cliphist"
        wrapper.write_text(wrapper.read_text().replace(
            "\nexec ", '\nif [ "$1" = decode ]; then sleep 1; touch "$TEST_ROOT/late-decode"; fi\nexec '))
        result = self.run_picker(STREAM_FIRST_LINE="1", PICKER_STATUS="2")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn(b"\0icon\x1f", (self.root / "menu").read_bytes())


class InstallerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="clipboard-installer-test.")
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.env = dict(os.environ, HOME=str(self.home),
                        PATH=f"{self.bin}:{os.environ['PATH']}",
                        HYPRLAND_INSTANCE_SIGNATURE="test")
        for tool, body in {
            "pacman": 'exit "${MISSING_PACKAGES:-0}"',
            "sudo": 'printf "%s\\n" "$*" > "$HOME/packages"',
            "hyprctl": 'printf "%s\\n" "$*" > "$HOME/reloaded"',
        }.items():
            target = self.bin / tool
            target.write_text("#!/bin/sh\n" + body + "\n")
            target.chmod(0o755)

    def assert_installed(self):
        target = self.home / ".local/bin/clipboard-paste"
        self.assertEqual(target.read_bytes(), SCRIPT.read_bytes())
        self.assertEqual(target.stat().st_mode & 0o777, 0o755)

    def test_separate_installer_with_and_without_missing_packages(self):
        for missing in ("0", "127"):
            result = subprocess.run(["bash", str(ROOT / "linux/install-clipboard.sh")],
                                    env=dict(self.env, MISSING_PACKAGES=missing),
                                    capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assert_installed()
            self.assertEqual((self.home / "reloaded").read_text(), "reload\n")
            self.assertEqual((self.home / "packages").exists(), missing != "0")
            if missing != "0":
                self.assertIn("-S --needed cliphist fuzzel wl-clipboard wtype jq file imagemagick",
                              (self.home / "packages").read_text())

    def test_central_desktop_installation_and_omarchy_exclusion(self):
        import shlex
        source = (ROOT / "install.sh").read_text().rsplit('\nmain "$@"', 1)[0]
        for omarchy in (False, True):
            with self.subTest(omarchy=omarchy), tempfile.TemporaryDirectory() as home:
                # Avoid downloading tmux plugins; verify only local installation.
                (Path(home) / ".config/tmux/plugins/tpm/.git").mkdir(parents=True)
                commands = source + "\nDOTFILES_DIR=" + shlex.quote(str(ROOT))
                # The central installer chmods source scripts; avoid changing
                # unrelated repository permissions while exercising its links.
                commands += "\nfind() { :; }\nOS=Linux\nis_omarchy() { return " + ("0" if omarchy else "1") + "; }\ninstall_links\n"
                harness = Path(home) / "install-test.sh"
                harness.write_text(commands)
                result = subprocess.run(["bash", str(harness)], text=True,
                                        env=dict(self.env, HOME=home), capture_output=True)
                self.assertEqual(result.returncode, 0, result.stderr)
                target = Path(home) / ".local/bin/clipboard-paste"
                self.assertEqual(target.exists(), not omarchy)
                if not omarchy:
                    self.assertEqual(target.read_bytes(), SCRIPT.read_bytes())
                    self.assertEqual((Path(home) / ".config/hypr").resolve(), ROOT / "linux/hypr")
                else:
                    self.assertFalse((Path(home) / ".config/fuzzel").exists())
