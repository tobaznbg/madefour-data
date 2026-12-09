-- luajit tests/codec_test.lua (from the addon folder): the codec round trip
local C = loadfile("core/Codec.lua")("madefour-data", {})
local n = 0
local function eq(a, b, path)
	path = path or "v"
	if type(a) ~= type(b) then error(path .. ": " .. type(a) .. " ~= " .. type(b)) end
	if type(a) == "table" then
		for k, v in pairs(a) do eq(v, b[k], path .. "." .. tostring(k)) end
		for k in pairs(b) do if a[k] == nil then error(path .. "." .. tostring(k) .. " extra") end end
	elseif a ~= b then error(path .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
	n = n + 1
end
local sample = { v = 1, dir = "out", char = "Forever-Tyra", at = 1796800000, text = 'Ä"ö\\ü\n\tß – 🐺',
	ids = { [23] = true, [457] = true }, list = { 1, 2.5, -3, "x", false }, empty = {},
	deep = { a = { b = { c = { 1, { d = "e" } } } } }, big = 123456789012 }
local packed = C.Pack(sample)
assert(packed:sub(1, 5) == "M4D1:")
eq(sample, assert(C.Unpack(packed)))
eq(sample, assert(C.Unpack("  " .. packed:sub(1, 40) .. "\n" .. packed:sub(41) .. "  ")))
for _, s in ipairs({ "", "a", "ab", "abc", "abcd", string.rep("\255\0\128", 33) }) do
	assert(C.FromBase64(C.ToBase64(s)) == s, "base64 " .. #s)
end
assert(C.FromJSON('"\\u00e4\\ud83d\\ude00"') == "ä😀")
assert(not C.Unpack("M4D1:@@@@"))
assert(not C.Unpack("hello"))
local bad, why = C.FromJSON('{"a":1,}')
assert(bad == nil and why, "trailing comma must fail")
-- a large package (a plan of ~500 KB)
local steps = {}
for i = 1, 4000 do steps[i] = { k = "accept", q = i, n = "Sprich mit Gann Stonespire " .. i, m = 1440, x = 0.5123, y = 0.4321 } end
local t0 = os.clock()
local p = C.Pack({ steps = steps })
local back = assert(C.Unpack(p))
eq({ steps = steps }, back)
print(("codec ok: %d checks, big package %d KB, round trip %.0f ms"):format(n, math.floor(#p / 1024), (os.clock() - t0) * 1000))
