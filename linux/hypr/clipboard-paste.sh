#!/usr/bin/env bash
set -euo pipefail

# Keep previews private and remove them when the picker closes.
umask 077
tmp=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/clipboard-paste.XXXXXXXX")
producer=
cleanup() {
    if [[ -n "$producer" ]]; then
        kill "$producer" 2>/dev/null || true
        wait "$producer" 2>/dev/null || true
    fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

window=$(hyprctl activewindow -j)
address=$(jq -r '.address // empty' <<< "$window")
app=$(jq -r '.class // ""' <<< "$window")
cliphist list > "$tmp/list"
[[ -s "$tmp/list" ]] || exit 0

build_menu() {
    local entry id label preview
    local png_preview='^\[\[ binary data .* png [0-9]+x[0-9]+ \]\]$'
    while IFS= read -r entry; do
        id=${entry%%$'\t'*}
        [[ "$id" =~ ^[0-9]+$ ]] || continue
        label=${entry#*$'\t'}
        preview=
        # Fuzzel can load PNGs itself. Avoid starting ImageMagick for every
        # screenshot; only convert image formats unsupported by its icon loader.
        if [[ "$label" =~ $png_preview ]]; then
            if cliphist decode <<< "$entry" > "$tmp/$id.png"; then
                preview="$tmp/$id.png"
            fi
        elif [[ "$label" == '[[ binary data '* ]]; then
            if cliphist decode <<< "$entry" > "$tmp/$id.data" &&
               [[ $(file -b --mime-type "$tmp/$id.data") == image/* ]] &&
               magick "$tmp/$id.data[0]" -thumbnail 512x512 "$tmp/$id.png" 2>/dev/null; then
                preview="$tmp/$id.png"
            fi
        fi
        if [[ -n "$preview" ]]; then
            printf '%s\t%s\0icon\x1f%s\n' "$id" "Image: $label" "$preview"
        else
            printf '%s\n' "$entry"
        fi
    done < "$tmp/list"
}

# Stream entries as they become ready so the picker opens before all images
# have been decoded. Stop the producer before deleting its private files.
mkfifo "$tmp/menu"
build_menu > "$tmp/menu" &
producer=$!

# These overrides apply only to this picker, not the application launcher.
# image-size-ratio is an INI setting, not a standalone command-line option.
if selected=$(fuzzel --dmenu --no-sort --only-match --with-nth 2 \
    --placeholder "Search clipboard..." --line-height 80 --lines 6 \
    --override icons-enabled=yes --override image-size-ratio=0.5 < "$tmp/menu"); then
    :
else
    status=$?
    # Escape and custom actions must never paste the old clipboard.
    case "$status" in
        2|1[0-9]) exit 0 ;;
        *) printf 'clipboard-paste: fuzzel failed (exit %s)\n' "$status" >&2; exit "$status" ;;
    esac
fi
id=${selected%%$'\t'*}
[[ "$id" =~ ^[0-9]+$ ]] || exit 0
# Cliphist 0.7 expects a tab-delimited ID on stdin. A here-string containing
# only the ID adds a newline that becomes part of the ID and fails to decode.
printf '%s\t' "$id" | cliphist decode > "$tmp/selected"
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
