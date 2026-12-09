-- luajit tests/ui_smoke_test.lua: loads every file of the toc against a stubbed game and opens each window once,
-- to catch errors that only show when a frame is built (nil methods, wrong names)
local function stub(name)
	local o = { _name = name, scripts = {} }
	return setmetatable(o, { __index = function(t, k)
		if k == "GetStringWidth" or k == "GetStringHeight" or k == "GetWidth" or k == "GetHeight" then return function() return 100 end end
		if k == "IsShown" then return function(self) return self._shown end end
		if k == "Show" then return function(self) self._shown = true end end
		if k == "Hide" then return function(self) self._shown = false end end
		if k == "GetChecked" then return function() return false end end
		if k == "GetText" then return function(self) return self._text or "" end end
		if k == "SetText" then return function(self, v) self._text = v end end
		if k == "SetScript" then return function(self, s, fn) self.scripts[s] = fn end end
		if k == "GetFontString" then return function() return stub("fs") end end
		if type(k) == "string" and k:match("^[a-z_]") then return nil end   -- (fields like f.portrait: not there)
		return function() return stub(k) end
	end })
end
CreateFrame = function(_, name) local f = stub("frame"); f._shown = true; if name then _G[name] = f end; return f end   -- (as in the game: new frames are shown)
UIParent = stub("UIParent"); UISpecialFrames = {}; tinsert = table.insert
UnitFullName = function() return "Tyra", "Forever" end
GetRealmName = function() return "Forever" end
GetServerTime = function() return 1796800000 end
GetLocale = function() return "deDE" end
date = os.date
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
C_Timer = { After = function(_, fn) fn() end }
geterrorhandler = function() return function(e) error(e, 0) end end
GameFontHighlightHuge, GameFontNormal, GameFontHighlight, GameFontDisableSmall = {}, {}, {}, {}
SlashCmdList = {}
local ns = {}
frames = nil
for line in io.lines("madefour-data.toc") do
	if not line:match("^#") and line:match("%S") then
		local f = line:gsub("\\", "/"):gsub("%s+$", "")
		assert(loadfile(f), "cannot load " .. f)("madefour-data", ns)
	end
end
local slash = SlashCmdList.MADEFOURDATA
-- the options page: once without the Settings API (canvas fallback) is covered by loading; with a stubbed API
local opened
Settings = { VarType = { Boolean = "boolean" }, RegisterVerticalLayoutCategory = function(name) return { GetID = function() return 7 end, name = name }, { AddInitializer = function() end } end,
	RegisterProxySetting = function(cat, var, vt, name, def, get, set) assert(type(get) == "function" and type(set) == "function"); return { get = get, set = set } end,
	CreateCheckbox = function() end, RegisterAddOnCategory = function() end, OpenToCategory = function(id) opened = id end }
CreateSettingsButtonInitializer = function() return {} end
for _, f in ipairs(frames or {}) do end
slash("")                 -- the options page
assert(opened == 7, "options page not opened")
slash("consent")          -- the consent dialog
assert(madefour_data_consent and madefour_data_consent._shown, "consent not shown")
slash("export"); slash("import"); slash("dev")
madefour_data.ShowExport("saga"); madefour_data.ShowImport()
print("ui smoke ok")
