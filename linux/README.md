# Linux-specific configuration

Add configuration here only when it differs from the shared files in `common/`.

## Hyprland clipboard history

Super+V runs `~/.local/bin/clipboard-paste`. Install or update it independently
with `./linux/install-clipboard.sh`; the central `./install.sh` also installs it
on the regular Arch desktop path. The Omarchy path remains unchanged.
The separate installer only requests package installation when dependencies are
missing, then installs the executable and reloads the active Hyprland session.

The picker streams Cliphist entries into Fuzzel instead of waiting for all image
previews. PNG screenshots are decoded directly; other image formats are converted
to PNG with ImageMagick. The picker shows six rows of 80 pixels, and Fuzzel's large image preview
is enabled when only a few matches remain. These overrides only affect this
picker; the normal Fuzzel configuration is unchanged. Images live in a private
temporary runtime directory. Closing the picker stops its producer and removes
the directory, including on Escape and handled termination signals.

Selection copies the original bytes and sends Ctrl+V, or Ctrl+Shift+V for Ghostty,
Kitty, Alacritty and Foot, after checking that focus has returned to the original
window. Escape and custom Fuzzel actions never copy or paste. The shared Ghostty
configuration explicitly restores Ctrl+Shift+V after `keybind = clear`, because
the automatic paste needs that binding. Existing Ghostty processes need to reload
their configuration or be restarted to pick up this binding.

### Failure diagnosed on 2026-11-30

The installed Fuzzel 1.15.0 rejected `--image-size-ratio 1`: this is an INI setting,
so it must be passed as `--override image-size-ratio=...`. The original script
treated that startup error as cancellation, making Super+V appear unresponsive.
There was also a second failure after selection: `cliphist decode <<< "$id"`
sent an ID with a trailing newline, which Cliphist 0.7.0 rejected. The script now
sends a tab-delimited ID with `printf`. Fuzzel's cancellation exit code is 2;
unexpected failures are reported instead of silently discarded.

Permissions, the installed executable, the active Lua binding, and both
`wl-paste --watch cliphist store` processes were checked on the running session.
The image protocol (`NUL`, `icon`, unit separator, PNG path) follows the
[official Cliphist 0.7.0 Fuzzel reference](https://github.com/sentriz/cliphist/blob/v0.7.0/contrib/cliphist-fuzzel-img).
The newer upstream script uses a different list API, so it is not a direct
replacement for the installed Cliphist version.

Run isolated integration checks with:

```sh
python3 -B -m unittest discover -s linux/tests -v
bash -n linux/hypr/clipboard-paste.sh linux/install-clipboard.sh install.sh
```

The tests use real Cliphist and ImageMagick with a separate history and simulated
desktop commands. They cover exact text/image bytes, previews, shortcuts,
cancellation, errors, focus changes, cleanup, and both installer paths.

Live validation on this machine also passed: Escape without clipboard changes,
actual paste into a dedicated Ghostty capture window, Ctrl+V delivery to a window
with a non-terminal class, PNG clipboard transfer, and visual thumbnail inspection.
With the full history (750 entries, 131 images), the picker became visible after
0.144 seconds. Both Hyprland and the running Ghostty configuration were reloaded
(the latter through its GTK D-Bus `reload-config` action).
