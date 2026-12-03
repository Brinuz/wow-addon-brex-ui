# Brex UI

One UI suite addon for **World of Warcraft: Forever**: one folder, one settings page and one `/bui` command, with each feature as a module you turn on or off. Built entirely from Blizzard's own UI.

Modules: the **Seal Timer** (from My Auras). Buff Reminder and Let It Roll are on their way.

## Features

- **Settings** under **Options → AddOns → Brex UI**: logging, the minimap button and a switch per module, with a page for each module beneath it. Turning a module on or off asks for a reload.
- **Log** (off by default): what the addon does and its errors, kept to the last 1000 lines, to attach to a bug report.
- **Minimap button**: left-click for module actions, right-click for settings, drag to move it around the minimap.
- **Edit Mode**: module frames are placed through Blizzard's Edit Mode, with a position per layout.

## Seal Timer

A cast-bar style bar for your active paladin seal: its icon, name, a bar draining in the seal's colour, and the time left (red for the last 5 seconds). It matches the player cast bar's size and scale.

- **In combat**, when the game hides your buffs, the bar keeps counting from the Cooldown Manager (if the seal is a tracked buff or bar there) or from when the seal was last seen or cast. Hover the bar to see where its timer comes from.
- **"No seal"** shows in red in combat when no seal is on. Turn it off under **Options → AddOns → Brex UI → Seal Timer**.
- **Edit Mode** places the bar, with a position per layout; the preview seals show while Edit Mode is open. `/bui seals reset` puts it back at its default spot.
- `/bui seals preview` runs each seal on the bar in turn, also from the minimap button's menu.
- With logging on, **shift-right-click** the bar to note the moment in the log, with a snapshot of the seal state.

Only paladins see the bar outside the preview and Edit Mode.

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

The Seal Timer started as My Auras (`wow-addon-my-auras`).

Edit Mode support uses [LibEditMode](https://github.com/p3lim-wow/LibEditMode) by p3lim, vendored unmodified in `BrexUI/Libs/LibEditMode` (commit `adfa353`) under its own licence, `LICENSE.txt` in that folder.

The icon's letter is drawn with Noto Serif Bold (SIL Open Font License).

## License

GPL-3.0-or-later, except `BrexUI/Libs/LibEditMode` (see Credits).
