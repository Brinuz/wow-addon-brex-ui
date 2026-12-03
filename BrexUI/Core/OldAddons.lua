local _, ns = ...

local L = ns.L

local OLD_ADDONS = { "LetItRoll", "BuffReminder", "MyAuras" }

function ns:WarnOldAddons()
	local player = UnitName("player")
	for _, name in ipairs(OLD_ADDONS) do
		if C_AddOns.DoesAddOnExist(name) and C_AddOns.GetAddOnEnableState(name, player) > 0 then
			self:Print(L.OLD_ADDON:format(name, name))
		end
	end
end
