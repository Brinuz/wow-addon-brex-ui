local _, ns = ...

local L = ns.L

ns.Settings = {}

local category

local function Checkbox(parent, variable, key, tbl, label, default, tooltip, onChange)
	local setting = Settings.RegisterAddOnSetting(parent, variable, key, tbl, Settings.VarType.Boolean, label, default)
	setting:SetValueChangedCallback(onChange)
	Settings.CreateCheckbox(parent, setting, tooltip)
end

function ns.Settings:Register()
	local general = ns.db.general
	local layout
	category, layout = Settings.RegisterVerticalLayoutCategory(ns.TITLE)

	Checkbox(category, "BREXUI_LOG", "log", general, L.LOG, false, L.LOG_TOOLTIP, function(_, value)
		ns:SetLogging(value)
	end)
	Checkbox(category, "BREXUI_MINIMAP", "show", general.minimap, L.MINIMAP, true, L.MINIMAP_TOOLTIP, function()
		ns.Minimap:Apply()
	end)

	local modules = ns.Modules:List()
	if #modules > 0 then
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L.MODULES))
	end
	for _, M in ipairs(modules) do
		Checkbox(category, "BREXUI_MODULE_" .. M.id:upper(), "enabled", M.db, M.title, true, L.MODULE_TOOLTIP, function()
			ns.Modules:AskReload()
		end)
	end
	for _, M in ipairs(modules) do
		local subcategory, subLayout = Settings.RegisterVerticalLayoutSubcategory(category, M.title)
		if M.RegisterSettings then
			ns:Safe(M.RegisterSettings, M, subcategory, subLayout)
		end
	end

	Settings.RegisterAddOnCategory(category)
end

function ns.Settings:Category()
	return category
end

function ns:OpenSettings()
	Settings.OpenToCategory(category:GetID())
end

function BrexUI_OnAddonCompartmentClick()
	ns:OpenSettings()
end
