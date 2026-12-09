-- ui/Text.lua: the import dialog (the text way, core/Codec.lua packages); the export has its own (ui/Export.lua)
local _, ns = ...
local L = ns.L

local textWin
-- the import (mode "import"; "export" goes to ui/Export.lua)
function ns.ShowText(mode, ids)
	if mode == "export" then return ns.ShowExport(ids) end
	if not textWin then
		local ok, f = pcall(CreateFrame, "Frame", "madefour_data_text", UIParent, "ButtonFrameTemplate")
		if not ok then f = CreateFrame("Frame", "madefour_data_text", UIParent, "BasicFrameTemplateWithInset") end
		f:SetSize(560, 380); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
		f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
		tinsert(UISpecialFrames, "madefour_data_text")
		if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
		if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
		if f.portrait then f.portrait:Hide() end
		f:Hide()   -- (a new frame is shown)
		local PAD = 22
		f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		f.hint:SetPoint("TOPLEFT", PAD, -36); f.hint:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
		f.hint:SetJustifyH("LEFT"); f.hint:SetSpacing(2)
		-- the text: a box with a border, scrolling inside
		local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
		box:SetPoint("TOPLEFT", f, "TOPLEFT", PAD - 4, -76)
		box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(PAD - 4), 62)
		if box.SetBackdrop then
			box:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
				edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
			box:SetBackdropColor(0, 0, 0, 0.5)
			box:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.8)
		end
		local sc = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
		sc:SetPoint("TOPLEFT", 8, -8); sc:SetPoint("BOTTOMRIGHT", -28, 8)
		local eb = CreateFrame("EditBox", nil, sc)
		eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetMaxLetters(0); eb:SetFontObject("GameFontHighlightSmall")
		eb:SetWidth(470)
		eb:SetScript("OnEscapePressed", function() f:Hide() end)
		sc:SetScrollChild(eb)
		box:EnableMouse(true)
		box:SetScript("OnMouseDown", function() eb:SetFocus() end)
		f.edit = eb
		-- the footer: what happened on the left, the button on the right, both clear of the frame's edge
		f.go = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		f.go:SetSize(140, 26); f.go:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 22)
		f.msg = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		f.msg:SetPoint("LEFT", f, "BOTTOMLEFT", PAD, 35); f.msg:SetPoint("RIGHT", f.go, "LEFT", -12, 0); f.msg:SetJustifyH("LEFT")
		textWin = f
	end
	local f = textWin
	f.msg:SetText("")
	local function title(t) if f.SetTitle then f:SetTitle(t) elseif f.TitleText then f.TitleText:SetText(t) end end
	do
		title(L["made four Data – Import"])
		f.hint:SetText(L["Paste the text from the website here (Ctrl+V), then Apply."])
		f.edit:SetScript("OnTextChanged", nil)
		f.text = nil
		f.edit:SetText("")
		f.go:SetText(L["Apply"])
		f.go:SetScript("OnClick", function()
			local got, err = ns.Import(f.edit:GetText())
			if not got then f.msg:SetText("|cffff5a4a" .. tostring(err) .. "|r") return end
			local names = {}
			for _, g in ipairs(got) do names[#names + 1] = (ns.addons[g.id] and ns.addons[g.id].name or g.id) .. " (" .. #g.keys .. ")" end
			f.msg:SetText("|cff34c759" .. L["Applied:"] .. "|r " .. (#names > 0 and table.concat(names, ", ") or L["only confirmations"]))
		end)
		f:Show()
		f.edit:SetFocus()
	end
end

-- the public calls: an addon opens the dialogs from its own interface (e.g. Saga's plan window)
madefour_data.ShowImport = function() ns.ShowText("import") end
