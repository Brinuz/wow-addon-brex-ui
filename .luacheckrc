std = "lua51"
max_line_length = false
exclude_files = { "BrexUI/Libs/**" }

-- Reading WoW's globals is checked by lua-language-server against Blizzard's exported code.
ignore = { "113", "212/self" }

globals = {
	"BrexUIDB",
	"BrexUILog",
	"BrexUI_OnAddonCompartmentClick",
	"BrexUI_RunTests",
	"BrexUIBuffButtonMixin",
	"BrexUIButtonDrawer",
	"BrexUIButtonDrawerMixin",
	"BrexUIBuffPartyButtonMixin",
	"BrexUIBuffRow",
	"BrexUIBuffRowMixin",
	"BrexUIMinimapButton",
	"BrexUIRollsActiveRowMixin",
	"BrexUIRollsFrame",
	"BrexUIRollsFrameMixin",
	"BrexUIRollsHistoryRowMixin",
	"BrexUISealBar",
	"BrexUISealBarMixin",
	"SLASH_BRUI1",
	"SlashCmdList",
	"StaticPopupDialogs",
}

files["spec/**"] = { std = "+busted", ignore = { "11" } }
