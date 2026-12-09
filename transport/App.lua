-- transport/App.lua: the way through the made four app. Out: the app reads madefour_data_db (this addon's
-- SavedVariables file, written by WoW on /reload and logout) and hands each addon's part to that addon's backend.
-- In: the app writes the folder madefour-data-inbox (an addon of its own, loaded before Data) with one file per
-- addon that sets madefour_data_inbox[<addon>]:
--   { v = 1, at = <server time made>, ack = { ["Realm-Name"] = seq },
--     chars = { ["Realm-Name"] = { [key] = value } }, all = { [key] = value } }
-- WoW loads the folder once per login: what the app delivers arrives with the next /reload.
local _, ns = ...

local function inbox(id)
	local all = rawget(_G, "madefour_data_inbox")
	local box = type(all) == "table" and all[id]
	return type(box) == "table" and box or nil
end

ns.Source("app", function(id, key, char)
	local box = inbox(id)
	if not box then return nil end
	local v = type(box.chars) == "table" and char and type(box.chars[char]) == "table" and box.chars[char][key]
	if v == nil and type(box.all) == "table" then v = box.all[key] end
	return v, box.at
end)

-- at login: the confirmations the app brought take the sent events out of the queue
ns.Event("PLAYER_LOGIN", function()
	local all = rawget(_G, "madefour_data_inbox")
	if type(all) ~= "table" then return end
	for id, box in pairs(all) do
		if type(box) == "table" and type(box.ack) == "table" then
			for char, seq in pairs(box.ack) do ns.Ack(id, char, seq) end
		end
	end
end)

function ns.AppInboxAt(id)
	local box = inbox(id)
	return box and tonumber(box.at)
end
