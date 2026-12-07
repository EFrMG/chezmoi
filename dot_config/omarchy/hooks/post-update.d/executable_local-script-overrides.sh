#!/bin/bash
# Keep the local copies in ~/.local/bin of Omarchy scripts working as expected upstream after `omarchy update`.
#
# Browsers launch the yt-dlp host by the absolute path in their native messaging manifest, and Omarchy rewrites those manifests (omarchy-install-chromium-ytdlp), so point them back at the local copy.
# Each local copy has a snapshot of the stock script it was made from in ~/.local/share/omarchy-overrides/stock-commands/. When the stock script changes, print a diagnostic (lines changed and the diff command) in the update terminal and send it as a notification with a button that copies it; upstream improvements can then be merged by hand.
# Afterwards, refresh the snapshot:
#   cp /usr/bin/<name> <snapshot>

overrides=(omarchy-capture-screenrecording omarchy-chromium-ytdlp-host)
local_bin="$HOME/.local/bin"
stock_dir="$HOME/.local/share/omarchy-overrides/stock-commands"

# report <title> <body>: print the diagnostic in the `omarchy update` terminal (and its log), and send it as a notification that stays until dismissed, with a button that copies the whole diagnostic.
report() {
  local title=$1 body=$2

  printf '\n%s\n%s\n' "$title" "$body"

  omarchy-notification-send -u normal --sticky "$title" "$body" \
    --action "Copy diagnostic" wl-copy --with "$title"$'\n'"$body"
}

# 1. yt-dlp native messaging manifests
ytdlp_host="$local_bin/omarchy-chromium-ytdlp-host"
if [[ -x $ytdlp_host ]]; then
  for manifest in "$HOME"/.config/*/NativeMessagingHosts/com.omarchy.ytdlp.json \
    "$HOME"/.config/BraveSoftware/*/NativeMessagingHosts/com.omarchy.ytdlp.json; do
    [[ -f $manifest ]] || continue
    sed -i "s|\"path\": \".*\"|\"path\": \"$ytdlp_host\"|" "$manifest"
  done
fi

# 2. Report stock scripts that changed upstream
for name in "${overrides[@]}"; do
  stock="/usr/bin/$name"
  snapshot="$stock_dir/$name"
  [[ -f $stock && -f $snapshot ]] || continue
  if ! cmp -s "$stock" "$snapshot"; then
    added=$(diff "$snapshot" "$stock" | grep -c '^>')
    removed=$(diff "$snapshot" "$stock" | grep -c '^<')
    report "Omarchy changed $name" \
      "The copy in ~/.local/bin/$name may be missing upstream fixes.
Changed upstream: +$added -$removed lines
Compare with:
  diff $snapshot $stock"
  fi
done
