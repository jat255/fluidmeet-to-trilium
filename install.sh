#!/bin/bash
# Link the script into ~/.local/bin and load the launchd job that runs it every 5 minutes.
set -euo pipefail

repo="$(cd "$(dirname "$0")" && pwd)"
label="local.fluidmeet-to-trilium"
plist="$HOME/Library/LaunchAgents/$label.plist"

if ! security find-generic-password -s trilium-etapi -w >/dev/null 2>&1; then
  echo "No Trilium ETAPI token in Keychain. See README.md, step 1." >&2
  exit 1
fi

mkdir -p "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
ln -sfn "$repo/fluidmeet-to-trilium" "$HOME/.local/bin/fluidmeet-to-trilium"
ln -sfn "$repo/fluidmeet-voices" "$HOME/.local/bin/fluidmeet-voices"
sed "s#__HOME__#$HOME#g" "$repo/launchd/$label.plist.in" > "$plist"

launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$plist"
echo "Installed. Log: $HOME/Library/Logs/fluidmeet-to-trilium.log"
