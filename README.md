# Brex UI

One UI suite addon for **World of Warcraft: Forever**: one folder, one settings page and one `/bui` command, with each feature as a module you turn on or off. Built entirely from Blizzard's own UI.

The modules are on their way: the seal bar (from My Auras), Buff Reminder and Let It Roll. This version is the shell they plug into.

## Features

- **Settings** under **Options → AddOns → Brex UI**: logging, the minimap button and a switch per module, with a page for each module beneath it. Turning a module on or off asks for a reload.
- **Log** (off by default): what the addon does and its errors, kept to the last 1000 lines, to attach to a bug report.
- **Minimap button**: left-click for module actions, right-click for settings, drag to move it around the minimap.
- **Edit Mode**: module frames are placed through Blizzard's Edit Mode, with a position per layout.

## Install

Copy the `BrexUI` folder to `World of Warcraft/_forever_/Interface/AddOns/`. If Let It Roll, Buff Reminder or My Auras are still enabled, Brex UI says so at login: each will be replaced by a module.

## Usage

| Command | |
| --- | --- |
| `/bui` | Open the settings |
| `/bui help` | List every command, with each module's actions |
| `/bui mark [note]` | Note this moment in the log, with a snapshot of each module |
| `/bui debug` | Print each module's snapshot to chat |
| `/bui test` | Run the in-game tests (dev only, needs `BrexUI_Tests`) |
| `/bui <module> <action>` | Run a module's action, e.g. `/bui seals preview` |

The AddOns menu by the minimap also opens the settings.

## Reporting a bug

1. Turn on **Enable logging** in the settings.
2. Play until the problem happens, then `/bui mark what went wrong`.
3. `/reload` or log out: the log is written to `WTF/Account/<account>/SavedVariables/BrexUI.lua`, in the `BrexUILog` table.

## Development

- `scripts/link.sh` symlinks `BrexUI` into the game's AddOns folder; `--dev` also links `BrexUI_Tests`.
- `scripts/test.sh` runs luacheck, the Lua language server and the busted specs. It lists any missing tool with how to install it.
- `scripts/make-icon.py` redraws `BrexUI/Media/Icon.tga` (needs Python with Pillow).
- `scripts/pre-commit` runs them before each commit: `ln -s ../../scripts/pre-commit .git/hooks/pre-commit`.
- See [AGENTS.md](AGENTS.md) for how the addon is put together.

## Credits

Edit Mode support uses [LibEditMode](https://github.com/p3lim-wow/LibEditMode) by p3lim, vendored unmodified in `BrexUI/Libs/LibEditMode` (commit `adfa353`) under its own licence, `LICENSE.txt` in that folder.

The icon's letter is drawn with Noto Serif Bold (SIL Open Font License).

## License

GPL-3.0-or-later, except `BrexUI/Libs/LibEditMode` (see Credits).
