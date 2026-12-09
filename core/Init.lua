-- core/Init.lua: made four Data - the one door between the game and the outside. Addons of made four hand over
-- what goes out (madefour_data.Send / Put) and read what came in (madefour_data.Get); Data alone keeps it, shows it
-- (/m4-data) and moves it: as a file through the made four app, or as text (export / import). It does not know what
-- the data means.
local ADDON, ns = ...

local D = {}            -- the public API: the global madefour_data
ns.D = D
madefour_data = D

local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
D.VERSION = meta and meta(ADDON, "Version") or "?"
D.API = 1               -- goes up when something is added; nothing is changed or taken away without a new major

-- internal bus (ns.On / ns.Fire) and the public one (madefour_data.On): "inbox" (addon, keys), "outbox" (addon),
-- "consent" (choice)
local listeners = {}
function ns.On(name, fn)
	listeners[name] = listeners[name] or {}
	table.insert(listeners[name], fn)
end
function ns.Fire(name, ...)
	for _, fn in ipairs(listeners[name] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end
function D.On(name, fn)
	if type(name) == "string" and type(fn) == "function" then ns.On(name, fn) end
end

-- one frame for the game's events, every file registers through it
local frame = CreateFrame("Frame")
local handlers = {}
function ns.Event(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		frame:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event] or {}) do
		local ok, err = pcall(fn, event, ...)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end)

-- the character: "Realm-Name" (the realm from UnitFullName; Forever's GetRealmName can be empty)
function ns.CharKey()
	local name, realm = UnitFullName("player")
	if not realm or realm == "" then realm = GetRealmName() end
	if not realm or realm == "" or not name then return nil end
	return realm .. "-" .. name
end
D.CharKey = ns.CharKey

function ns.Now() return GetServerTime and GetServerTime() or time() end

-- where an export is uploaded by hand (sign-in required)
ns.UPLOAD_URL = "data.made-four.com"
D.UPLOAD_URL = ns.UPLOAD_URL

function ns.Print(msg) print("|cff7ab8ffmade four Data|r: " .. tostring(msg)) end
