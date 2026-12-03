#!/bin/sh
# Static checks and out-of-game specs: luacheck, the Lua language server, busted.
set -eu

cd "$(dirname "$0")/.."

missing=0
need() {
	if ! command -v "$1" >/dev/null 2>&1; then
		echo "missing: $1 ($2)" >&2
		missing=1
	fi
}

if command -v luarocks >/dev/null 2>&1; then
	eval "$(luarocks --lua-version=5.1 path)"
	PATH="$HOME/.luarocks/bin:$PATH"
fi
PATH="$HOME/.local/bin:$PATH"

need luarocks "sudo dnf install luarocks compat-lua compat-lua-devel"
need luacheck "luarocks --local --lua-version=5.1 install luacheck"
need busted "luarocks --local --lua-version=5.1 install busted"
need lua-language-server "the linux-x64 release from https://github.com/LuaLS/lua-language-server/releases, in ~/.local"
[ "$missing" -eq 0 ] || exit 1

echo "== luacheck"
luacheck --quiet .

echo "== lua-language-server"
# The WoW C API (CreateFrame, C_AddOns...) is only described by the ketho.wow-api
# VS Code extension's annotations; the editor adds them itself, the CLI needs them here.
annotations="$(ls -d "$HOME"/.vscode/extensions/ketho.wow-api-*/Annotations 2>/dev/null | sort -V | tail -1)"
if [ -z "$annotations" ]; then
	echo "missing: the ketho.wow-api VS Code extension (its annotations describe the WoW API)" >&2
	exit 1
fi
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
sed "s|\"workspace.library\": \[|\"workspace.library\": [\"$annotations/Core\", \"$annotations/FrameXML\",|" .luarc.json >"$work/luarc.json"
if ! lua-language-server --check="$PWD" --configpath="$work/luarc.json" --checklevel=Warning --logpath="$work" >"$work/out.txt" 2>&1; then
	tr '\r' '\n' <"$work/out.txt" | grep -v -e '^\s*$' -e '>>>>' >&2
	exit 1
fi
echo "no problems"

echo "== busted"
busted
