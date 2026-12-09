-- dev/Perf.lua (development only): /m4-data dev perf - how much the made four addons cost, measured by the game:
-- per addon its time per frame (recent average, the worst single frame, frames over 5 ms - the game's AddOn profiler)
-- and its memory; all addons together against the game itself; frame rate and latency. Run it twice a minute apart:
-- memory that keeps climbing means an addon creates garbage all the time (periodic hitches).
local _, ns = ...

local function ours()
	local out = {}
	local n = C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or (GetNumAddOns and GetNumAddOns()) or 0
	for i = 1, n do
		local name = (C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo)(i)
		local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)(i)
		if name and loaded and (name:find("^madefour%-")) then out[#out + 1] = name end
	end
	table.sort(out)
	return out
end

ns.DevCommand("perf", "CPU per frame, memory, frame rate and latency of the made four addons", function()
	local P, M = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
	if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage() end
	for _, name in ipairs(ours()) do
		local line = { name }
		if P and M and P.GetAddOnMetric then
			line[#line + 1] = ("Ø %.3f ms"):format(P.GetAddOnMetric(name, M.RecentAverageTime) or 0)
			line[#line + 1] = ("Sitzung %.3f ms"):format(P.GetAddOnMetric(name, M.SessionAverageTime) or 0)
			line[#line + 1] = ("Spitze %.1f ms"):format(P.GetAddOnMetric(name, M.PeakTime) or 0)
			line[#line + 1] = (">5ms %d"):format(P.GetAddOnMetric(name, M.CountTimeOver5Ms) or 0)
		end
		if GetAddOnMemoryUsage then line[#line + 1] = ("%.0f KB"):format(GetAddOnMemoryUsage(name) or 0) end
		ns.Print(table.concat(line, "  ·  "))
	end
	if P and M and P.GetOverallMetric and P.GetApplicationMetric then
		ns.Print(("alle Addons Ø %.3f ms  ·  Spiel Ø %.3f ms"):format(P.GetOverallMetric(M.RecentAverageTime) or 0,
			P.GetApplicationMetric(M.RecentAverageTime) or 0))
	elseif not P then
		ns.Print("(kein AddOn-Profiler in diesem Client)")
	end
	local fps = GetFramerate and GetFramerate() or 0
	local _, _, home, world = GetNetStats()
	ns.Print(("%.0f fps  ·  Latenz Heim %d ms, Welt %d ms"):format(fps, home or 0, world or 0))
end)
