# AGENTS.md

Guidance for agents (and people) working on Brex UI.

## What this is

Brex UI is one addon that will hold Brex's three addons as modules:

| Phase | Module id | From |
| --- | --- | --- |
| 0 (shipped) | (none) | The shell: core, shared services, settings, `/bui`, log, Edit Mode, minimap button, tests |
| 1 (shipped) | `seals` | My Auras (`wow-addon-my-auras`): the seal bar |
| 2 (shipped) | `buffs` | Buff Reminder (`wow-addon-buff-reminder`) |
| 3 (shipped) | `rolls` | Let It Roll (`wow-addon-let-it-roll`) |
| 4 | `buttons` | New: a drawer of the other addons' minimap buttons, opened from the Brex UI button |

The old addons' saved data is not imported. While one of them is still enabled, login prints a warning.

## The game

WoW Forever: Interface `16001`, the modern retail client and API with Vanilla-era rules, Lua 5.1, and secret values. The `wow-forever-addon` skill covers the API, paths on this machine, the exported Blizzard code and the UI rules. Read it rather than guessing; it is not copied here.

## Layout

```
BrexUI/            the addon (the only folder that ships)
  BrexUI.toc       load order; every file gets (addonName, ns)
  Core/            namespace, log, events, callbacks, saved variables, module registry, /bui, boot
  Shared/          services for modules: secret guard, combat queue, debounce, preview, Edit Mode
  UI/              settings page, minimap button
  Media/Icon.tga   the addon icon, drawn by scripts/make-icon.py
  Libs/LibEditMode vendored, unmodified
  Modules/<id>/    one folder per module, listed in the .toc before Core/Boot.lua
BrexUI_Tests/      dev-only in-game tests, never shipped
spec/              busted specs and WoW stubs
scripts/           test.sh, link.sh, pre-commit, make-icon.py
```

`Core/Boot.lua` is the whole lifecycle in one place:
- `ADDON_LOADED`: load and migrate `BrexUIDB`, start the log, initialize every module, register the settings.
- `PLAYER_LOGIN`: create the minimap button, enable the modules that are on, warn about old addons.

## Module contract

```lua
local _, ns = ...
local M = ns:NewModule("seals", {
	title = "Seal Timer",                    -- settings page and help
	defaults = { missing = true },           -- filled into M.db
	default = nil,                           -- optional: the action /bui seals runs with no action
	actions = {                              -- /bui seals <action> [args]
		preview = { help = "Toggle the preview", menu = true, fn = function(M, args) ns.Preview:Toggle(M) end },
	},
})
function M:OnInitialize() end                     -- after the saved variables load, on or off
function M:RegisterSettings(category, layout) end -- fill the module's own settings page
function M:OnEnable() end                         -- at PLAYER_LOGIN, only when on
function M:Snapshot(add) add("seal %s", name) end -- lines for /bui mark and /bui debug
function M:SetPreview(shown) end                  -- optional, see Preview below
```

`BrexUI/Modules/Seals/` is the working example: events, settings, actions, preview, snapshot, and a frame placed through Edit Mode.

- `M.db` is `BrexUIDB.modules[id]`, with the defaults and `enabled` filled in.
- A module's other files get it with `ns.Modules:Get(id)`; that's for its own files only.
- Create frames in `OnEnable`, from virtual XML templates, so a module that's off costs nothing.
- `M:Log(fmt, ...)` writes a log line tagged `[id]`.
- `M:On(event, fn[, unit])` registers an event; only from `OnEnable` on.
- Every hook and action runs through `ns:Safe`, so one module's error never stops another.
- Turning a module on or off takes effect on reload (a popup offers it): hooks can't be undone.
- `OnEnable` can run in combat after a `/reload` mid-fight: check `InCombatLockdown()` or use `ns:RunOutOfCombat(fn)` for protected work.
- Actions flagged `menu = true` also appear in the minimap button's menu.

**Modules never touch each other.** No reading another module's `db`, no calling its functions. Cross-module needs go through the bus: `ns.Callbacks:TriggerEvent(name, ...)` and `ns.Callbacks:RegisterCallback(name, fn, owner)` (Blizzard's `CallbackRegistryMixin`).

### Shared services

| Need | Use |
| --- | --- |
| Data from events, auras or chat that may be secret | `ns.Plain(v)` (nil when secret), `ns.IsSecret(v)` |
| Whether an aura seen before is still on, while the game hides auras | `ns.Auras.StillOn(unit, instanceID)`: true, false, or nil when the game won't say |
| Protected work | `ns:RunOutOfCombat(fn)`: runs now, or after `PLAYER_REGEN_ENABLED`. `Modules/Buffs/` is the example with secure buttons: laid out out of combat, or synchronously in the `PLAYER_REGEN_DISABLED` handler, faded in combat |
| Bursts of events | `local update = ns.Debounce(0.1, fn)`, then call `update()` |
| Sample data to place or try a frame | `M:SetPreview(shown)`, called on `ns.Preview:Toggle(M)` and while Edit Mode is open. It's for frames placed in Edit Mode: a window with its own preview (Let It Roll's) keeps it inside the module |
| A movable frame | `ns.EditMode:Register(frame, frameKey, { point = "CENTER", x = 0, y = 0 }, name, settings?)`: positions per Edit Mode layout in `BrexUIDB.layouts` (Character layouts keyed `name@character-realm`); `ns.EditMode:Reset(frameKey)` puts it back at its default. Register a frame that spans everything the player sees, kept at scale 1. |
| Left-click on the Brex UI minimap button | `ns.Minimap:SetLeftClick(fn, tooltipLine)`: the actions menu moves to right-click. One module takes it (`Modules/Buttons/`) |
| Chat output | `ns:Print(msg)` |

Modules use `ns.EditMode`, never `ns.LibEditMode`, so the library can be replaced in one file.

## UI: Blizzard only, always

Blizzard templates, atlases, fonts, sounds and the native Settings panel; no custom textures, no Ace, no LibDBIcon.

The addon's own icon, `BrexUI/Media/Icon.tga` (AddOns list, compartment, minimap button), is the one custom texture. `scripts/make-icon.py` draws it; edit the script and rerun it rather than the image.

The one exception in code is **LibEditMode** (p3lim): Blizzard offers no public way to register an addon frame with Edit Mode, and the library draws with Blizzard's own `EditModeSystemSelectionTemplate`. It is vendored unmodified with its `LICENSE.txt`, loaded namespaced (`namespaced.lua` then `embed.xml`, so no LibStub), and never renamed.

## Rules from better-addons.com

From https://www.better-addons.com/better-patterns/ and its security page:

- **Hook, never replace** (Pattern 1): `hooksecurefunc` and `HookScript`; replacing a secure function taints the call chain. Hooks last until reload. Check `IsForbidden()` before touching a Blizzard frame.
- **Combat** (Pattern 4, security): no protected calls, secure frame changes or attributes in combat. Queue them for `PLAYER_REGEN_ENABLED`, and re-check `InCombatLockdown()` inside deferred callbacks. Cancel with `C_Timer.NewTimer` + `:Cancel()`, not `C_Timer.After`.
- **Saved variables** (Pattern 8): fill only missing keys, never overwrite the user's values; change the shape only through a `_version` migration (`DB.MIGRATIONS[v]`). Settings are account-wide.
- **Lifecycle** (Pattern 9): file load builds tables only; `ADDON_LOADED` sets up data and modules; `PLAYER_LOGIN` creates frames and enables modules; modules enable selectively.
- **Edit Mode** (Pattern 10): clamp movable frames to the screen; save positions per layout and on drag stop only.
- **Taint**: never `loadstring` or `setfenv`.
- **Organization and performance**: one event dispatch (`ns:On`), everything on `ns`, locals for hot globals, no tables created in `OnUpdate`, unregister one-shot events (`ns:Off`).

Globals are limited to: `BrexUIDB`, `BrexUILog`, `SLASH_BRUI1`, `SlashCmdList.BRUI`, `BrexUI_OnAddonCompartmentClick`, `BrexUIMinimapButton`, `BrexUI_RunTests` (defined by the tests addon), and XML-named frames and mixins. Each one is listed in `.luarc.json` and `.luacheckrc`.

## Logging

- Off by default: "Enable logging" on the General page. While off, `ns:Log` returns at once and formats nothing.
- Lines look like `HH:MM:SS <GetTime> [tag] message`; the tag is the module id, or `core`, `error`, `test`. Secret values are written as `<secret>`.
- Turning logging on writes a session header (version, client build, class, level).
- Errors caught by `ns:Safe` are logged once each, with a stack, and still shown by the game.
- `/bui mark [note]` writes `MARK` and every enabled module's `Snapshot`; `/bui debug` prints the snapshots to chat.
- The ring holds 1000 lines in `BrexUILog`, written on `/reload` or logout to `WTF/Account/<account>/SavedVariables/BrexUI.lua`.

## Tests

| Layer | What it covers | How |
| --- | --- | --- |
| luacheck | Globals set, unused code, shadowing | `scripts/test.sh` |
| Lua language server | WoW API use and undefined globals, against the `ketho.wow-api` annotations and Blizzard's exported code | `scripts/test.sh` |
| busted (`spec/`) | Pure logic: events, saved variables, log, registry, `/bui`, shared services | `scripts/test.sh` |
| `BrexUI_Tests` | The real client: registry, `/bui`, log, settings, Edit Mode, minimap | `scripts/link.sh --dev`, enable it, `/bui test` |

- `scripts/test.sh` must pass before every commit. The `spec/stubs/wow.lua` stubs stay thin: only the boundary (`CreateFrame`, `C_Timer`, `GetTime`, `date`, `C_AddOns`...).
- In-game results go to chat as a summary and to the log as `[test] PASS name` / `FAIL name: why` / `SKIP`. Read them in `BrexUILog` after `/reload`.
- A new in-game test: `T:Add(name, function(t, core) ... end)` with `t.eq`, `t.ok`, `t.shown`, `t.anchored`; async ones use `T:AddAsync`, wrap callbacks in `t.check(fn)` and call `t.done()` (5 s timeout). Tests never touch combat or protected functions; they're skipped in combat.
- Blizzard global strings (`RELOADUI`, `SETTINGS`...) that the language server doesn't know go in `.luarc.json` `diagnostics.globals`, the same way the VS Code extension adds them.

## Workflow

- Commit per commit straight on `main`; no PRs, no CI, no mise.
- Develop with the addon symlinked (`scripts/link.sh`), `/console scriptErrors 1`, and `/reload` after each change.
- The game loads one `BrexUI` link. Working in a worktree, run that worktree's `scripts/link.sh --dev` before handing work over for in-game testing, and say where the links point; `scripts/link.sh --dev` from the main checkout switches back.

## Don't add

- Ace or any LibStub-dependent library.
- Slash commands other than `/bui`.
- Custom art or colours for chrome (the addon icon is the only custom texture).
- Our own Edit Mode (later, maybe; not now).
- Imports of the old addons' settings.
