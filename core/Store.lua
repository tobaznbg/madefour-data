-- core/Store.lua: what Data keeps (SavedVariables madefour_data_db) and the public API on it.
--
--   madefour_data_db = {
--     v = 1,
--     consent = { sync = true | false, at = <server time> },   -- may it go to the cloud? nil: not asked yet
--     chars = { ["Realm-Name"] = { [addon] = {
--       seq = <last event number>, ack = <highest number the outside confirmed>,
--       events = { { s = seq, t = <server time>, e = kind, ... }, ... },     -- waiting to go out, oldest first
--       state = { [key] = { t = <server time>, d = <value> } },              -- latest wins
--       import = { at = <server time>, data = { [key] = <value> } },         -- the last imported package
--     } } },
--   }
--
-- Recording locally is always allowed: an addon's events and states are kept here whatever the player answered.
-- What the player decides is only whether the made four app may sync them with the made four cloud automatically;
-- export and import by hand are the player's own acts. Single kinds cannot be switched off.
-- An addon registers once (madefour_data.Register); then it hands over events and states by lower-case names.
local _, ns = ...
local D = ns.D

local DEFAULT_MAX = 5000   -- events kept per addon and character when the addon declares no max

ns.addons, ns.order = {}, {}   -- [id] = spec; ids in registration order

-------------------------------------------------------------------------------
-- saved variables
-------------------------------------------------------------------------------
local db
function ns.DB()
	if not db then
		madefour_data_db = type(madefour_data_db) == "table" and madefour_data_db or {}
		db = madefour_data_db
		db.v = 1
		db.allow = nil   -- (switches per kind existed in 0.2-0.4; there are none any more)
		db.chars = type(db.chars) == "table" and db.chars or {}
	end
	return db
end

-- the box of one addon for one character (the current one when char is nil); nil before the character is known
function ns.Box(id, char)
	char = char or ns.CharKey()
	if not char then return nil end
	local chars = ns.DB().chars
	chars[char] = chars[char] or {}
	local b = chars[char][id]
	if not b then
		b = { seq = 0, ack = 0, events = {}, state = {} }
		chars[char][id] = b
	end
	b.events, b.state = b.events or {}, b.state or {}
	return b
end

-------------------------------------------------------------------------------
-- registration
-------------------------------------------------------------------------------
-- spec = { name = "made four Saga", max = 5000 } - max: events kept per character (the oldest go first). Kinds of
-- events and keys of states need no declaring: lower case names ("bug", "session").
function D.Register(id, spec)
	if type(id) ~= "string" or not id:find("^[a-z][a-z0-9_]*$") or type(spec) ~= "table" then
		error("madefour_data.Register: id (lower case) and spec expected", 2)
	end
	local s = { id = id, name = tostring(spec.name or id), max = tonumber(spec.max) or DEFAULT_MAX }
	if not ns.addons[id] then table.insert(ns.order, id) end
	ns.addons[id] = s
	ns.Fire("register", id)
	return true
end

local function validName(k) return type(k) == "string" and k:find("^[a-z][a-z0-9_]*$") ~= nil end

-------------------------------------------------------------------------------
-- consent and switches
-------------------------------------------------------------------------------
-- is this kind part of a sync or an export? (its addon registered)
function ns.Included(id, kind)
	return ns.addons[id] ~= nil and validName(kind)
end

-- may this kind go to the cloud automatically now? The player allowed the sync.
function D.Allowed(id, kind)
	local c = ns.DB().consent
	return (c and c.sync == true or false) and ns.Included(id, kind)
end

-- the answer to the one question: may the app sync the recorded data with the cloud automatically?
function ns.SetConsent(sync)
	ns.DB().consent = { sync = sync and true or false, at = ns.Now() }
	ns.Fire("consent", sync)
	for _, id in ipairs(ns.order) do ns.Fire("outbox", id) end
end

-------------------------------------------------------------------------------
-- out: events and states
-------------------------------------------------------------------------------
-- the oldest go when the queue is over max - down to 95 % in one go, so a full queue is not copied for every event
local function trim(b, max)
	local n = #b.events
	if n <= max then return end
	local keep, from = {}, n - math.floor(max * 0.95) + 1
	for i = from, n do keep[#keep + 1] = b.events[i] end
	b.events = keep
end

-- an event goes into the queue: fields is a flat table (strings, numbers, booleans, small tables), TAKEN OVER as it
-- is (no copy - one table per event, not two: less garbage); the caller must not change it afterwards. s, t and e are
-- set here. Returns its number, or nil and why not.
function D.Send(id, kind, fields)
	if not ns.addons[id] then return nil, "addon not registered" end
	if not validName(kind) then return nil, "bad kind" end
	local b = ns.Box(id)
	if not b then return nil, "no character yet" end
	local ev = type(fields) == "table" and fields or {}
	b.seq = b.seq + 1
	ev.s, ev.t, ev.e = b.seq, ns.Now(), kind
	b.events[#b.events + 1] = ev
	trim(b, ns.addons[id].max)
	ns.Fire("outbox", id)
	return ev.s
end

-- a state is set: only the newest value goes out (the character's progress, its known flight points, ...)
function D.Put(id, key, value)
	if not ns.addons[id] then return false, "addon not registered" end
	if not validName(key) then return false, "bad key" end
	local b = ns.Box(id)
	if not b then return false, "no character yet" end
	b.state[key] = { t = ns.Now(), d = value }
	ns.Fire("outbox", id)
	return true
end

-- the outside confirmed everything of this addon and character up to seq: those events leave the queue
function ns.Ack(id, char, seq)
	seq = tonumber(seq)
	if not seq then return end
	local b = ns.Box(id, char)
	if not b or seq <= (b.ack or 0) then return end
	b.ack = seq
	local keep = {}
	for _, ev in ipairs(b.events) do if (ev.s or 0) > seq then keep[#keep + 1] = ev end end
	b.events = keep
	ns.Fire("outbox", id)
end

-------------------------------------------------------------------------------
-- in: what came from the outside
-------------------------------------------------------------------------------
-- sources register a reader: fn(id, key, char) -> value, at (server time it was made); the newest wins
ns.sources = {}
function ns.Source(name, fn) ns.sources[#ns.sources + 1] = { name = name, fn = fn } end

-- the value an addon received for this character (or for everyone), with where it came from:
--   value, { src = "app" | "import", at = <server time> }
function D.Get(id, key)
	if type(id) ~= "string" or type(key) ~= "string" then return nil end
	local char = ns.CharKey()
	local best, bestAt, bestSrc
	for _, s in ipairs(ns.sources) do
		local ok, v, at = pcall(s.fn, id, key, char)
		if ok and v ~= nil and (best == nil or (tonumber(at) or 0) > (bestAt or 0)) then
			best, bestAt, bestSrc = v, tonumber(at) or 0, s.name
		end
	end
	if best == nil then return nil end
	return best, { src = bestSrc, at = bestAt }
end
