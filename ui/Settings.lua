-- ui/Settings.lua: made four Data in the game's own options (Options › AddOns › made four Data), no window of its own:
-- a checkbox for the automatic cloud sync (the answer to the consent question, ui/Consent.lua) and the buttons export
-- and import (ui/Text.lua). /m4-data opens this page.
--
-- The game's Settings API changed between client versions, so each call is tried in its known forms; a client without
-- the vertical layout gets a canvas page with the same three controls.
local _, ns = ...
local L = ns.L

local NAME = "made four Data"
local category

local function getSync() local c = ns.DB().consent; return (c and c.sync == true) or false end
local function setSync(v) ns.SetConsent(v and true or false) end

local SYNC_TIP
local function tips()
	SYNC_TIP = L["With your permission the made four app syncs the data our addons store on your computer with our cloud automatically. Without it, use export and import with text."]
end

-- the vertical layout (the look of every other options page)
local function vertical()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local cat, layout = Settings.RegisterVerticalLayoutCategory(NAME)
	local boolean = (Settings.VarType and Settings.VarType.Boolean) or "boolean"
	local setting
	local tries = {   -- (11.x; 10.x with a variable table)
		function() return Settings.RegisterProxySetting(cat, "MADEFOUR_DATA_SYNC", boolean, L["Automatic sync"], false, getSync, setSync) end,
		function() return Settings.RegisterProxySetting(cat, "MADEFOUR_DATA_SYNC", {}, boolean, L["Automatic sync"], false, getSync, setSync) end,
	}
	for _, try in ipairs(tries) do
		local ok, s = pcall(try)
		if ok and s then setting = s break end
	end
	if not setting then return end
	local check = Settings.CreateCheckbox or Settings.CreateCheckBox
	if not (check and pcall(check, cat, setting, SYNC_TIP)) then return end
	if layout and layout.AddInitializer and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer(L["Game state as text"], L["Export"], function() ns.ShowExport() end,
			L["Your game state as text, to paste on the website."], true))
		layout:AddInitializer(CreateSettingsButtonInitializer(L["Plans from text"], L["Import"], function() ns.ShowText("import") end,
			L["Paste the website's answer (plans) as text."], true))
	end
	Settings.RegisterAddOnCategory(cat)
	ns.On("consent", function() if setting.NotifyUpdate then pcall(setting.NotifyUpdate, setting) end end)
	return cat
end

-- the canvas page (older clients): the same controls on a plain panel
local function canvas()
	local p = CreateFrame("Frame")
	p.name = NAME
	local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16); title:SetText(NAME)
	local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", -4, -16)
	local label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", cb, "RIGHT", 4, 0); label:SetText(L["Automatic sync"])
	local tip = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	tip:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 4, -4); tip:SetWidth(520); tip:SetJustifyH("LEFT"); tip:SetText(SYNC_TIP)
	cb:SetScript("OnClick", function(self) setSync(self:GetChecked()) end)
	p:SetScript("OnShow", function() cb:SetChecked(getSync()) end)
	local exp = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	exp:SetSize(150, 24); exp:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 0, -16); exp:SetText(L["Export"])
	exp:SetScript("OnClick", function() ns.ShowExport() end)
	local imp = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	imp:SetSize(150, 24); imp:SetPoint("LEFT", exp, "RIGHT", 10, 0); imp:SetText(L["Import"])
	imp:SetScript("OnClick", function() ns.ShowText("import") end)
	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		local cat = Settings.RegisterCanvasLayoutCategory(p, NAME)
		Settings.RegisterAddOnCategory(cat)
		return cat
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(p)
		return p
	end
end

local function register()
	if category then return end
	tips()
	local ok, cat = pcall(vertical)
	category = (ok and cat) or canvas()
end

-- /m4-data: the page
function ns.OpenSettings()
	register()
	if Settings and Settings.OpenToCategory and category and category.GetID then
		Settings.OpenToCategory(category:GetID())
	elseif InterfaceOptionsFrame_OpenToCategory and category then
		InterfaceOptionsFrame_OpenToCategory(category)
		InterfaceOptionsFrame_OpenToCategory(category)   -- (the old frame needs it twice the first time)
	end
end
madefour_data.Open = ns.OpenSettings

ns.Event("PLAYER_LOGIN", register)
