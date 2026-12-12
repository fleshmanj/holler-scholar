local addonName = ...
local tradeZoneChannelID = 2
local lastSent
local draftLanguageID
local selectedAd

local resendButton = CreateFrame("Button", "TradeReplayResendButton", UIParent, "UIPanelButtonTemplate")
resendButton:SetSize(104, 22)
resendButton:SetPoint("TOPLEFT", ChatFrame1, "TOPRIGHT", 8, 0)
resendButton:SetText("Send Again")
resendButton:RegisterForClicks("LeftButtonUp")

resendButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Send Again")
    GameTooltip:AddLine(lastSent and lastSent.message or "Post a message in Trade first.", 1, 1, 1, true)
    GameTooltip:Show()
end)
resendButton:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

local editor = CreateFrame("Frame", "TradeReplayEditor", UIParent, "BasicFrameTemplateWithInset")
editor:SetSize(718, 300)
editor:SetPoint("CENTER")
editor:SetFrameStrata("DIALOG")
editor:SetClampedToScreen(true)
editor:EnableMouse(true)
editor:SetMovable(true)
editor:RegisterForDrag("LeftButton")
editor:SetScript("OnDragStart", editor.StartMoving)
editor:SetScript("OnDragStop", editor.StopMovingOrSizing)
editor.TitleText:SetText("Holler Scholar")
editor:Hide()
tinsert(UISpecialFrames, "TradeReplayEditor")

local label = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
label:SetPoint("TOPLEFT", 236, -66)
label:SetText("Trade message")

local input = CreateFrame("ScrollFrame", nil, editor, "InputScrollFrameTemplate")
local editBox = input.EditBox
-- The template sizes its edit box at load time, before this scroll frame is anchored.
input:HookScript("OnSizeChanged", function(_, width)
    editBox:SetWidth(math.max(1, width - 18))
end)
input:SetPoint("TOPLEFT", 236, -88)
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
    editBox:ClearFocus()
end)

local hint = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
hint:SetPoint("BOTTOMLEFT", 236, 53)
hint:SetText("Shift-click an item to link it. Use Copy Ad / Paste Ad to keep links.")

hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
    if link and editor:IsShown() and editBox:HasFocus() then
        editBox:Insert(link)
    end
end)

local status = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
status:SetPoint("BOTTOMLEFT", 236, 36)
status:SetWidth(460)
status:SetJustifyH("LEFT")

local professionButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
professionButton:SetSize(118, 24)
professionButton:SetPoint("BOTTOMLEFT", 232, 10)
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

local function normalizeAd(message)
    return message:gsub("[\r\n]+", " "):match("^%s*(.-)%s*$")
end

local saveButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
saveButton:SetSize(78, 24)
saveButton:SetPoint("LEFT", pasteButton, "RIGHT", 6, 0)
saveButton:SetText("Save Ad")

local sendButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
sendButton:SetSize(112, 24)
sendButton:SetPoint("BOTTOMRIGHT", -14, 10)
sendButton:SetText("Send to Trade")
sendButton:RegisterForClicks("LeftButtonUp")

local tradeUnavailable = "Trade is unavailable. Join Trade in a city and try again."

local function sendToTrade(message, languageID)
    local channels = { GetChannelList() }
    for index = 1, #channels, 3 do
        local channelID, name, disabled = channels[index], channels[index + 1], channels[index + 2]
        if not disabled then
            local info = C_ChatInfo.GetChannelInfoFromIdentifier(name)
            if info and info.zoneChannelID == tradeZoneChannelID and info.localID == channelID then
                C_ChatInfo.SendChatMessage(message, "CHANNEL", languageID, channelID)
                return true
            end
        end
    end
    return false
end

local function sendSavedAd(ad)
    local notice
    if not ad then
        notice = "Post a message in Trade first."
    elseif not sendToTrade(ad.message, ad.languageID) then
        notice = tradeUnavailable
    end
    if notice then
        DEFAULT_CHAT_FRAME:AddMessage("|cff65d8ffHoller Scholar|r " .. notice)
    end
end

resendButton:SetScript("OnClick", function()
    sendSavedAd(lastSent)
end)

sendButton:SetScript("OnClick", function()
    local message = normalizeAd(editBox:GetText())
    if message == "" then
        status:SetText("Enter a Trade message first.")
        editBox:SetFocus()
    elseif sendToTrade(message, draftLanguageID) then
        editor:Hide()
    else
        status:SetText(tradeUnavailable)
    end
end)

local function adPreview(message)
    local preview = message:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if #preview > 60 then
        local cut = 61
        while preview:byte(cut) >= 128 and preview:byte(cut) < 192 do
            cut = cut - 1
        end
        preview = preview:sub(1, cut - 1) .. "..."
    end
    return preview
end

local sidebarTitle = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
sidebarTitle:SetPoint("TOPLEFT", 18, -36)
sidebarTitle:SetText("Saved Ads")

local sidebar = CreateFrame("ScrollFrame", nil, editor, "UIPanelScrollFrameTemplate")
sidebar:SetPoint("TOPLEFT", 16, -57)
sidebar:SetPoint("BOTTOMLEFT", 16, 16)
sidebar:SetWidth(189)

local list = CreateFrame("Frame", nil, sidebar)
list:SetSize(189, 1)
sidebar:SetScrollChild(list)

local emptyList = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
emptyList:SetPoint("TOPLEFT", 4, -8)
emptyList:SetText("Use Save Ad to add an ad.")

local updateButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
updateButton:SetSize(136, 24)
updateButton:SetPoint("TOPLEFT", 232, -31)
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
    label:SetText(ad and ("Editing " .. adPreview(ad.message)) or "Trade message")
end

local function openEditor(ad)
    if ad or not editor:IsShown() then
        local draft = ad or lastSent
        selectAd(ad)
        draftLanguageID = draft and draft.languageID
        status:SetText("")
        editor:Show()
        editBox:SetText(draft and draft.message or "")
        editBox:SetCursorPosition(#editBox:GetText())
    end
    editBox:SetFocus()
end

local rows = {}
local rowHeight = 36

local function refreshSavedAds()
    local ads = TradeReplayDB.savedAds
    for index, ad in ipairs(ads) do
        local row = rows[index]
        if not row then
            row = CreateFrame("Button", nil, list)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
            row:SetSize(189, rowHeight - 2)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.selection = row:CreateTexture(nil, "BACKGROUND")
            row.selection:SetAllPoints()
            row.selection:SetColorTexture(0.27, 0.44, 0.60, 0.45)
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
        row.caption:SetText(index .. ". " .. adPreview(ad.message))
        row.selection:SetShown(ad == selectedAd)
        row:Show()
    end
    for index = #ads + 1, #rows do
        rows[index]:Hide()
    end
    emptyList:SetShown(#ads == 0)
    list:SetHeight(math.max(1, #ads * rowHeight))
    sidebar:SetVerticalScroll(math.min(sidebar:GetVerticalScroll(), sidebar:GetVerticalScrollRange()))
end

editor:HookScript("OnShow", function()
    refreshSavedAds()
    sidebar:SetVerticalScroll(0)
end)

saveButton:SetScript("OnClick", function()
    local message = normalizeAd(editBox:GetText())
    if message == "" then
        status:SetText("Enter a message to save.")
        return
    end
    local ads = TradeReplayDB.savedAds
    for _, ad in ipairs(ads) do
        if ad.message == message then
            status:SetText("This ad is already saved.")
            return
        end
    end
    local ad = {message = message, languageID = draftLanguageID}
    table.insert(ads, ad)
    selectAd(ad)
    status:SetText("Ad saved.")
    refreshSavedAds()
    sidebar:SetVerticalScroll(sidebar:GetVerticalScrollRange())
end)

updateButton:SetScript("OnClick", function()
    local message = normalizeAd(editBox:GetText())
    if message == "" then
        status:SetText("Enter a message to save.")
        return
    end
    for _, ad in ipairs(TradeReplayDB.savedAds) do
        if ad ~= selectedAd and ad.message == message then
            status:SetText("This ad is already saved.")
            return
        end
    end
    selectedAd.message = message
    selectAd(selectedAd)
    refreshSavedAds()
    status:SetText("Saved ad updated.")
end)

deleteButton:SetScript("OnClick", function()
    local ads = TradeReplayDB.savedAds
    for index, ad in ipairs(ads) do
        if ad == selectedAd then
            table.remove(ads, index)
            selectAd(nil)
            refreshSavedAds()
            status:SetText("Saved ad deleted. Its text is still in the editor.")
            return
        end
    end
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
            menu:CreateButton(index .. ". " .. adPreview(ad.message), function() sendSavedAd(ad) end)
        end
    end)
end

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
        openEditor()
    end
end)
minimapButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Holler Scholar")
    GameTooltip:AddLine("Left-click to open the editor.", 1, 1, 1)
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
events:SetScript("OnEvent", function(self, event, message, _, _, _, _, _, zoneChannelID, _, _, languageID, _, guid)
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
            self:UnregisterEvent("ADDON_LOADED")
            self:RegisterEvent("CHAT_MSG_CHANNEL")
        end
        return
    end

    if zoneChannelID ~= tradeZoneChannelID then
        return
    end
    if issecretvalue and (issecretvalue(guid) or issecretvalue(message)) then
        return
    end
    if guid and guid == UnitGUID("player") and message and message ~= "" then
        lastSent = { message = message, languageID = languageID ~= 0 and languageID or nil }
        TradeReplayDB.lastSent = lastSent
    end
end)
