local _, ns = ...

ns.Auras = {}

-- Whether the aura with this instance ID is still on the unit; nil when the
-- game won't say. In boss fights asking can be an error, not a nil.
function ns.Auras.StillOn(unit, instanceID)
	if C_Secrets and C_Secrets.ShouldUnitAuraInstanceBeSecret then
		local ok, secret = pcall(C_Secrets.ShouldUnitAuraInstanceBeSecret, unit, instanceID)
		if not ok or secret then
			return nil
		end
	end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, instanceID)
	if not ok or ns.IsSecret(aura) then
		return nil
	end
	return aura ~= nil
end
