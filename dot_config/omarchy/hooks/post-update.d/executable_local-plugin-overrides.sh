#!/bin/bash
# Report stock Omarchy shell plugins that changed under my cloned plugins after `omarchy update`.
#
# Each clone in ~/.config/omarchy/plugins/ has a snapshot of the stock plugin it was rebased on in ~/.local/share/omarchy-overrides/stock-plugins/<stock-id>/, with the omarchy package version of that snapshot in <stock-id>.version.
# When the stock plugin changes, print a diagnostic (files changed, with line counts, and the diff command) in the update terminal and send it as a notification with a button that copies it, so upstream changes can be merged into the clone by hand.
#
# After merging, refresh the snapshot and bump its version:
#   rm -r <snapshot> && cp -r <stock> <snapshot>
#   pacman -Q omarchy | cut -d' ' -f2 > <snapshot>.version
# (For omarchy.workspaces, copy bar/widgets/Workspaces.qml and Workspaces.manifest.json.)

stock_root="/usr/share/omarchy/shell/plugins"
snapshot_dir="$HOME/.local/share/omarchy-overrides/stock-plugins"
current_version=$(pacman -Q omarchy 2>/dev/null | cut -d' ' -f2)

# report <title> <body>: print the diagnostic in the `omarchy update` terminal (and its log), and send it as a notification that stays until dismissed, with a button that copies the whole diagnostic.
report() {
  local title=$1 body=$2

  printf '\n%s\n%s\n' "$title" "$body"

  omarchy-notification-send -u normal --sticky "$title" "$body" \
    --action "Copy diagnostic" wl-copy --with "$title"$'\n'"$body"
}

# change_summary <snapshot dir> <stock dir> [files...]: one line per file that differs, with lines added and removed, or (new)/(removed). With no files, every file under either directory is checked.
change_summary() {
  local snapshot=$1 stock=$2
  shift 2

  local files=("$@") file added removed
  if ((${#files[@]} == 0)); then
    mapfile -t files < <({
      (cd "$snapshot" && find . -type f)
      (cd "$stock" && find . -type f)
    } | sed 's|^\./||' | sort -u)
  fi

  for file in "${files[@]}"; do
    if [[ ! -f $snapshot/$file ]]; then
      printf '  %-24s (new)\n' "$file"
    elif [[ ! -f $stock/$file ]]; then
      printf '  %-24s (removed)\n' "$file"
    elif ! cmp -s "$snapshot/$file" "$stock/$file"; then
      added=$(diff "$snapshot/$file" "$stock/$file" | grep -c '^>')
      removed=$(diff "$snapshot/$file" "$stock/$file" | grep -c '^<')

      printf '  %-24s +%s -%s\n' "$file" "$added" "$removed"
    fi
  done
}

# <stock-id> <clone> <stock path> [files...]: with no files, the whole stock directory is compared; with files, only those files in it (the bar widget lives among others).
check_plugin() {
  local id=$1 clone=$2 stock=$3
  shift 3

  local snapshot="$snapshot_dir/$id"
  local snapshot_version
  snapshot_version=$(cat "$snapshot.version" 2>/dev/null || echo unknown)

  if [[ ! -d $snapshot ]]; then
    report "No snapshot for $id" \
      "Cannot check the clone $clone against upstream: $snapshot is missing."
    return
  fi

  if [[ ! -d $stock ]]; then
    report "Omarchy moved or removed $id" \
      "Stock files not found at $stock, so the clone $clone cannot be compared."
    return
  fi

  local changed=0 diff_cmd
  if (($# == 0)); then
    diff -rq "$snapshot" "$stock" >/dev/null || changed=1
    diff_cmd="diff -ru $snapshot $stock"
  else
    local file missing=""
    diff_cmd=""
    for file in "$@"; do
      if [[ ! -f $stock/$file ]]; then
        missing+="$stock/$file"$'\n'
      elif ! cmp -s "$snapshot/$file" "$stock/$file"; then
        changed=1
        diff_cmd+="diff -u $snapshot/$file $stock/$file"$'\n'
      fi
    done

    diff_cmd=${diff_cmd%$'\n'}

    if [[ -n $missing ]]; then
      report "Omarchy moved or removed $id" \
        "Stock files not found, so your clone $clone can't be compared:
${missing%$'\n'}"
      return
    fi
  fi

  if ((changed)); then
    report "Omarchy changed $id ($snapshot_version → $current_version)" \
      "Your clone $clone may be missing upstream changes.
Changed upstream:
$(change_summary "$snapshot" "$stock" "$@")
Compare with:
$(sed 's/^/  /' <<<"$diff_cmd")"
  fi
}

check_plugin omarchy.menu francisco.menu "$stock_root/menu"
check_plugin omarchy.clipboard francisco.clipboard "$stock_root/clipboard"
check_plugin omarchy.emojis francisco.emojis "$stock_root/emojis"
check_plugin omarchy.workspaces francisco.workspaces "$stock_root/bar/widgets" \
  Workspaces.qml Workspaces.manifest.json
