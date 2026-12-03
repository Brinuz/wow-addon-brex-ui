local _, ns = ...

-- Returns a function that runs fn once, delay seconds after the last of a burst of calls.
function ns.Debounce(delay, fn)
	local timer
	return function()
		if timer then
			timer:Cancel()
		end
		timer = C_Timer.NewTimer(delay, function()
			timer = nil
			ns:Safe(fn)
		end)
	end
end
