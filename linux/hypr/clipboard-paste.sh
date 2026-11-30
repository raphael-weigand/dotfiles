#!/usr/bin/env bash
set -euo pipefail

# Keep previews private and remove them when the picker closes.
umask 077
tmp=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/clipboard-paste.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

window=$(hyprctl activewindow -j)
address=$(jq -r '.address // empty' <<< "$window")
app=$(jq -r '.class // ""' <<< "$window")
cliphist list > "$tmp/list"
[[ -s "$tmp/list" ]] || exit 0

while IFS= read -r entry; do
    id=${entry%%$'\t'*}
    [[ "$id" =~ ^[0-9]+$ ]] || continue
    label=${entry#*$'\t'}
    if [[ "$label" == *'[[ binary data'* ]]; then
        if cliphist decode <<< "$entry" > "$tmp/$id.data" &&
           [[ $(file -b --mime-type "$tmp/$id.data") == image/* ]] &&
           magick "$tmp/$id.data[0]" -thumbnail 128x128 "$tmp/$id.png" 2>/dev/null; then
            printf '%s\t%s\0icon\x1f%s\n' "$id" "Image: $label" "$tmp/$id.png"
            continue
        fi
    fi
    printf '%s\n' "$entry"
done < "$tmp/list" > "$tmp/menu"

# Escape or any custom action must never paste the old clipboard.
if ! selected=$(fuzzel --dmenu --no-sort --with-nth 2 --placeholder "Search clipboard..." --line-height 48 --image-size-ratio 1 < "$tmp/menu"); then
    exit 0
fi
id=${selected%%$'\t'*}
[[ "$id" =~ ^[0-9]+$ ]] || exit 0
cliphist decode <<< "$id" > "$tmp/selected"
wl-copy < "$tmp/selected"

# Wait for focus to return; never paste into a different window.
[[ -n "$address" && "$address" != 0x0 ]] || exit 0
for ((i=0; i<20; i++)); do
    if [[ $(hyprctl activewindow -j | jq -r '.address // empty') == "$address" ]]; then
        sleep 0.1
        [[ $(hyprctl activewindow -j | jq -r '.address // empty') == "$address" ]] || exit 0
        case "${app,,}" in
            *ghostty*|*kitty*|*alacritty*|*foot*)
                wtype -M ctrl -M shift -k v -m shift -m ctrl ;;
            *) wtype -M ctrl -k v -m ctrl ;;
        esac
        exit 0
    fi
    sleep 0.05
done
