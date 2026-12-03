local _, ns = ...

local queue = {}

function ns:RunOutOfCombat(fn)
	if InCombatLockdown() then
		table.insert(queue, fn)
	else
		fn()
	end
end

ns:On("PLAYER_REGEN_ENABLED", function()
	local pending = queue
	queue = {}
	for i, fn in ipairs(pending) do
		if InCombatLockdown() then
			for j = i, #pending do
				table.insert(queue, pending[j])
			end
			return
		end
		ns:Safe(fn)
	end
end)
