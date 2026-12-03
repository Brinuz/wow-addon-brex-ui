local _, ns = ...

-- One frame for plain events, plus one per unit: RegisterUnitEvent replaces the units an event listens to.
local dispatchers = {}

local function Dispatcher(unit)
	local key = unit or ""
	local dispatcher = dispatchers[key]
	if not dispatcher then
		dispatcher = { frame = CreateFrame("Frame"), handlers = {} }
		dispatcher.frame:SetScript("OnEvent", function(_, event, ...)
			for _, fn in ipairs(dispatcher.handlers[event]) do
				ns:Safe(fn, ...)
			end
		end)
		dispatchers[key] = dispatcher
	end
	return dispatcher
end

function ns:On(event, fn, unit)
	local dispatcher = Dispatcher(unit)
	if not dispatcher.handlers[event] then
		dispatcher.handlers[event] = {}
		if unit then
			dispatcher.frame:RegisterUnitEvent(event, unit)
		else
			dispatcher.frame:RegisterEvent(event)
		end
	end
	table.insert(dispatcher.handlers[event], fn)
end

-- Builds a new list rather than editing the one being dispatched, so a handler can remove itself.
function ns:Off(event, fn, unit)
	local dispatcher = dispatchers[unit or ""]
	local handlers = dispatcher and dispatcher.handlers[event]
	if not handlers then
		return
	end
	local kept = {}
	for _, handler in ipairs(handlers) do
		if handler ~= fn then
			table.insert(kept, handler)
		end
	end
	if #kept == 0 then
		dispatcher.frame:UnregisterEvent(event)
		dispatcher.handlers[event] = nil
	else
		dispatcher.handlers[event] = kept
	end
end
