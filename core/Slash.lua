-- core/Slash.lua: /m4-data (the options page) [export | import | consent], and /m4-data dev <command> for development (the commands
-- live in dev/, which the release leaves out: there "dev" only says it is not available; none at the moment).
local _, ns = ...
local L = ns.L

local dev = {}   -- [name] = { help, fn }
function ns.DevCommand(name, help, fn) dev[name] = { help = help, fn = fn } end

SLASH_MADEFOURDATA1 = "/m4-data"
SlashCmdList.MADEFOURDATA = function(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "export" then ns.ShowExport()
	elseif cmd == "import" then ns.ShowText("import")
	elseif cmd == "consent" or cmd == "zustimmung" then ns.AskConsent(true)
	elseif cmd == "dev" then
		local name, args = (rest or ""):match("^(%S*)%s*(.-)$")
		local c = dev[(name or ""):lower()]
		if c then c.fn(args) return end
		if next(dev) == nil then ns.Print(L["Development commands are not part of this version."]) return end
		local names = {}
		for n, d in pairs(dev) do names[#names + 1] = "  /m4-data dev " .. n .. " – " .. d.help end
		table.sort(names)
		ns.Print(L["Development commands:"] .. "\n" .. table.concat(names, "\n"))
	else ns.OpenSettings() end
end
