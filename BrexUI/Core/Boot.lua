local addonName, ns = ...

local function OnAddonLoaded(name)
	if name ~= addonName then
		return
	end
	ns:Off("ADDON_LOADED", OnAddonLoaded)
	ns.DB:Load()
	ns:StartLog(ns.db.general.log)
	ns.Modules:Initialize(ns.db)
	ns.Settings:Register()
end

local function OnPlayerLogin()
	ns:Off("PLAYER_LOGIN", OnPlayerLogin)
	ns.Minimap:Create()
	ns.Modules:Enable()
	ns:WarnOldAddons()
end

ns:On("ADDON_LOADED", OnAddonLoaded)
ns:On("PLAYER_LOGIN", OnPlayerLogin)
