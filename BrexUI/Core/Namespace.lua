local addonName, ns = ...

ns.TITLE = "Brex UI"
ns.SLASH = "/bui"
ns.VERSION = C_AddOns.GetAddOnMetadata(addonName, "Version") or "?"

ns.L = {
	LOG = "Enable logging",
	LOG_TOOLTIP = "Keep a log of what the addon does and of its errors, to attach to a bug report. Saved on /reload or logout in WTF/Account/<account>/SavedVariables/BrexUI.lua.",
	MINIMAP = "Show minimap button",
	MINIMAP_TOOLTIP = "A button on the minimap's rim, for module actions and these settings.",
	MODULES = "Modules",
	MODULE_TOOLTIP = "Turning a module on or off takes effect after a reload.",
	RELOAD_TO_APPLY = "Reload the interface to turn the module on or off?",
	MODULE_DISABLED = "%s is turned off. Turn it on in the settings first.",

	HELP_TITLE = "commands:",
	HELP_LINE = "%s %s - %s",
	HELP_SETTINGS = "Open the settings",
	HELP_HELP = "List these commands",
	HELP_MARK = "Note this moment in the log, with a snapshot of each module",
	HELP_DEBUG = "Print each module's snapshot to chat",
	HELP_TEST = "Run the in-game tests (dev only)",
	TESTS_MISSING = "The tests are a dev-only addon, BrexUI_Tests: link it with scripts/link.sh --dev and enable it.",

	MARKED = "Noted in the log, with a snapshot. It's saved on /reload or logout.",
	MARK_LOG_OFF = "Logging is off: turn on \"Enable logging\" in the settings first.",
	DEBUG_HEADER = "logging %s, %d of %d modules on.",
	DEBUG_EMPTY = "No module is on.",
	ON = "on",
	OFF = "off",

	OLD_ADDON = "%s is enabled. A Brex UI module will replace it: disable %s once that module ships.",

	MINIMAP_LEFT_CLICK_MENU = "Left-click: module actions",
	MINIMAP_LEFT_CLICK_SETTINGS = "Left-click: settings",
	MINIMAP_RIGHT_CLICK = "Right-click: settings",
	MINIMAP_RIGHT_CLICK_MENU = "Right-click: module actions and settings",
	MINIMAP_DRAG = "Drag: move around the minimap",
}

function ns:Print(msg)
	print(NORMAL_FONT_COLOR:WrapTextInColorCode(self.TITLE .. ":") .. " " .. msg)
end
