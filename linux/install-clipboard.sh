#!/usr/bin/env bash
set -euo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
sudo pacman -S --needed cliphist fuzzel wl-clipboard wtype jq file imagemagick
install -Dm755 "$dir/hypr/clipboard-paste.sh" "$HOME/.local/bin/clipboard-paste"
if command -v hyprctl >/dev/null && [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    hyprctl reload
fi
printf 'Clipboard installed. Use Super+V with the dotfiles Hyprland bindings.\n'
