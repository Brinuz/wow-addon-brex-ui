#!/bin/sh
# Symlinks BrexUI into the game's AddOns folder. --dev also links BrexUI_Tests.
set -eu

ADDONS="${WOW_ADDONS:-$HOME/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"

link() {
	target="$ADDONS/$1"
	if [ -e "$target" ] && [ ! -L "$target" ]; then
		echo "$target exists and is not a symlink; leaving it alone." >&2
		exit 1
	fi
	ln -sfn "$REPO/$1" "$target"
	echo "Linked $1"
}

[ -d "$ADDONS" ] || { echo "AddOns folder not found: $ADDONS (set WOW_ADDONS)" >&2; exit 1; }

link BrexUI
if [ "${1:-}" = "--dev" ]; then
	link BrexUI_Tests
fi
