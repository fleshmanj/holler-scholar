local addonName, core = ...
local tradeZoneChannelID = 2
local lastSent
local draftLanguageID
local selectedAd
local draftDestination = "TRADE"
local showTemplate, storeDraft, refreshBoard
local pendingSends = {}
local paletteName = "teal"
local palettes = core.palettes

local resendButton = CreateFrame("Button", "TradeReplayResendButton", UIParent, "UIPanelButtonTemplate")
resendButton:SetSize(104, 22)
resendButton:SetPoint("TOPLEFT", ChatFrame1, "TOPRIGHT", 8, 0)
resendButton:SetText("Send Again")
resendButton:RegisterForClicks("LeftButtonUp")

resendButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Send Again")
    GameTooltip:AddLine(lastSent and lastSent.message or "Post a message in Trade first.", 1, 1, 1, true)
    GameTooltip:AddLine("Holler Scholar sends one message when you choose to send or resend a post. It never posts on a timer. Follow Blizzard’s chat and advertising rules, use the appropriate channel, and avoid repetitive posting.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end)
resendButton:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

local editor = CreateFrame("Frame", "TradeReplayEditor", UIParent, "BackdropTemplate")
editor:SetSize(748, 380)
editor:SetPoint("CENTER")
editor:SetFrameStrata("DIALOG")
editor:SetClampedToScreen(true)
editor:EnableMouse(true)
editor:SetMovable(true)
editor:RegisterForDrag("LeftButton")
editor:SetScript("OnDragStart", editor.StartMoving)
editor:SetScript("OnDragStop", editor.StopMovingOrSizing)
editor:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
editor:SetBackdropColor(0.09, 0.075, 0.065, 1)
editor:SetBackdropBorderColor(0.55, 0.37, 0.19, 1)
local title = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", 0, -13)
title:SetText("Holler Scholar")
title:SetTextColor(0.95, 0.78, 0.53)
local closeButton = CreateFrame("Button", nil, editor, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", -4, -4)
closeButton:SetScript("OnClick", function() editor:Hide() end)
editor:Hide()
tinsert(UISpecialFrames, "TradeReplayEditor")

local sidebarBackground = editor:CreateTexture(nil, "BORDER")
sidebarBackground:SetPoint("TOPLEFT", 10, -40)
sidebarBackground:SetPoint("BOTTOMLEFT", 10, 10)
sidebarBackground:SetWidth(216)
sidebarBackground:SetColorTexture(0.14, 0.115, 0.09, 1)
local divider = editor:CreateTexture(nil, "ARTWORK")
divider:SetPoint("TOPLEFT", sidebarBackground, "TOPRIGHT")
divider:SetPoint("BOTTOMLEFT", sidebarBackground, "BOTTOMRIGHT")
divider:SetWidth(1)
divider:SetColorTexture(0.45, 0.30, 0.15, 1)

local nameLabel = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
nameLabel:SetPoint("TOPLEFT", 244, -77)
nameLabel:SetText("Post name")
local postName = CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
postName:SetPoint("LEFT", nameLabel, "RIGHT", 10, 0)
postName:SetSize(300, 24)
postName:SetAutoFocus(false)
postName:SetMaxLetters(48)
local destination = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
destination:SetPoint("TOPRIGHT", -18, -71)
destination:SetSize(152, 24)

local label = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
label:SetPoint("TOPLEFT", 244, -112)
label:SetText("Trade message")

local input = CreateFrame("ScrollFrame", nil, editor, "InputScrollFrameTemplate")
local editBox = input.EditBox
-- The template sizes its edit box at load time, before this scroll frame is anchored.
input:HookScript("OnSizeChanged", function(_, width)
    editBox:SetWidth(math.max(1, width - 18))
end)
input:SetPoint("TOPLEFT", 244, -131)
input:SetPoint("BOTTOMRIGHT", -42, 77)
editBox:SetWidth(math.max(1, input:GetWidth() - 18))
editBox:SetMultiLine(true)
editBox:SetAutoFocus(false)
editBox:EnableMouse(true)
editBox:SetHyperlinksEnabled(false)
editBox:SetAltArrowKeyMode(false)
editBox:SetMaxLetters(0)
editBox:SetMaxBytes(0)
input.CharCount:Hide()
editBox:SetScript("OnEscapePressed", function()
    editor:Hide()
end)
editor:SetScript("OnHide", function()
    if storeDraft then storeDraft() end
    editBox:ClearFocus()
    postName:ClearFocus()
end)

local hint = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
hint:SetPoint("BOTTOMLEFT", 244, 53)
hint:SetText("Shift-click an item to link it. Use Copy Ad / Paste Ad to keep links.")

hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
    if link and editor:IsShown() and editBox:HasFocus() then
        editBox:Insert(link)
    end
end)

local status = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
status:SetPoint("BOTTOMLEFT", 244, 36)
status:SetWidth(460)
status:SetJustifyH("LEFT")

local professionButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
professionButton:SetSize(118, 24)
professionButton:SetPoint("BOTTOMLEFT", 240, 10)
professionButton:SetText("Link Profession")
professionButton:SetScript("OnClick", function()
    local getProfessionLink = C_TradeSkillUI.GetTradeSkillListLink
    if not getProfessionLink then
        status:SetText("This client does not provide profession links.")
        return
    end
    local link = getProfessionLink()
    if not link or link == "" then
        status:SetText("Open the profession you want to link and try again.")
        return
    end
    editBox:SetFocus()
    editBox:Insert(link)
    status:SetText("")
end)

local copyButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
copyButton:SetSize(68, 24)
copyButton:SetPoint("LEFT", professionButton, "RIGHT", 6, 0)
copyButton:SetText("Copy Ad")
copyButton:SetScript("OnClick", function()
    local message = editBox:GetText()
    if not message:find("%S") then
        status:SetText("Enter a message to copy.")
        return
    end
    TradeReplayDB.copiedAd = message
    status:SetText("Copied the full ad with its links.")
end)

local pasteButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
pasteButton:SetSize(68, 24)
pasteButton:SetPoint("LEFT", copyButton, "RIGHT", 6, 0)
pasteButton:SetText("Paste Ad")
pasteButton:SetScript("OnClick", function()
    local message = TradeReplayDB.copiedAd
    if not message then
        status:SetText("Use Copy Ad to save a message first.")
        return
    end
    editBox:SetFocus()
    editBox:Insert(message)
    status:SetText("")
end)

local normalizeAd = core.normalize

local saveButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
saveButton:SetSize(78, 24)
saveButton:SetPoint("LEFT", pasteButton, "RIGHT", 6, 0)
saveButton:SetText("Save Ad")

local sendButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
sendButton:SetSize(112, 24)
sendButton:SetPoint("BOTTOMRIGHT", -14, 10)
sendButton:SetText("Send to Trade")
sendButton:RegisterForClicks("LeftButtonUp")

local function setDestination(value)
    draftDestination = value or "TRADE"
    local label = core.destinationLabel(draftDestination)
    destination:SetText("To: " .. label)
    sendButton:SetText("Send to " .. label)
end
setDestination("TRADE")

destination:SetScript("OnClick", function(owner)
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        for _, value in ipairs(core.destinationOrder) do
            menu:CreateButton(core.destinationLabel(value), function() setDestination(value) end)
        end
        local channels = {GetChannelList()}
        for index = 1, #channels, 3 do
            local name = channels[index + 1]
            if name and not channels[index + 2] then
                local info = C_ChatInfo.GetChannelInfoFromIdentifier(name)
                if info and info.zoneChannelID ~= tradeZoneChannelID then
                    local value = "CHANNEL:" .. name
                    menu:CreateButton(name, function() setDestination(value) end)
                end
            end
        end
    end)
end)

local function submit(ad, message, recipient, saved)
    local chatType, target = core.resolve(ad.destination, recipient)
    if not chatType then return target end
    if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        return "Chat is unavailable right now. Try again later."
    end
    if saved then
        local now = GetTime()
        for index = #pendingSends, 1, -1 do
            if now - pendingSends[index].at > 30 then table.remove(pendingSends, index) end
        end
        pendingSends[#pendingSends + 1] = {ad = saved, message = message, kind = chatType, target = target, at = now}
    end
    C_ChatInfo.SendChatMessage(message, chatType, ad.languageID, target)
end

local function sendPost(ad, saved)
    local fields = core.fields(ad.message)
    if #fields > 0 or ad.destination == "WHISPER" then
        showTemplate(ad, fields, saved)
        return
    end
    return submit(ad, ad.message, nil, saved)
end

local function sendSavedAd(ad)
    local notice = "Post a message in Trade first."
    if ad == lastSent and ad then
        notice = submit(ad, ad.message)
    elseif ad then
        notice = sendPost(ad, ad)
    end
    if notice then DEFAULT_CHAT_FRAME:AddMessage("|cff65d8ffHoller Scholar|r " .. notice) end
end

resendButton:SetScript("OnClick", function()
    sendSavedAd(lastSent)
end)

sendButton:SetScript("OnClick", function()
    local message = normalizeAd(editBox:GetText())
    if message == "" then
        status:SetText("Enter a Trade message first.")
        editBox:SetFocus()
    else
        local ad = {message = message, languageID = draftLanguageID, destination = draftDestination}
        local errorMessage = sendPost(ad, selectedAd)
        if errorMessage then status:SetText(errorMessage) else editor:Hide() end
    end
end)

local function plainText(message)
    return message:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

local function adPreview(message)
    local preview = plainText(message)
    if #preview > 60 then
        local cut = 61
        while preview:byte(cut) >= 128 and preview:byte(cut) < 192 do
            cut = cut - 1
        end
        preview = preview:sub(1, cut - 1) .. "..."
    end
    return preview
end

local function adTitle(ad)
    return ad.name and ad.name ~= "" and ad.name or adPreview(ad.message)
end

local categories = {
    {name = "Guild", icon = "INV_BannerPVP_02"},
    {name = "Groups", icon = "Ability_DualWield"},
    {name = "Trade", icon = "INV_Pick_02"},
    {name = "Events", icon = "INV_Misc_Fish_02"},
    {name = "Replies", icon = "INV_Misc_Note_01"},
}
local categoryIndex = 3
local categoryButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
categoryButton:SetSize(125, 24)
categoryButton:SetPoint("TOPRIGHT", -18, -40)
categoryButton:SetText("Category: Trade")
local function setCategory(index)
    categoryIndex = index
    categoryButton:SetText("Category: " .. categories[index].name)
end
categoryButton:SetScript("OnClick", function(owner)
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        for index, category in ipairs(categories) do
            menu:CreateButton(category.name, function() setCategory(index) end)
        end
    end)
end)

local sidebarTitle = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
sidebarTitle:SetPoint("TOPLEFT", 20, -49)
sidebarTitle:SetText("Search posts")
local search = CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
search:SetPoint("TOPLEFT", 24, -66)
search:SetSize(181, 23)
search:SetAutoFocus(false)
editor:HookScript("OnHide", function() search:ClearFocus() end)

local newButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
newButton:SetSize(189, 25)
newButton:SetPoint("TOPLEFT", 19, -96)
newButton:SetText("New Post")

local sidebar = CreateFrame("ScrollFrame", nil, editor, "UIPanelScrollFrameTemplate")
sidebar:SetPoint("TOPLEFT", 16, -128)
sidebar:SetPoint("BOTTOMLEFT", 16, 16)
sidebar:SetWidth(188)

local list = CreateFrame("Frame", nil, sidebar)
list:SetSize(189, 1)
sidebar:SetScrollChild(list)

local emptyList = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
emptyList:SetPoint("TOPLEFT", 4, -8)
emptyList:SetText("Use Save Ad to add an ad.")

local updateButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
updateButton:SetSize(136, 24)
updateButton:SetPoint("TOPLEFT", 240, -40)
updateButton:SetText("Update Saved Ad")
updateButton:Disable()

local deleteButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
deleteButton:SetSize(136, 24)
deleteButton:SetPoint("LEFT", updateButton, "RIGHT", 6, 0)
deleteButton:SetText("Delete Saved Ad")
deleteButton:Disable()

local function selectAd(ad)
    selectedAd = ad
    updateButton:SetEnabled(ad ~= nil)
    deleteButton:SetEnabled(ad ~= nil)
end

local draftBase
local function draftData()
    return {
        name = normalizeAd(postName:GetText()), message = editBox:GetText(),
        languageID = draftLanguageID, category = categoryIndex, destination = draftDestination,
    }
end

storeDraft = function()
    if not draftBase then return end
    local draft = draftData()
    local changed = draft.message ~= draftBase.message or draft.name ~= draftBase.name
        or draft.category ~= draftBase.category or draft.destination ~= draftBase.destination
    local owner = selectedAd or TradeReplayDB
    owner.draft = changed and draft or nil
end

local function loadDraft(ad, fallback, recovered)
    selectAd(ad)
    local stored = ad or fallback or {}
    draftBase = {
        name = stored.name or "", message = stored.message or "",
        category = stored.category or 3, destination = stored.destination or "TRADE",
    }
    local draft = recovered or draftBase
    draftLanguageID = recovered and recovered.languageID or stored.languageID
    setCategory(draft.category)
    setDestination(draft.destination)
    postName:SetText(draft.name)
    editBox:SetText(draft.message)
    editBox:SetCursorPosition(#draft.message)
end

local function openEditor(ad)
    if ad or not editor:IsShown() then
        if editor:IsShown() then storeDraft() end
        local recovered = (ad or TradeReplayDB).draft
        loadDraft(ad, lastSent, recovered)
        editor:Show()
        status:SetText(recovered and "Draft restored." or "")
    end
    editBox:SetFocus()
end

local rows = {}
local rowHeight = 36

local function refreshSavedAds()
    local ads = TradeReplayDB.savedAds
    local query = string.lower(search:GetText() or "")
    local filtered = {}
    for _, ad in ipairs(ads) do
        if query == "" or string.lower(adTitle(ad) .. " " .. plainText(ad.message)):find(query, 1, true) then
            table.insert(filtered, ad)
        end
    end
    for index, ad in ipairs(filtered) do
        local row = rows[index]
        if not row then
            row = CreateFrame("Button", nil, list)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
            row:SetSize(189, rowHeight - 2)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.selection = row:CreateTexture(nil, "BACKGROUND")
            row.selection:SetAllPoints()
            row.caption = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.caption:SetPoint("TOPLEFT", 5, -3)
            row.caption:SetPoint("BOTTOMRIGHT", -5, 3)
            row.caption:SetJustifyH("LEFT")
            row.caption:SetMaxLines(2)
            row:SetScript("OnClick", function(self)
                if selectedAd ~= self.ad then
                    openEditor(self.ad)
                    refreshSavedAds()
                end
            end)
            row:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(self.ad.message, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            rows[index] = row
        end
        row.ad = ad
        row.caption:SetText(adTitle(ad))
        local accent = palettes[paletteName].accent
        row.selection:SetColorTexture(accent[1], accent[2], accent[3], 0.30)
        row.selection:SetShown(ad == selectedAd)
        row:Show()
    end
    for index = #filtered + 1, #rows do
        rows[index]:Hide()
    end
    emptyList:SetText(#ads == 0 and "Use Save Ad to add a post." or "No matching posts.")
    emptyList:SetShown(#filtered == 0)
    list:SetHeight(math.max(1, #filtered * rowHeight))
    sidebar:SetVerticalScroll(math.min(sidebar:GetVerticalScroll(), sidebar:GetVerticalScrollRange()))
end

search:SetScript("OnTextChanged", function()
    if TradeReplayDB and TradeReplayDB.savedAds then
        refreshSavedAds()
        sidebar:SetVerticalScroll(0)
    end
end)
search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
postName:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

newButton:SetScript("OnClick", function()
    storeDraft()
    loadDraft(nil)
    status:SetText("")
    refreshSavedAds()
    postName:SetFocus()
end)

editor:HookScript("OnShow", function()
    refreshSavedAds()
    sidebar:SetVerticalScroll(0)
end)

saveButton:SetScript("OnClick", function()
    local ad = draftData()
    local message = normalizeAd(ad.message)
    if message == "" then
        status:SetText("Enter a message to save.")
        return
    end
    local ads = TradeReplayDB.savedAds
    for _, saved in ipairs(ads) do
        if saved.message == message and (saved.name or "") == ad.name
            and (saved.destination or "TRADE") == ad.destination then
            status:SetText("This ad is already saved.")
            return
        end
    end
    ad.message = message
    table.insert(ads, ad)
    if not selectedAd then TradeReplayDB.draft = nil end
    loadDraft(ad)
    status:SetText("Ad saved.")
    search:SetText("")
    refreshSavedAds()
    sidebar:SetVerticalScroll(sidebar:GetVerticalScrollRange())
end)

updateButton:SetScript("OnClick", function()
    local draft = draftData()
    local message = normalizeAd(draft.message)
    if message == "" then
        status:SetText("Enter a message to save.")
        return
    end
    for _, ad in ipairs(TradeReplayDB.savedAds) do
        if ad ~= selectedAd and ad.message == message and (ad.name or "") == draft.name
            and (ad.destination or "TRADE") == draft.destination then
            status:SetText("This ad is already saved.")
            return
        end
    end
    selectedAd.message = message
    selectedAd.name = draft.name
    selectedAd.category = draft.category
    selectedAd.destination = draft.destination
    selectedAd.draft = nil
    loadDraft(selectedAd)
    refreshSavedAds()
    status:SetText("Saved ad updated.")
end)

deleteButton:SetScript("OnClick", function()
    local ads = TradeReplayDB.savedAds
    for index, ad in ipairs(ads) do
        if ad == selectedAd then
            local text = draftData()
            table.remove(ads, index)
            loadDraft(nil, nil, text)
            refreshSavedAds()
            status:SetText("Saved ad deleted. Its text is still in the editor.")
            return
        end
    end
end)

local duplicateButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
duplicateButton:SetSize(76, 24)
duplicateButton:SetPoint("LEFT", deleteButton, "RIGHT", 5, 0)
duplicateButton:SetText("Duplicate")
duplicateButton:SetScript("OnClick", function()
    storeDraft()
    local draft = draftData()
    if normalizeAd(draft.message) == "" then status:SetText("Enter a message first."); return end
    draft.name = (draft.name ~= "" and draft.name or "Post") .. " copy"
    loadDraft(nil, nil, draft)
    refreshSavedAds()
    status:SetText("Copy ready. Use Save Ad to add it to the library.")
end)

local function showSavedAds(owner)
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        menu:CreateTitle("Holler Scholar")
        menu:CreateButton("Edit Trade", function() openEditor() end)
        if lastSent then
            menu:CreateButton("Send Again", function() sendSavedAd(lastSent) end)
        end
        menu:CreateDivider()

        local ads = TradeReplayDB.savedAds
        if #ads == 0 then
            menu:CreateTitle("Use Save Ad in the editor to add an ad.")
            return
        end

        menu:CreateTitle("Send a Saved Ad")
        if #ads > 12 then menu:SetScrollMode(360) end
        for index, ad in ipairs(ads) do
            local action = (#core.fields(ad.message) > 0 or ad.destination == "WHISPER") and "Fill for " or "Send to "
            local titleText = action .. core.destinationLabel(ad.destination) .. " · " .. index .. ". " .. adTitle(ad)
            menu:CreateButton(titleText, function() sendSavedAd(ad) end)
        end
    end)
end

local beveledBackdrop = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 10,
    insets = {left = 3, right = 3, top = 3, bottom = 3},
}

local function blend(base, secondary, amount, alpha)
    return {
        base[1] + (secondary[1] - base[1]) * amount,
        base[2] + (secondary[2] - base[2]) * amount,
        base[3] + (secondary[3] - base[3]) * amount,
        alpha or 1,
    }
end

local function setGradient(fill, bottom, top)
    local preset = palettes[paletteName]
    local low = math.min(1, math.max(bottom[1], bottom[2], bottom[3]) * 2)
    local high = math.min(1, math.max(top[1], top[2], top[3]) * 2.65)
    bottom = blend(preset.surface, preset.secondary, low, bottom[4])
    top = blend(preset.surface, preset.secondary, high, top[4])
    if preset.flat then bottom = top end
    if CreateColor then
        fill:SetColorTexture(1, 1, 1, 1)
        fill:SetGradient("VERTICAL", CreateColor(unpack(bottom)), CreateColor(unpack(top)))
    else
        fill:SetColorTexture(unpack(bottom))
    end
end

local themedFills = {}
local function gradient(parent, layer, bottom, top)
    local fill = parent:CreateTexture(nil, layer)
    fill:SetDrawLayer(layer, -2)
    fill:SetPoint("TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMRIGHT", -3, 3)
    setGradient(fill, bottom, top)
    themedFills[fill] = {bottom, top}
    return fill
end

local function dispatchButton(parent, text, width, action)
    local control = CreateFrame("Button", nil, parent, "BackdropTemplate")
    control:SetSize(width, 24)
    control:SetBackdrop(beveledBackdrop)
    control:SetBackdropColor(0.31, 0.19, 0.12, 1)
    control:SetBackdropBorderColor(0.68, 0.42, 0.25, 1)
    control.fill = gradient(control, "ARTWORK", {0.20, 0.105, 0.065, 1}, {0.41, 0.25, 0.15, 1})
    local caption = control:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    control.caption = caption
    caption:SetPoint("CENTER")
    control:SetFontString(caption)
    control:SetText(text)
    control:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
    control:SetScript("OnClick", action)
    return control
end

local function dialog(name, caption, height)
    local panel = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    panel:SetSize(520, height)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:SetBackdrop(beveledBackdrop)
    panel:SetBackdropColor(0.065, 0.09, 0.095, 1)
    panel:SetBackdropBorderColor(0.65, 0.43, 0.29, 1)
    local heading = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOP", 0, -12)
    heading:SetText(caption)
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function() panel:Hide() end)
    panel:Hide()
    tinsert(UISpecialFrames, name)
    return panel
end

local fillDialog = dialog("HollerScholarFill", "Fill and Send", 354)
local fieldsScroll = CreateFrame("ScrollFrame", nil, fillDialog, "UIPanelScrollFrameTemplate")
fieldsScroll:SetPoint("TOPLEFT", 18, -36)
fieldsScroll:SetPoint("BOTTOMRIGHT", -33, 135)
local fieldList = CreateFrame("Frame", nil, fieldsScroll)
fieldList:SetSize(455, 1)
fieldsScroll:SetScrollChild(fieldList)
local fillPreview = fillDialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
fillPreview:SetPoint("TOPLEFT", 18, -226)
fillPreview:SetPoint("BOTTOMRIGHT", -18, 63)
fillPreview:SetJustifyH("LEFT")
fillPreview:SetJustifyV("TOP")
fillPreview:SetMaxLines(4)
local fillStatus = fillDialog:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
fillStatus:SetPoint("BOTTOMLEFT", 18, 43)
local fieldsInputs, currentFields = {}, {}
local filling, fillingSaved
local function readFields()
    local values, recipient = {}, nil
    for index, field in ipairs(currentFields) do
        local text = fieldsInputs[index].input:GetText()
        if field.recipient then recipient = normalizeAd(text) else values[field.name] = text end
    end
    return values, recipient
end
local function refreshTemplatePreview()
    if not filling then return end
    local values = readFields()
    fillPreview:SetText((core.render(filling.message, values)))
    fillStatus:SetText("")
end
local fillSend = dispatchButton(fillDialog, "Send", 150, function()
    local values, recipient = readFields()
    local message, missing = core.render(filling.message, values)
    if missing then fillStatus:SetText("Fill in " .. missing .. " first."); return end
    local problem = submit(filling, message, recipient, fillingSaved)
    if problem then fillStatus:SetText(problem) else fillDialog:Hide() end
end)
fillSend:SetPoint("BOTTOMRIGHT", -16, 12)

showTemplate = function(ad, fields, saved)
    filling, currentFields = nil, {}
    if ad.destination == "WHISPER" then
        currentFields[1] = {name = "Recipient", recipient = true}
    end
    for _, field in ipairs(fields) do currentFields[#currentFields + 1] = {name = field} end
    for index, field in ipairs(currentFields) do
        if not fieldsInputs[index] then
            local row = CreateFrame("Frame", nil, fieldList)
            row:SetSize(450, 32)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * 34)
            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.label:SetPoint("LEFT", 3, 0)
            row.label:SetWidth(125)
            row.label:SetJustifyH("LEFT")
            row.input = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
            row.input:SetPoint("RIGHT", -6, 0)
            row.input:SetSize(307, 23)
            row.input:SetAutoFocus(false)
            row.input:SetScript("OnTextChanged", refreshTemplatePreview)
            fieldsInputs[index] = row
        end
        local row = fieldsInputs[index]
        row.label:SetText(field.name)
        row.input:SetText("")
        row:Show()
    end
    for index = #currentFields + 1, #fieldsInputs do fieldsInputs[index]:Hide() end
    fieldList:SetHeight(math.max(1, #currentFields * 34))
    fieldsScroll:SetVerticalScroll(0)
    filling, fillingSaved = ad, saved
    fillSend:SetText("Send to " .. core.destinationLabel(ad.destination))
    refreshTemplatePreview()
    fillDialog:Show()
    fieldsInputs[1].input:SetFocus()
end

local shareDialog = dialog("HollerScholarSharing", "Share Templates", 208)
local shareText = CreateFrame("EditBox", nil, shareDialog, "InputBoxTemplate")
shareText:SetPoint("TOPLEFT", 22, -43)
shareText:SetPoint("TOPRIGHT", -22, -43)
shareText:SetHeight(24)
shareText:SetAutoFocus(false)
shareText:SetMaxLetters(0)
shareText:SetMaxBytes(0)
local sharePreview = shareDialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
sharePreview:SetPoint("TOPLEFT", 20, -78)
sharePreview:SetPoint("BOTTOMRIGHT", -20, 52)
sharePreview:SetJustifyH("LEFT")
sharePreview:SetJustifyV("TOP")
sharePreview:SetMaxLines(5)
local imported
local saveImport
saveImport = dispatchButton(shareDialog, "Save Template", 120, function()
    local ad = imported
    if not ad then return end
    for _, saved in ipairs(TradeReplayDB.savedAds) do
        if core.export(saved) == core.export(ad) then sharePreview:SetText("This template is already saved."); return end
    end
    table.insert(TradeReplayDB.savedAds, ad)
    imported = nil
    saveImport:Disable()
    sharePreview:SetText("Template saved.")
    refreshBoard()
end)
saveImport:SetPoint("BOTTOMRIGHT", -16, 12)
saveImport:Disable()
shareText:SetScript("OnTextChanged", function()
    imported = nil
    saveImport:Disable()
end)
local inspectImport = dispatchButton(shareDialog, "Preview Import", 112, function()
    imported = core.import(shareText:GetText())
    saveImport:SetEnabled(imported ~= nil)
    if not imported then sharePreview:SetText("This template is invalid or uses an unsupported version."); return end
    sharePreview:SetText(adTitle(imported) .. " · To: " .. core.destinationLabel(imported.destination) .. "\n" .. imported.message)
end)
inspectImport:SetPoint("RIGHT", saveImport, "LEFT", -8, 0)

local board = CreateFrame("Frame", "HollerScholarDispatchBoard", UIParent, "BackdropTemplate")
board:SetSize(676, 422)
board:SetPoint("CENTER")
board:SetFrameStrata("DIALOG")
board:SetClampedToScreen(true)
board:EnableMouse(true)
board:SetMovable(true)
board:RegisterForDrag("LeftButton")
board:SetScript("OnDragStart", board.StartMoving)
board:SetScript("OnDragStop", board.StopMovingOrSizing)
board:SetBackdrop(beveledBackdrop)
board:SetBackdropColor(0.055, 0.082, 0.093, 1)
board:SetBackdropBorderColor(0.65, 0.43, 0.29, 1)
gradient(board, "BORDER", {0.028, 0.045, 0.055, 1}, {0.083, 0.115, 0.13, 1})
local innerFrame = board:CreateTexture(nil, "BORDER")
innerFrame:SetPoint("TOPLEFT", 5, -41)
innerFrame:SetPoint("BOTTOMRIGHT", -5, 5)
innerFrame:SetColorTexture(0.012, 0.025, 0.033, 0.94)
board:Hide()
tinsert(UISpecialFrames, "HollerScholarDispatchBoard")

local quill = board:CreateTexture(nil, "ARTWORK")
quill:SetSize(27, 27)
quill:SetPoint("TOPLEFT", 13, -7)
quill:SetTexture("Interface\\Icons\\INV_Inscription_Tradeskill01")
quill:SetTexCoord(0.08, 0.92, 0.08, 0.92)
quill:SetVertexColor(0.91, 0.67, 0.42)

local boardTitle = board:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
boardTitle:SetPoint("LEFT", quill, "RIGHT", 8, 0)
boardTitle:SetFont("Fonts\\FRIZQT__.TTF", 22, "OUTLINE")
boardTitle:SetTextColor(0.97, 0.90, 0.78)
boardTitle:SetText("Holler Scholar")

local dispatchAd
local manage = dispatchButton(board, "Manage Posts", 137, function()
    board:Hide()
    openEditor(dispatchAd)
end)
manage:SetPoint("TOPRIGHT", -52, -12)
local boardClose = dispatchButton(board, "X", 25, function() board:Hide() end)
boardClose:SetPoint("LEFT", manage, "RIGHT", 9, 0)
local settings
local settingsButton = dispatchButton(board, "Settings", 74, function() settings:Show() end)
settingsButton:SetPoint("RIGHT", manage, "LEFT", -6, 0)
local shareButton = dispatchButton(board, "Share", 68, function()
    imported = nil
    saveImport:Disable()
    shareText:SetText(dispatchAd and core.export(dispatchAd) or "")
    sharePreview:SetText(dispatchAd and "Copy this code to share the selected post, or paste a code to import."
        or "Paste a template code to import.")
    shareDialog:Show()
    shareText:SetFocus()
    shareText:HighlightText()
end)
shareButton:SetPoint("RIGHT", settingsButton, "LEFT", -6, 0)

local feed = CreateFrame("ScrollFrame", "HollerScholarDispatchFeed", board)
feed:SetPoint("TOPLEFT", 16, -87)
feed:SetPoint("BOTTOMRIGHT", -32, 118)
feed:EnableMouseWheel(true)
feed:SetScript("OnMouseWheel", function(self, delta)
    self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScroll() - delta * 67, self:GetVerticalScrollRange())))
end)
local cards = CreateFrame("Frame", nil, feed)
cards:SetSize(628, 1)
feed:SetScrollChild(cards)
local boardEmpty = cards:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
boardEmpty:SetPoint("TOPLEFT", 12, -14)

local drawer = CreateFrame("Frame", nil, board, "BackdropTemplate")
drawer:SetPoint("BOTTOMLEFT", 14, 13)
drawer:SetPoint("BOTTOMRIGHT", -14, 13)
drawer:SetHeight(92)
drawer:SetBackdrop(beveledBackdrop)
drawer:SetBackdropColor(0.085, 0.15, 0.17, 1)
drawer:SetBackdropBorderColor(0.57, 0.37, 0.23, 1)
gradient(drawer, "ARTWORK", {0.065, 0.10, 0.12, 1}, {0.105, 0.21, 0.24, 1})
local drawerNotch = drawer:CreateTexture(nil, "ARTWORK", nil, -1)
drawerNotch:SetSize(9, 9)
drawerNotch:SetPoint("CENTER", drawer, "TOP", 0, 0)
drawerNotch:SetColorTexture(0.65, 0.43, 0.29, 1)
drawerNotch:SetRotation(math.pi / 4)
local notchFill = drawer:CreateTexture(nil, "ARTWORK")
notchFill:SetSize(8, 8)
notchFill:SetPoint("CENTER", drawerNotch, "CENTER", 0, -1)
notchFill:SetColorTexture(0.105, 0.21, 0.24, 1)
notchFill:SetRotation(math.pi / 4)
local drawerRule = drawer:CreateTexture(nil, "ARTWORK")
drawerRule:SetPoint("TOPLEFT", 12, -35)
drawerRule:SetPoint("TOPRIGHT", -12, -35)
drawerRule:SetHeight(1)
drawerRule:SetColorTexture(0.33, 0.49, 0.5, 0.7)
local drawerTitle = drawer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
drawerTitle:SetPoint("TOPLEFT", 42, -11)
drawerTitle:SetTextColor(0.97, 0.90, 0.78)
drawerTitle:SetPoint("RIGHT", -14, 0)
drawerTitle:SetJustifyH("LEFT")
drawerTitle:SetMaxLines(1)
local drawerIcon = drawer:CreateTexture(nil, "ARTWORK")
drawerIcon:SetSize(23, 23)
drawerIcon:SetPoint("TOPLEFT", 12, -8)
drawerIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
drawerIcon:SetDesaturated(true)
drawerIcon:SetVertexColor(0.68, 0.88, 0.85)
local drawerText = drawer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
drawerText:SetPoint("TOPLEFT", 12, -43)
drawerText:SetPoint("BOTTOMRIGHT", -236, 12)
drawerText:SetJustifyH("LEFT")
drawerText:SetJustifyV("TOP")
drawerText:SetMaxLines(3)
local drawerSend = dispatchButton(drawer, "Send to Trade", 108, function()
    if dispatchAd then sendSavedAd(dispatchAd) end
end)
drawerSend:SetPoint("BOTTOMRIGHT", -12, 12)

local activeCategory = 3
local tiles = {}
local tabs = {}
local pinButton
local inactiveTabBottom, inactiveTabTop = {0.035, 0.07, 0.09, 1}, {0.10, 0.16, 0.20, 1}
local activeTabBottom, activeTabTop = {0.06, 0.16, 0.18, 1}, {0.15, 0.31, 0.33, 1}
local idleCardBottom, idleCardTop = {0.045, 0.09, 0.11, 1}, {0.10, 0.17, 0.20, 1}
local selectedCardBottom, selectedCardTop = {0.07, 0.17, 0.20, 1}, {0.14, 0.31, 0.34, 1}
refreshBoard = function()
    local visible = {}
    for _, ad in ipairs(TradeReplayDB.savedAds) do
        if (activeCategory == 0 and ad.pinned) or (ad.category or 3) == activeCategory then
            table.insert(visible, ad)
        end
    end
    local selectionVisible = false
    for _, ad in ipairs(visible) do
        if ad == dispatchAd then selectionVisible = true end
    end
    if not selectionVisible then dispatchAd = visible[1] end
    for index, tab in pairs(tabs) do
        local active = index == activeCategory
        setGradient(tab.fill, active and activeTabBottom or inactiveTabBottom, active and activeTabTop or inactiveTabTop)
        local accent = palettes[paletteName].accent
        tab:SetBackdropBorderColor(accent[1], accent[2], accent[3], active and 1 or 0.37)
    end
    drawer:SetShown(dispatchAd ~= nil)
    if dispatchAd then
        drawerIcon:SetTexture("Interface\\Icons\\" .. categories[dispatchAd.category or 3].icon)
        drawerTitle:SetText(adTitle(dispatchAd))
        drawerText:SetText(dispatchAd.message)
        pinButton:SetText(dispatchAd.pinned and "Unpin Post" or "Pin Post")
        drawerSend:SetText((#core.fields(dispatchAd.message) > 0 or dispatchAd.destination == "WHISPER")
            and "Fill & Send" or ("Send to " .. core.destinationLabel(dispatchAd.destination)))
    end
    boardEmpty:SetShown(#visible == 0)
    boardEmpty:SetText(activeCategory == 0 and "Pin a post from any category." or "No saved posts in this category.")
    local rowCount = math.max(1, math.ceil(#visible / 2))
    board:SetHeight(197 + math.min(3, rowCount) * 67)
    for index, ad in ipairs(visible) do
        local tile = tiles[index]
        if not tile then
            tile = CreateFrame("Button", nil, cards, "BackdropTemplate")
            tile:SetSize(307, 59)
            tile:SetPoint("TOPLEFT", ((index - 1) % 2) * 320, -math.floor((index - 1) / 2) * 67)
            tile:SetBackdrop(beveledBackdrop)
            tile.fill = gradient(tile, "ARTWORK", idleCardBottom, idleCardTop)
            tile.icon = tile:CreateTexture(nil, "ARTWORK")
            tile.icon:SetSize(33, 33)
            tile.icon:SetPoint("LEFT", 12, 0)
            tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            tile.icon:SetDesaturated(true)
            tile.icon:SetVertexColor(0.67, 0.86, 0.83)
            local rule = tile:CreateTexture(nil, "ARTWORK")
            rule:SetPoint("TOPLEFT", 55, -8)
            rule:SetPoint("BOTTOMLEFT", 55, 8)
            rule:SetWidth(1)
            rule:SetColorTexture(0.40, 0.59, 0.61, 0.6)
            tile.title = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            tile.title:SetPoint("TOPLEFT", 64, -10)
            tile.title:SetWidth(125)
            tile.title:SetJustifyH("LEFT")
            tile.title:SetMaxLines(1)
            local channel = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            tile.channel = channel
            channel:SetPoint("BOTTOMLEFT", 64, 10)
            channel:SetTextColor(0.69, 0.81, 0.80)
            local send = dispatchButton(tile, "", 103, function() sendSavedAd(tile.ad) end)
            send:SetPoint("RIGHT", -10, 0)
            tile.send = send
            tile:SetScript("OnClick", function(self)
                dispatchAd = self.ad
                refreshBoard()
            end)
            tile:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(self.ad.message, 1, 1, 1, true)
                if self.ad.lastSentAt then
                    GameTooltip:AddLine("Last sent " .. date("%b %d, %H:%M", self.ad.lastSentAt), 0.8, 0.8, 0.8)
                end
                GameTooltip:Show()
            end)
            tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
            tiles[index] = tile
        end
        tile.ad = ad
        tile.icon:SetTexture("Interface\\Icons\\" .. categories[ad.category or 3].icon)
        tile.title:SetText((ad.pinned and "* " or "") .. adTitle(ad))
        local destinationLabel = core.destinationLabel(ad.destination)
        tile.channel:SetText("To: " .. destinationLabel)
        tile.send:SetText((#core.fields(ad.message) > 0 or ad.destination == "WHISPER") and "Fill & Send" or ("Send to " .. destinationLabel))
        local selected = ad == dispatchAd
        setGradient(tile.fill, selected and selectedCardBottom or idleCardBottom, selected and selectedCardTop or idleCardTop)
        local accent = palettes[paletteName].accent
        tile:SetBackdropBorderColor(accent[1], accent[2], accent[3], selected and 1 or 0.44)
        tile:Show()
    end
    for index = #visible + 1, #tiles do tiles[index]:Hide() end
    cards:SetHeight(math.max(1, math.ceil(#visible / 2) * 67))
    feed:SetVerticalScroll(math.min(feed:GetVerticalScroll(), feed:GetVerticalScrollRange()))
end

pinButton = dispatchButton(drawer, "Pin Post", 93, function()
    if dispatchAd then
        dispatchAd.pinned = not dispatchAd.pinned or nil
        refreshBoard()
    end
end)
pinButton:SetPoint("RIGHT", drawerSend, "LEFT", -8, 0)
for index = 0, #categories do
    local tab = dispatchButton(board, index == 0 and "Pinned" or categories[index].name, 105, function()
        activeCategory = index
        refreshBoard()
        feed:SetVerticalScroll(0)
    end)
    tab:SetPoint("TOPLEFT", 16 + index * 107, -49)
    tabs[index] = tab
end

local paletteStatus
local paletteOptions = {}
local function applyPalette(value)
    paletteName = palettes[value] and value or "teal"
    TradeReplayDB.palette = paletteName
    local preset = palettes[paletteName]
    local accent = preset.accent
    local panel, secondary = preset.surface, preset.secondary
    for _, frame in ipairs({editor, settings, fillDialog, shareDialog, board, drawer}) do
        frame:SetBackdropColor(panel[1], panel[2], panel[3], 1)
        frame:SetBackdropBorderColor(accent[1], accent[2], accent[3], 0.8)
    end
    innerFrame:SetColorTexture(panel[1], panel[2], panel[3], 1)
    sidebarBackground:SetColorTexture(unpack(blend(panel, secondary, 0.56)))
    divider:SetColorTexture(accent[1], accent[2], accent[3], 0.5)
    drawerRule:SetColorTexture(unpack(blend(secondary, accent, 0.35, 0.7)))
    drawerNotch:SetColorTexture(accent[1], accent[2], accent[3], 0.8)
    notchFill:SetColorTexture(unpack(blend(panel, secondary, 0.64)))
    for _, row in ipairs(rows) do
        row.selection:SetColorTexture(accent[1], accent[2], accent[3], 0.30)
    end
    for fill, colors in pairs(themedFills) do setGradient(fill, colors[1], colors[2]) end
    for id, option in pairs(paletteOptions) do
        local r, g, b = unpack(palettes[id].accent)
        option:SetBackdropBorderColor(r, g, b, id == paletteName and 1 or 0.36)
    end
    paletteStatus:SetText(preset.name)
    if board:IsShown() then refreshBoard() end
end
settings = dialog("HollerScholarSettings", "Settings", 392)
local paletteTitle = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
paletteTitle:SetPoint("TOPLEFT", 18, -36)
paletteTitle:SetText("Color palette")
paletteStatus = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
paletteStatus:SetPoint("LEFT", paletteTitle, "RIGHT", 14, 0)
local groupTop = 64
for _, group in ipairs(core.paletteGroups) do
    local heading = settings:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 18, -groupTop)
    heading:SetText(group.name)
    for index, id in ipairs(group.ids) do
        local preset = palettes[id]
        local option = dispatchButton(settings, preset.name, 152, function() applyPalette(id) end)
        option:SetPoint("TOPLEFT", 18 + ((index - 1) % 3) * 164, -(groupTop + 18 + math.floor((index - 1) / 3) * 29))
        option.caption:ClearAllPoints()
        option.caption:SetPoint("LEFT", 48, 0)
        for swatchIndex, color in ipairs({preset.surface, preset.secondary, preset.accent}) do
            local outline = option:CreateTexture(nil, "OVERLAY")
            outline:SetSize(10, 12)
            outline:SetPoint("LEFT", 9 + (swatchIndex - 1) * 12, 0)
            outline:SetColorTexture(0.75, 0.75, 0.75, 0.6)
            local swatch = option:CreateTexture(nil, "OVERLAY", nil, 1)
            swatch:SetPoint("TOPLEFT", outline, "TOPLEFT", 1, -1)
            swatch:SetPoint("BOTTOMRIGHT", outline, "BOTTOMRIGHT", -1, 1)
            swatch:SetColorTexture(color[1], color[2], color[3], 1)
        end
        paletteOptions[id] = option
    end
    groupTop = groupTop + 28 + math.ceil(#group.ids / 3) * 29
end
local resetPalette = dispatchButton(settings, "Reset palette", 112, function() applyPalette("teal") end)
resetPalette:SetPoint("BOTTOMRIGHT", -18, 13)

local minimapButton = CreateFrame("Button", "TradeReplayMinimapButton", Minimap)
minimapButton:SetSize(30, 30)
minimapButton:SetFrameStrata("MEDIUM")
minimapButton:SetFrameLevel(Minimap:GetFrameLevel() + 5)
minimapButton:SetPoint("CENTER", Minimap, "CENTER", -56, -56)
local icon = minimapButton:CreateTexture(nil, "ARTWORK")
icon:SetSize(18, 18)
icon:SetPoint("CENTER")
icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
local border = minimapButton:CreateTexture(nil, "OVERLAY")
border:SetSize(52, 52)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
minimapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
minimapButton:SetScript("OnClick", function(self, mouseButton)
    if mouseButton == "RightButton" then
        showSavedAds(self)
    else
        editor:Hide()
        refreshBoard()
        board:Show()
    end
end)
minimapButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Holler Scholar")
    GameTooltip:AddLine("Left-click to open the Dispatch Board.", 1, 1, 1)
    GameTooltip:AddLine("Right-click to send a saved ad.", 1, 1, 1)
    GameTooltip:Show()
end)
minimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

SLASH_TRADEREPLAY1 = "/tradereplay"
SlashCmdList.TRADEREPLAY = function()
    resendButton:SetShown(not resendButton:IsShown())
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
local sendEvents = {
    CHAT_MSG_CHANNEL = "CHANNEL", CHAT_MSG_GUILD = "GUILD",
    CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY",
    CHAT_MSG_RAID = "RAID", CHAT_MSG_RAID_LEADER = "RAID",
    CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT", CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
    CHAT_MSG_WHISPER_INFORM = "WHISPER",
}
events:SetScript("OnEvent", function(self, event, message, sender, _, _, _, _, zoneChannelID, channelIndex, _, languageID, _, guid)
    if event == "ADDON_LOADED" then
        if message == addonName then
            TradeReplayDB = TradeReplayDB or {}
            if not TradeReplayDB.savedAds then
                TradeReplayDB.savedAds = {}
                if TradeReplayDB.copiedAd then
                    local message = normalizeAd(TradeReplayDB.copiedAd)
                    if message ~= "" then
                        TradeReplayDB.savedAds[1] = {message = message}
                    end
                end
            end
            lastSent = TradeReplayDB.lastSent
            applyPalette(TradeReplayDB.palette)
            self:UnregisterEvent("ADDON_LOADED")
            for eventName in pairs(sendEvents) do self:RegisterEvent(eventName) end
            self:RegisterEvent("PLAYER_LOGOUT")
        end
        return
    end
    if event == "PLAYER_LOGOUT" then
        if editor:IsShown() then storeDraft() end
        return
    end

    if issecretvalue and (issecretvalue(guid) or issecretvalue(message) or issecretvalue(sender)) then
        return
    end
    if not message or message == "" then return end
    local kind = sendEvents[event]
    local ownMessage = guid and guid == UnitGUID("player")
    if not ownMessage and kind ~= "WHISPER" then return end
    if kind == "CHANNEL" and zoneChannelID == tradeZoneChannelID then
        lastSent = { message = message, languageID = languageID ~= 0 and languageID or nil }
        TradeReplayDB.lastSent = lastSent
    end
    local now = GetTime()
    local target = kind == "CHANNEL" and channelIndex or (kind == "WHISPER" and sender or nil)
    local function targetMatches(expected)
        if target == expected then return true end
        return kind == "WHISPER" and type(target) == "string" and expected
            and (target:lower() == expected:lower() or (target:match("^[^-]+") or ""):lower() == expected:lower())
    end
    local index = 1
    while index <= #pendingSends do
        local pending = pendingSends[index]
        if now - pending.at > 30 then
            table.remove(pendingSends, index)
        elseif pending.kind == kind and pending.message == message and targetMatches(pending.target) then
            pending.ad.lastSentAt = GetServerTime()
            table.remove(pendingSends, index)
            break
        else
            index = index + 1
        end
    end
end)
