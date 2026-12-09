-- ui/Consent.lua: the one question made four Data asks - may the made four app sync the data the made four addons record
-- on this computer with the made four cloud automatically? Recording locally is always allowed and not asked; without
-- the sync the exchange works by hand (export / import). Two answers: allow the automatic sync, or not.
-- Asked at the first login with Data (a few seconds after it), until answered; /m4-data consent asks again. The height follows the text, so nothing can overlap.
local _, ns = ...
local L = ns.L

local W, PAD = 540, 30
local TEXT_W = W - 2 * PAD
local LOGO = "Interface\\AddOns\\madefour-data\\media\\logo"

local dlg
local function font(fs, objects)
	for _, o in ipairs(objects) do
		if _G[o] then fs:SetFontObject(o) return end
	end
end

local function text(f, obj, justify)
	local s = f:CreateFontString(nil, "OVERLAY")
	font(s, { obj })
	s:SetWidth(TEXT_W); s:SetJustifyH(justify or "LEFT"); s:SetSpacing(3)
	return s
end

local function build()
	local ok, f = pcall(CreateFrame, "Frame", "madefour_data_consent", UIParent, "ButtonFrameTemplate")
	if not ok then f = CreateFrame("Frame", "madefour_data_consent", UIParent, "BasicFrameTemplateWithInset") end
	f:SetWidth(W)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true); f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
	if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
	if f.portrait then f.portrait:Hide() end
	if f.SetTitle then f:SetTitle("made four") elseif f.TitleText then f.TitleText:SetText("made four") end

	f.logo = f:CreateTexture(nil, "ARTWORK")
	f.logo:SetSize(64, 64)
	f.logo:SetTexture(LOGO)
	f.headline = f:CreateFontString(nil, "OVERLAY")
	font(f.headline, { "GameFontHighlightHuge", "GameFontHighlightLarge" })
	f.headline:SetText("made four Data")
	f.about = text(f, "GameFontHighlight")
	f.ask = text(f, "GameFontHighlight")

	-- two buttons, each as wide as its text needs (at least MIN), centred together in the footer
	local MIN, GAP = 180, 14
	local btns = {}
	for i, b in ipairs({ { true, L["Allow automatic sync"] }, { false, L["Exchange by hand only"] } }) do
		local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		btn:SetText(b[2])
		local fs = btn:GetFontString()
		btn:SetSize(math.max(MIN, (fs and fs:GetStringWidth() or 0) + 40), 28)
		btns[i] = btn
		btn:SetScript("OnClick", function()
			f:Hide()
			ns.SetConsent(b[1])
			ns.Print((b[1] and L["Automatic sync allowed. Change it: %s"] or L["No automatic sync – export and import by hand. Change it: %s"]):format("/m4-data consent"))
		end)
	end
	local total = btns[1]:GetWidth() + GAP + btns[2]:GetWidth()
	btns[1]:SetPoint("BOTTOMLEFT", f, "BOTTOM", -total / 2, 20)
	btns[2]:SetPoint("LEFT", btns[1], "RIGHT", GAP, 0)
	tinsert(UISpecialFrames, "madefour_data_consent")
	return f
end

-- lays the dialog out from the top and returns its height
local function layout(f)
	local y = -38
	local function place(region, h, gap, centred)
		region:ClearAllPoints()
		if centred then region:SetPoint("TOP", f, "TOP", 0, y)
		else region:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y) end
		y = y - h - (gap or 0)
	end
	place(f.logo, 64, 10, true)
	place(f.headline, f.headline:GetStringHeight(), 20, true)
	place(f.about, f.about:GetStringHeight(), 12)
	place(f.ask, f.ask:GetStringHeight(), 0)
	return -y + 24 + 20 + 28 + 18   -- (a gap, then the buttons' footer)
end

function ns.AskConsent(force)
	if not force and ns.DB().consent then return end
	dlg = dlg or build()
	local f = dlg
	f.about:SetText(L["Our addons store events and information locally on your computer."])
	f.ask:SetText(L["With your permission the made four app syncs this data with our cloud automatically – plans come into the game without a detour, and we can improve our services. You can also use the import and export function with text instead."])
	f:SetHeight(layout(f))
	f:Show()
	-- (text heights are exact only once the strings were drawn: lay out again on the next frame)
	C_Timer.After(0, function() if f:IsShown() then f:SetHeight(layout(f)) end end)
end

ns.Event("PLAYER_LOGIN", function() C_Timer.After(5, function() ns.AskConsent(false) end) end)
