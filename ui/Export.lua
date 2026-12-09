-- ui/Export.lua: the export dialog in made four's own look (as the consent dialog): logo and headline, two numbered
-- steps - 1 copy the export text (already selected), 2 upload it on the upload page (address to copy, sign-in there) -
-- and one grey line saying what the export holds. Nothing is confirmed here: exported events stay in the queue until
-- an ack comes (app or import) or the queue is full; the server skips numbers it already has.
local _, ns = ...
local L = ns.L

local W, PAD = 500, 28
local LOGO = "Interface\\AddOns\\madefour-data\\media\\logo"
local FIELD_W = W - 2 * PAD - 40
local dlg

local function font(fs, objects)
	for _, o in ipairs(objects) do
		if _G[o] then fs:SetFontObject(o) return end
	end
end

-- a one-line field whose text can be selected and copied but not changed
local function copyField(parent)
	local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	eb:SetAutoFocus(false); eb:SetMaxLetters(0); eb:SetSize(FIELD_W, 22)
	eb:SetFontObject("ChatFontSmall")
	eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(self.fixed or "") self:HighlightText() end end)
	eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	eb:SetScript("OnMouseUp", function(self) self:HighlightText() end)
	eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	function eb:SetFixed(text) self.fixed = text; self:SetText(text); self:SetCursorPosition(0) end
	return eb
end

-- a numbered step: a round number, a title, a line under it
local function step(parent, n, y)
	local num = parent:CreateFontString(nil, "OVERLAY")
	font(num, { "GameFontNormalLarge", "GameFontNormal" })
	num:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y)
	num:SetText(tostring(n))
	local title = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD + 28, y)
	local sub = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
	sub:SetWidth(W - 2 * PAD - 28); sub:SetJustifyH("LEFT")
	return title, sub
end

local function build()
	local ok, f = pcall(CreateFrame, "Frame", "madefour_data_export", UIParent, "ButtonFrameTemplate")
	if not ok then f = CreateFrame("Frame", "madefour_data_export", UIParent, "BasicFrameTemplateWithInset") end
	f:SetSize(W, 360); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
	f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
	tinsert(UISpecialFrames, "madefour_data_export")
	if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
	if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
	if f.portrait then f.portrait:Hide() end
	if f.SetTitle then f:SetTitle("made four") elseif f.TitleText then f.TitleText:SetText("made four") end
	f:Hide()   -- (a new frame is shown)

	local logo = f:CreateTexture(nil, "ARTWORK")
	logo:SetSize(48, 48); logo:SetTexture(LOGO); logo:SetPoint("TOP", 0, -36)
	local head = f:CreateFontString(nil, "OVERLAY")
	font(head, { "GameFontHighlightHuge", "GameFontHighlightLarge" })
	head:SetPoint("TOP", logo, "BOTTOM", 0, -6); head:SetText(L["Export"])

	local t1, s1 = step(f, 1, -128)
	t1:SetText(L["Copy"]); s1:SetText(L["The text is selected – Ctrl+C copies it."])
	f.text = copyField(f); f.text:SetPoint("TOPLEFT", s1, "BOTTOMLEFT", 6, -6)

	local t2, s2 = step(f, 2, -206)
	t2:SetText(L["Upload"]); s2:SetText(L["Paste it on our upload page – you sign in there."])
	f.url = copyField(f); f.url:SetPoint("TOPLEFT", s2, "BOTTOMLEFT", 6, -6)

	f.summary = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.summary:SetPoint("BOTTOM", f, "BOTTOM", 0, 62); f.summary:SetWidth(W - 2 * PAD)

	local function button(text, fn)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetText(text)
		local fs = b:GetFontString()
		b:SetSize(math.max(150, (fs and fs:GetStringWidth() or 0) + 36), 26)
		b:SetScript("OnClick", fn)
		return b
	end
	local close = button(L["Close"], function() f:Hide() end)
	close:SetPoint("BOTTOM", f, "BOTTOM", 0, 22)
	return f
end

-- ids: an addon id, a list of them, or nil for every registered addon
function ns.ShowExport(ids)
	dlg = dlg or build()
	local f = dlg
	if type(ids) == "string" then ids = { ids } end
	local text, pkg = ns.Export(ids)
	local current = text and pkg or nil
	f.text:SetFixed(text or L["Export failed: %s"]:format(tostring(pkg)))
	f.url:SetFixed("https://" .. ns.UPLOAD_URL)
	local events, states, first = 0, 0, nil
	for _, part in pairs(current and current.addons or {}) do
		events = events + #part.events
		for _ in pairs(part.state) do states = states + 1 end
		for _, ev in ipairs(part.events) do if ev.t and (not first or ev.t < first) then first = ev.t end end
	end
	local parts = { L["%d events"]:format(events), L["%d states"]:format(states) }
	if first then parts[#parts + 1] = L["since %s"]:format(date("%d.%m. %H:%M", first)) end
	parts[#parts + 1] = tostring(current and current.char or "?")
	f.summary:SetText(table.concat(parts, "  ·  "))
	f:Show()
	f.text:SetFocus(); f.text:HighlightText()
end
madefour_data.ShowExport = ns.ShowExport
