-- Runs the tests one per frame and writes each result to Brex UI's log, which
-- is forced on for the run. Read them in BrexUILog after /reload.
local _, T = ...

local TIMEOUT = 5

local tests = {}
local running = false

-- fn(t): t has the checks below and t.skip(reason); an async test calls t.done() when finished,
-- and wraps its callbacks in t.check(fn) so a failing check ends the test.
function T:Add(name, fn)
	table.insert(tests, { name = name, fn = fn })
end

function T:AddAsync(name, fn)
	table.insert(tests, { name = name, fn = fn, async = true })
end

local function Fail(fmt, ...)
	error(fmt:format(...), 3)
end

local function Checks(finish)
	local t = {}
	function t.eq(expected, actual, what)
		if expected ~= actual then
			Fail("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual))
		end
	end
	function t.ok(value, what)
		if not value then
			Fail("%s", what or "expected a true value")
		end
	end
	function t.shown(frame, what)
		if not (frame and frame:IsShown()) then
			Fail("%s is not shown", what or "frame")
		end
	end
	function t.anchored(frame, point, x, y)
		local actualPoint, _, _, actualX, actualY = frame:GetPoint(1)
		if actualPoint ~= point or math.abs(actualX - x) > 0.5 or math.abs(actualY - y) > 0.5 then
			Fail("anchored at %s %.1f %.1f, expected %s %.1f %.1f",
				tostring(actualPoint), actualX or 0, actualY or 0, point, x, y)
		end
	end
	function t.skip(reason)
		error({ skip = reason }, 0)
	end
	function t.done()
		finish(true)
	end
	function t.check(fn)
		return function(...)
			local ok, err = pcall(fn, ...)
			if not ok then
				finish(false, err)
			end
		end
	end
	return t
end

local function Run(core)
	local counts = { PASS = 0, FAIL = 0, SKIP = 0 }
	local wasLogging = core:IsLogging()
	core:SetLogging(true)

	local function Record(result, name, detail)
		counts[result] = counts[result] + 1
		core:Log("test", detail and "%s %s: %s" or "%s %s", result, name, detail)
		if result == "FAIL" then
			print(("FAIL %s: %s"):format(name, tostring(detail)))
		end
	end

	local function Finish()
		local summary = ("%d passed, %d failed, %d skipped"):format(counts.PASS, counts.FAIL, counts.SKIP)
		core:Log("test", "done: %s", summary)
		core:Print("tests: " .. summary)
		core:SetLogging(wasLogging)
		running = false
	end

	local function RunTest(i)
		local test = tests[i]
		if not test then
			Finish()
			return
		end
		local function Next()
			C_Timer.After(0, function()
				RunTest(i + 1)
			end)
		end
		if InCombatLockdown() then
			Record("SKIP", test.name, "in combat")
			Next()
			return
		end
		local finished = false
		local function finish(ok, err)
			if not finished then
				finished = true
				if ok then
					Record("PASS", test.name)
				elseif type(err) == "table" and err.skip then
					Record("SKIP", test.name, err.skip)
				else
					Record("FAIL", test.name, err)
				end
				Next()
			end
		end
		local ok, err = pcall(test.fn, Checks(finish), core)
		if not ok then
			finish(false, err)
		elseif not test.async then
			finish(true)
		else
			C_Timer.After(TIMEOUT, function()
				finish(false, ("timed out after %d s"):format(TIMEOUT))
			end)
		end
	end

	C_Timer.After(0, function()
		RunTest(1)
	end)
end

function BrexUI_RunTests(core)
	if running then
		core:Print("tests are already running.")
		return
	end
	running = true
	Run(core)
end
