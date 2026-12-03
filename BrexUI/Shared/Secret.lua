local _, ns = ...

function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

-- Secret values can't be compared, concatenated or used as keys: they read as unknown (nil).
function ns.Plain(v)
	if ns.IsSecret(v) then
		return nil
	end
	return v
end
