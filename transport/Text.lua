-- transport/Text.lua: the way as text, without the app. The same package as the app's files (core/Codec.lua):
--   export ("dir" = "out"): what waits to go out for this character - per addon its states and events (seq, ack)
--   import ("dir" = "in"):  what an addon receives - per addon { ack = seq, data = { [key] = value } }
-- The player uploads an export on the upload page (ns.UPLOAD_URL, sign-in there) and confirms it in the dialog, which
-- takes the exported events out of the queue. An import replaces the last import of that addon for this character
-- and confirms what arrived (ack), exactly as the app's delivery does.
local _, ns = ...
local C = ns.Codec
local L = ns.L

-- the export of this character: every addon in ids (all registered ones when nil). Returns the text and the package.
function ns.Export(ids)
	local char = ns.CharKey()
	if not char then return nil, L["Character not known yet"] end
	local pkg = { v = 1, dir = "out", char = char, at = ns.Now(), data = ns.D.VERSION, addons = {} }
	for _, id in ipairs(ids or ns.order) do
		local b = ns.addons[id] and ns.Box(id, char)
		if b then
			local state = {}
			for key, s in pairs(b.state) do
				if ns.Included(id, key) then state[key] = s.d end
			end
			local events = {}
			for _, ev in ipairs(b.events) do
				if ns.Included(id, ev.e) then events[#events + 1] = ev end
			end
			pkg.addons[id] = { seq = b.seq, ack = b.ack, state = state, events = events }
		end
	end
	return C.Pack(pkg), pkg
end

-- an imported package: what it brought, or nil and why not
function ns.Import(text)
	local pkg, err = C.Unpack(text)
	if not pkg then return nil, err end
	if pkg.dir ~= "in" then return nil, L["This is no package for the game (rather an export)."] end
	local char = ns.CharKey()
	if pkg.char and pkg.char ~= char then
		return nil, L["The package is for %s, logged in is %s."]:format(tostring(pkg.char), tostring(char))
	end
	if type(pkg.addons) ~= "table" then return nil, L["The package is empty."] end
	local got = {}
	for id, part in pairs(pkg.addons) do
		if type(id) == "string" and type(part) == "table" then
			local b = ns.Box(id, char)
			if b then
				if type(part.data) == "table" then
					b.import = { at = tonumber(pkg.at) or ns.Now(), data = part.data }
					local keys = {}
					for key in pairs(part.data) do keys[#keys + 1] = key end
					got[#got + 1] = { id = id, keys = keys }
				end
				if part.ack then ns.Ack(id, char, part.ack) end
			end
		end
	end
	for _, g in ipairs(got) do ns.Fire("inbox", g.id, g.keys) end
	return got
end

ns.Source("import", function(id, key, char)
	local b = char and ns.DB().chars[char] and ns.DB().chars[char][id]
	local imp = b and b.import
	if type(imp) ~= "table" or type(imp.data) ~= "table" then return nil end
	return imp.data[key], imp.at
end)
