#!/bin/bash
set -eu
cd "$(dirname "$0")"
s="$HOME/.agents/skills/collaboration-mode"
dst="$HOME/Applications/Studio PrismAura.app"
if [[ -e "$s" || -e "$dst" ]]; then echo '已安装，请先备份已有版本后再安装。';exit 1;fi
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export TMPDIR="$temp/"
ditto Prism "$temp/Prism"
bash "$temp/Prism/build.sh"
mkdir -p "$s/scripts" "$s/engine" "$HOME/Applications"
cp collaboration-mode/SKILL.md "$s/"
cp -R collaboration-mode/agents "$s/"
cp collaboration-mode/scripts/*.py "$s/scripts/"
cp studio.py meter.py dispatch.py cherry_api.py media_filter.py "$s/engine/"
ditto "$temp/Prism/Studio PrismAura.app" "$dst"
python3 -I "$s/scripts/work.py" roster
