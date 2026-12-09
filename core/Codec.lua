-- core/Codec.lua: the package format of made four Data: a Lua table as JSON, the JSON as
-- base64, behind a prefix with the format version: "M4D1:<base64>". The same package travels as a file (the app)
-- or as text (export / import). Plain Lua 5.1, data only: decoding never runs anything (no loadstring).
local _, ns = ...
ns = ns or {}
local C = {}
-- texts through the locale (core/Locale.lua, loaded after this file: looked up when an error happens)
local function T(s) return ns.L and ns.L[s] or s end
ns.Codec = C

local byte, char, sub, concat, format = string.byte, string.char, string.sub, table.concat, string.format
local floor, huge = math.floor, math.huge
local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next

C.PREFIX = "M4D1:"

-------------------------------------------------------------------------------
-- JSON
-------------------------------------------------------------------------------
local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function escape(s)
	return (s:gsub('[%c"\\]', function(c) return ESC[c] or format("\\u%04x", byte(c)) end))
end

-- a table is an array when its keys are exactly 1..n (n > 0); an empty table is an object ({})
local function isArray(t)
	local n = 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k ~= floor(k) then return false end
		n = n + 1
	end
	if n == 0 then return false end
	for i = 1, n do if t[i] == nil then return false end end
	return true, n
end

local encode
local function encodeValue(v, out, seen)
	local tv = type(v)
	if tv == "string" then
		out[#out + 1] = '"' .. escape(v) .. '"'
	elseif tv == "number" then
		if v ~= v or v == huge or v == -huge then out[#out + 1] = "null"
		elseif v == floor(v) and v > -1e15 and v < 1e15 then out[#out + 1] = format("%d", v)
		else out[#out + 1] = format("%.14g", v) end
	elseif tv == "boolean" then
		out[#out + 1] = v and "true" or "false"
	elseif tv == "table" then
		if seen[v] then error("Codec: a table contains itself") end
		seen[v] = true
		encode(v, out, seen)
		seen[v] = nil
	else
		out[#out + 1] = "null"   -- (nil inside an array, functions, frames: nothing to carry)
	end
end
encode = function(t, out, seen)
	local arr, n = isArray(t)
	if arr then
		out[#out + 1] = "["
		for i = 1, n do
			if i > 1 then out[#out + 1] = "," end
			encodeValue(t[i], out, seen)
		end
		out[#out + 1] = "]"
	else
		out[#out + 1] = "{"
		local first = true
		for k, v in pairs(t) do
			local tk, tv = type(k), type(v)
			if (tk == "string" or tk == "number") and tv ~= "function" and tv ~= "userdata" and tv ~= "thread" then
				if not first then out[#out + 1] = "," end
				first = false
				out[#out + 1] = '"' .. escape(tostring(k)) .. '":'
				encodeValue(v, out, seen)
			end
		end
		out[#out + 1] = "}"
	end
end

function C.ToJSON(v)
	local out = {}
	encodeValue(v, out, {})
	return concat(out)
end

-- decoding: a small recursive descent parser. Object keys that are plain integers ("23") come back as numbers,
-- so tables keyed by ids (flight points, quests) survive the round trip.
local function utf8(cp)
	if cp < 0x80 then return char(cp) end
	if cp < 0x800 then return char(0xC0 + floor(cp / 0x40), 0x80 + cp % 0x40) end
	if cp < 0x10000 then return char(0xE0 + floor(cp / 0x1000), 0x80 + floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40) end
	return char(0xF0 + floor(cp / 0x40000), 0x80 + floor(cp / 0x1000) % 0x40, 0x80 + floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

function C.FromJSON(s)
	if type(s) ~= "string" then return nil, T("no text") end
	local pos, len = 1, #s
	local value
	local function fail(msg) error({ codec = format(T("JSON, character %d: %s"), pos, T(msg)) }) end
	local function ws()
		local _, e = s:find("^[ \t\r\n]*", pos)
		pos = e + 1
	end
	local function str()
		pos = pos + 1   -- (the opening quote)
		local parts = {}
		while true do
			local a, b = s:find('["\\]', pos)
			if not a then fail("text without end") end
			parts[#parts + 1] = sub(s, pos, a - 1)
			if sub(s, a, a) == '"' then pos = a + 1 break end
			local e = sub(s, a + 1, a + 1)
			if e == "u" then
				local hex = sub(s, a + 2, a + 5)
				local cp = tonumber(hex, 16)
				if not cp then fail("\\u without number") end
				pos = a + 6
				-- a surrogate pair (characters beyond the basic plane)
				if cp >= 0xD800 and cp <= 0xDBFF and sub(s, pos, pos + 1) == "\\u" then
					local lo = tonumber(sub(s, pos + 2, pos + 5), 16)
					if lo and lo >= 0xDC00 and lo <= 0xDFFF then
						cp = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00)
						pos = pos + 6
					end
				end
				parts[#parts + 1] = utf8(cp)
			else
				local map = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
				local c = map[e]
				if not c then fail("unknown escape") end
				parts[#parts + 1] = c
				pos = a + 2
			end
		end
		return concat(parts)
	end
	local depth = 0
	value = function()
		ws()
		local c = sub(s, pos, pos)
		if c == "{" then
			depth = depth + 1
			if depth > 200 then fail("nested too deep") end
			pos = pos + 1
			local t = {}
			ws()
			if sub(s, pos, pos) == "}" then pos = pos + 1; depth = depth - 1; return t end
			while true do
				ws()
				if sub(s, pos, pos) ~= '"' then fail("key expected") end
				local k = str()
				ws()
				if sub(s, pos, pos) ~= ":" then fail(": expected") end
				pos = pos + 1
				local v = value()
				local nk = k:find("^%-?%d+$") and #k < 16 and tonumber(k) or nil
				t[nk or k] = v
				ws()
				local d = sub(s, pos, pos)
				pos = pos + 1
				if d == "}" then break end
				if d ~= "," then fail(", or } expected") end
			end
			depth = depth - 1
			return t
		elseif c == "[" then
			depth = depth + 1
			if depth > 200 then fail("nested too deep") end
			pos = pos + 1
			local t, n = {}, 0
			ws()
			if sub(s, pos, pos) == "]" then pos = pos + 1; depth = depth - 1; return t end
			while true do
				n = n + 1
				t[n] = value()
				ws()
				local d = sub(s, pos, pos)
				pos = pos + 1
				if d == "]" then break end
				if d ~= "," then fail(", or ] expected") end
			end
			depth = depth - 1
			return t
		elseif c == '"' then
			return str()
		elseif c == "t" and sub(s, pos, pos + 3) == "true" then pos = pos + 4; return true
		elseif c == "f" and sub(s, pos, pos + 4) == "false" then pos = pos + 5; return false
		elseif c == "n" and sub(s, pos, pos + 3) == "null" then pos = pos + 4; return nil
		else
			local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
			if not num or num == "" or num == "-" then fail("unexpected character") end
			pos = pos + #num
			local v = tonumber(num)
			if not v then fail("no number") end
			return v
		end
	end
	local ok, res = pcall(function()
		local v = value()
		ws()
		if pos <= len then fail("text after the end") end
		return v
	end)
	if ok then return res end
	return nil, type(res) == "table" and res.codec or tostring(res)
end

-------------------------------------------------------------------------------
-- base64 (RFC 4648, standard alphabet, with padding)
-------------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local ENC, DEC = {}, {}
for i = 1, 64 do
	local c = sub(B64, i, i)
	ENC[i - 1] = c
	DEC[byte(c)] = i - 1
end

function C.ToBase64(s)
	local out, n = {}, 0
	for i = 1, #s - 2, 3 do
		local a, b, c = byte(s, i, i + 2)
		local v = a * 65536 + b * 256 + c
		n = n + 1
		out[n] = ENC[floor(v / 262144)] .. ENC[floor(v / 4096) % 64] .. ENC[floor(v / 64) % 64] .. ENC[v % 64]
	end
	local rest = #s % 3
	if rest == 1 then
		local v = byte(s, #s) * 65536
		out[n + 1] = ENC[floor(v / 262144)] .. ENC[floor(v / 4096) % 64] .. "=="
	elseif rest == 2 then
		local a, b = byte(s, #s - 1, #s)
		local v = a * 65536 + b * 256
		out[n + 1] = ENC[floor(v / 262144)] .. ENC[floor(v / 4096) % 64] .. ENC[floor(v / 64) % 64] .. "="
	end
	return concat(out)
end

function C.FromBase64(s)
	s = s:gsub("[^%w%+/=]", "")   -- (line breaks and spaces from copying)
	if #s % 4 ~= 0 then return nil, T("base64 length does not fit") end
	local out, n = {}, 0
	for i = 1, #s, 4 do
		local a, b, c, d = byte(s, i, i + 3)
		local va, vb = DEC[a], DEC[b]
		if not (va and vb) then return nil, T("no base64") end
		local vc, vd = DEC[c], DEC[d]
		local v = va * 262144 + vb * 4096 + (vc or 0) * 64 + (vd or 0)
		n = n + 1
		if not vc then out[n] = char(floor(v / 65536))
		elseif not vd then out[n] = char(floor(v / 65536), floor(v / 256) % 256)
		else out[n] = char(floor(v / 65536), floor(v / 256) % 256, v % 256) end
	end
	return concat(out)
end

-------------------------------------------------------------------------------
-- package
-------------------------------------------------------------------------------
function C.Pack(t)
	return C.PREFIX .. C.ToBase64(C.ToJSON(t))
end

-- the table of a package, or nil and why not
function C.Unpack(text)
	if type(text) ~= "string" then return nil, T("no text") end
	text = text:gsub("^%s+", ""):gsub("%s+$", "")
	if sub(text, 1, #C.PREFIX) ~= C.PREFIX then return nil, T("no made four package (does not start with %s)"):format(C.PREFIX) end
	local json, err = C.FromBase64(sub(text, #C.PREFIX + 1))
	if not json then return nil, err end
	local t, err2 = C.FromJSON(json)
	if type(t) ~= "table" then return nil, err2 or T("The package is empty.") end
	return t
end

return C
