-- luajit tests/store_test.lua (from the addon folder): Data's store and text transport against a stubbed game
local frames = {}
local function stubFrame()
	local f = { scripts = {}, events = {} }
	setmetatable(f, { __index = function() return function() end end })
	f.RegisterEvent = function(self, e) self.events[e] = true end
	f.SetScript = function(self, k, fn) self.scripts[k] = fn end
	frames[#frames + 1] = f
	return f
end
CreateFrame = function() return stubFrame() end
UnitFullName = function() return "Tyra", "Forever" end
GetRealmName = function() return "Forever" end
local clock = 1796800000
GetServerTime = function() return clock end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
C_Timer = { After = function() end }
geterrorhandler = function() return function(e) error(e) end end
print = print
GetLocale = function() return "deDE" end
local ns = {}
for _, f in ipairs({ "core/Init.lua", "core/Locale.lua", "locale/deDE.lua", "core/Codec.lua", "core/Store.lua", "transport/App.lua", "transport/Text.lua" }) do
	assert(loadfile(f))("madefour-data", ns)
end
local D = madefour_data
local function fire(event) for _, f in ipairs(frames) do if f.scripts.OnEvent and f.events[event] then f.scripts.OnEvent(f, event) end end end

D.Register("saga", { name = "made four Saga" })
-- recording locally is always allowed; the transfer is not, until the player says so
assert(D.Send("saga", "bug", { q = 1153, txt = "NPC weg" }) == 1)
assert(D.Put("saga", "session", { lvl = 30 }))
assert(D.Send("nobody", "x", {}) == nil, "an addon that did not register is refused")
assert(D.Send("saga", "Bad Kind", {}) == nil and not D.Put("saga", "x y", {}), "kinds and keys are lower-case names")
assert(not D.Allowed("saga", "bug"), "not asked yet: no transfer")
ns.SetConsent(true)
assert(D.Allowed("saga", "bug") and D.Allowed("saga", "rating"))
assert(D.Send("saga", "rating", { q = 2, v = 1 }) == 2)
-- export: the package the website reads
local text = assert(ns.Export())
local pkg = assert(ns.Codec.Unpack(text))
assert(pkg.dir == "out" and pkg.char == "Forever-Tyra" and pkg.addons.saga.state.session.lvl == 30)
assert(#pkg.addons.saga.events == 2 and pkg.addons.saga.seq == 2, "every declared kind is in the export")
-- import: wrong direction, wrong character, then the right one with ack and a plan
assert(not ns.Import(text))
assert(not ns.Import(ns.Codec.Pack({ v = 1, dir = "in", char = "Forever-Other", addons = {} })))
clock = clock + 60
local got = assert(ns.Import(ns.Codec.Pack({ v = 1, dir = "in", char = "Forever-Tyra", at = clock,
	addons = { saga = { ack = 1, data = { plan = { id = "p1", steps = { 1, 2, 3 } } } } } })))
assert(#got == 1 and got[1].id == "saga")
assert(#ns.Box("saga").events == 1 and ns.Box("saga").events[1].s == 2, "ack 1 takes event 1 out")
local plan, m = D.Get("saga", "plan")
assert(plan.id == "p1" and m.src == "import")
-- the app delivers a newer plan: it wins; an older one does not
madefour_data_inbox = { saga = { v = 1, at = clock + 10, ack = { ["Forever-Tyra"] = 1 }, chars = { ["Forever-Tyra"] = { plan = { id = "p2" } } }, all = { latest = "0.40.0" } } }
plan, m = D.Get("saga", "plan")
assert(plan.id == "p2" and m.src == "app")
assert(D.Get("saga", "latest") == "0.40.0")
madefour_data_inbox.saga.at = clock - 100
assert(D.Get("saga", "plan").id == "p1", "older app delivery loses against the newer import")
-- app acks at login
assert(D.Send("saga", "bug", { q = 7 }) == 3)
madefour_data_inbox.saga.ack["Forever-Tyra"] = 3
fire("PLAYER_LOGIN")
assert(#ns.Box("saga").events == 0 and ns.Box("saga").ack == 3)
-- no transfer: still recorded locally, Allowed says no
ns.SetConsent(false)
assert(D.Send("saga", "bug", {}) and D.Put("saga", "session", {}) and not D.Allowed("saga", "bug"))
-- a full queue is trimmed in one go: max 100 -> down to 95, then it grows again
D.Register("rec", { name = "Recorder", max = 100 })
for i = 1, 101 do D.Send("rec", "pos", { i = i }) end
assert(#ns.Box("rec").events == 95 and ns.Box("rec").events[95].i == 101, "trimmed to 95 % with the newest kept")
for i = 1, 5 do D.Send("rec", "pos", {}) end
assert(#ns.Box("rec").events == 100, "no copy until over max again")
print("store ok")
