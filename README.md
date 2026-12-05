# Brex UI

One UI suite addon for **World of Warcraft: Forever**: one folder, one settings page and one `/bui` command, with each feature as a module you turn on or off. Built entirely from Blizzard's own UI.

Modules: the **Seal Timer** (from My Auras), **Buff Reminder**, **Let It Roll** and **Minimap Buttons**.

## Features

- **Settings** under **Options → AddOns → Brex UI**: logging, the minimap button and a switch per module, with a page for each module beneath it. Turning a module on or off asks for a reload.
- **Log** (off by default): what the addon does and its errors, kept to the last 1000 lines, to attach to a bug report.
- **Minimap button**: left-click for module actions, right-click for settings, drag to move it around the minimap. With Minimap Buttons on, left-click opens its drawer and right-click lists the module actions and settings.
- **Edit Mode**: module frames are placed through Blizzard's Edit Mode, with a position per layout.

## Seal Timer

A cast-bar style bar for your active paladin seal: its icon, name, a bar draining in the seal's colour, and the time left (red for the last 5 seconds). It matches the player cast bar's size and scale.

- **In combat**, when the game hides your buffs, the bar keeps counting from the Cooldown Manager (if the seal is a tracked buff or bar there) or from when the seal was last seen or cast. Hover the bar to see where its timer comes from.
- **"No seal"** shows in red in combat when no seal is on. Turn it off under **Options → AddOns → Brex UI → Seal Timer**.
- **Edit Mode** places the bar, with a position per layout; the preview seals show while Edit Mode is open. `/bui seals reset` puts it back at its default spot.
- `/bui seals preview` runs each seal on the bar in turn, also from the minimap button's menu.
- With logging on, **shift-right-click** the bar to note the moment in the log, with a snapshot of the seal state.

Only paladins see the bar outside the preview and Edit Mode.

## Buff Reminder

Warns when your class buffs are missing or expire, with a row of the missing ones to click and cast.

- A raid-warning message and sound when a watched buff falls off ("Arcane Intellect expired"). Nothing warns while dead or on a flight path.
- **The row** of missing buffs: out of combat click one to cast it (highest rank). In combat the buffs set to warn in combat stay in the row, faded while they're on, still clickable.
- Groups count as one buff (any armor, aspect, blessing or aura; Arcane Brilliance counts as Arcane Intellect), and recast the one you used last.
- Shaman weapon imbues, rogue poisons, and sharpening stones, weightstones and oils while you carry one; clicking applies the one you used last. Fishing poles are left alone.
- Find Herbs / Find Minerals: warns when that tracking is off.
- **Per buff, per class**: warn out of combat, in combat, always, or never, under **Options → AddOns → Brex UI → Buff Reminder → <class>**. Your class's page comes first.
- **Party frames**: icons beside each raid-style party frame for the buffs you can give that member and it lacks; click one to cast it on them. Faded while out of range; out of combat only, since in combat the game hides other players' buffs. Paladins choose the blessing each class gets (Might for warriors, rogues and hunters, Wisdom for the rest, by default).
- **Edit Mode** places the row, with a position per layout. The row keeps the anchor nearest the screen edge: placed near the middle it stays centred as buttons come and go, near an edge it grows away from it. `/bui buffs reset` puts it back at its default spot.
- `/bui buffs preview` shows every buff of your class in the row and on the party frames (open Edit Mode to see the party frames without a party). Also in the minimap button's menu.
- With logging on, **shift-right-click** a row button to note the moment in the log, with a snapshot.

| Class | On party frames |
| --- | --- |
| Paladin | The blessing chosen for the member's class |
| Priest | Power Word: Fortitude, Divine Spirit (mana users), Shadow Protection (off by default) |
| Druid | Mark of the Wild, Thorns (off by default) |
| Mage | Arcane Intellect (mana users) |

| Class | Buffs |
| --- | --- |
| Warrior | Battle Shout (in combat) |
| Paladin | Blessing, Aura, Righteous Fury (off by default) |
| Priest | Power Word: Fortitude, Inner Fire, Divine Spirit, Shadow Protection (off), Shadowform (off) |
| Shaman | Lightning Shield, weapon imbue |
| Druid | Mark of the Wild, Thorns, Omen of Clarity |
| Rogue | Poisons (from level 20) |
| Mage | Arcane Intellect, Armor, Dampen / Amplify Magic (off) |
| Warlock | Demon Armor / Demon Skin, Soul Link |
| Hunter | Aspect, Trueshot Aura |
| Any (items) | Sharpening stone, weightstone or oil, while you carry one (out of combat) |
| Any (professions) | Find Herbs / Find Minerals, if you know either (out of combat) |

## Let It Roll

A better Need/Greed window: roll on every item in one place, see each player's pick live, and keep a history of who won.

- **Rolling:** every item up for a roll, with Need/Greed/Pass, a timer, each player's pick as it happens and who is still deciding. A finished roll stays 10 seconds, its timer turned green, to see who won.
- **History:** the winner, roll type and number for every group roll, kept for the newest 100 until you clear it.
- **Can't-use warning:** an icon when a player Needs an item their class can't use; hover it for why.
- **Preview:** `/bui rolls preview` runs sample rolls with a made-up group. Nothing is sent or saved; closing the window stops it.
- It replaces Blizzard's roll popups and opens by itself when a roll starts; both are switches under **Options → AddOns → Brex UI → Let It Roll**.
- `/bui rolls` opens or closes the window and `/bui rolls history` opens the History tab; all three are in the minimap button's menu. Drag the window to move it and the handle at its bottom to resize it: it keeps both across reloads. Escape closes it.

## Minimap Buttons

Gathers the other addons' minimap buttons into a drawer that the Brex UI minimap button opens, like HidingBar's bar on a minimap button.

- **Left-click** the Brex UI button to open or close the drawer; right-click lists the module actions and settings. `/bui buttons` opens it too. It closes a moment after the mouse leaves it, or with Escape.
- It takes LibDBIcon buttons and any other named, clickable, button-shaped frame on the minimap. Blizzard's own buttons (calendar, tracking, mail, the AddOns menu), protected frames and numbered map pins stay where they are. An addon that hides its button leaves no gap.
- **Per button**: untick one under **Options → AddOns → Brex UI → Minimap Buttons** to leave it on the minimap. Buttons are listed there once the drawer has seen them, after a reload; changes take effect on reload.
- Turn off HidingBar or other button collectors: two addons holding the same buttons fight over them.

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
| `/bui rolls` | Open or close the Let It Roll window |
| `/bui buttons` | Open or close the minimap button drawer |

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

The Seal Timer started as My Auras (`wow-addon-my-auras`); Buff Reminder (`wow-addon-buff-reminder`) and Let It Roll (`wow-addon-let-it-roll`) were their own addons.

Edit Mode support uses [LibEditMode](https://github.com/p3lim-wow/LibEditMode) by p3lim, vendored unmodified in `BrexUI/Libs/LibEditMode` (commit `adfa353`) under its own licence, `LICENSE.txt` in that folder.

The icon's letter is drawn with Noto Serif Bold (SIL Open Font License).

## License

GPL-3.0-or-later, except `BrexUI/Libs/LibEditMode` (see Credits).
