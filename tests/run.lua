local function equal(actual, expected)
    assert(actual == expected, ("expected %s, got %s"):format(tostring(expected), tostring(actual)))
end

local function install(db)
    local state = {buttons = {}, named = {}, rows = {}, sends = {}, lines = {}}
    local env = setmetatable({
        SlashCmdList = {}, UISpecialFrames = {}, UIParent = {}, ChatFrame1 = {},
        TradeReplayDB = db, tinsert = table.insert, ChatFrameUtil = {},
        Minimap = {GetFrameLevel = function() return 3 end},
    }, {__index = _G})
    local widget = {}
    widget.__index = function(_, key)
        if widget[key] then return widget[key] end
        return function() end
    end
    local function frame(kind, name, parent, template)
        local w = setmetatable({shown = true, enabled = true, text = "", cursor = 0, width = 440, height = 1, scroll = 0}, widget)
        if name then state.named[name] = w end
        if template == "BasicFrameTemplateWithInset" then w.TitleText = frame() end
        if template == "InputScrollFrameTemplate" then
            w.EditBox, w.CharCount = frame(), frame()
            state.input, state.box = w, w.EditBox
        end
        if template == "UIPanelScrollFrameTemplate" then state.sidebar = w end
        if kind == "Button" then
            w.button = true
            if state.sidebar and parent == state.sidebar.child then table.insert(state.rows, w) end
        end
        if kind == "Frame" and not parent then state.events = w end
        return w
    end
    function widget:SetScript(key, handler) self[key] = handler end
    widget.HookScript = widget.SetScript
    function widget:SetText(text)
        self.text = text
        if self.button == true then state.buttons[text] = self end
    end
    function widget:GetText() return self.text end
    function widget:SetWidth(width) self.width = width end
    function widget:GetWidth() return self.width end
    function widget:SetHeight(height) self.height = height end
    function widget:SetScrollChild(child) self.child = child end
    function widget:GetVerticalScrollRange() return math.max(0, self.child.height - 200) end
    function widget:GetVerticalScroll() return self.scroll end
    function widget:SetVerticalScroll(scroll) self.scroll = scroll end
    function widget:SetFocus() self.focus = true end
    function widget:ClearFocus() self.focus = false end
    function widget:HasFocus() return self.focus == true end
    function widget:SetCursorPosition(cursor) self.cursor = cursor end
    function widget:Insert(text)
        self.text = self.text:sub(1, self.cursor) .. text .. self.text:sub(self.cursor + 1)
        self.cursor = self.cursor + #text
    end
    function widget:SetShown(shown) self.shown = shown end
    function widget:IsShown() return self.shown end
    function widget:Show()
        if not self.shown then self.shown = true; self:OnShow() end
    end
    function widget:Hide()
        if self.shown then self.shown = false; self:OnHide() end
    end
    function widget:SetEnabled(enabled) self.enabled = enabled end
    function widget:Disable() self:SetEnabled(false) end
    widget.CreateFontString, widget.CreateTexture = function() return frame() end, function() return frame() end
    env.CreateFrame = frame
    env.hooksecurefunc = function(obj, key, callback) obj[key] = callback end
    env.UnitGUID = function() return "player" end
    env.issecretvalue = function(value) return value == "secret" end
    env.DEFAULT_CHAT_FRAME = {AddMessage = function(_, text) state.notice = text end}
    env.GameTooltip = setmetatable({
        AddLine = function(_, text) table.insert(state.lines, text) end,
    }, widget)
    env.GetChannelList = function() return unpack(state.channels or {}) end
    env.C_ChatInfo = {
        GetChannelInfoFromIdentifier = function(name)
            return ({General = {zoneChannelID = 1, localID = 2}, Trade = {zoneChannelID = 2, localID = 8}})[name]
        end,
        SendChatMessage = function(...) table.insert(state.sends, {...}) end,
    }
    env.C_TradeSkillUI = {}
    env.MenuUtil = {CreateContextMenu = function(owner, generate)
        state.menu = {}
        generate(owner, {
            CreateTitle = function(_, text) state.menu[text] = true end,
            CreateDivider = function() end,
            SetScrollMode = function(_, height) state.menu.scrollHeight = height end,
            CreateButton = function(_, text, onClick) state.menu[text] = onClick end,
        })
    end}
    setfenv(assert(loadfile("TradeReplay.lua")), env)("TradeReplay")
    state.events:OnEvent("ADDON_LOADED", "AnotherAddon")
    state.events:OnEvent("ADDON_LOADED", "TradeReplay")
    state.db = env.TradeReplayDB
    state.env = env
    state.editor = state.named.TradeReplayEditor
    state.minimap = state.named.TradeReplayMinimapButton
    function state:click(label) self.buttons[label]:OnClick() end
    function state:chat(text, zone, language, guid)
        self.events:OnEvent("CHAT_MSG_CHANNEL", text, nil, nil, nil, nil, nil, zone, nil, nil, language, nil, guid)
    end
    return state
end

local item = "|cffffffff|Hitem:123|h[Item]|h|r"
local profession = "|Htrade:456|h[Enchanting]|h"
local first = install()
equal(#first.db.savedAds, 0)
first:click("Send Again")
assert(first.notice:find("first"))
first.minimap:OnClick("RightButton")
assert(first.menu["Use Save Ad in the editor to add an ad."])
first.menu["Edit Trade"]()
assert(first.editor:IsShown())
first.input:OnSizeChanged(350)
equal(first.box:GetWidth(), 332)
first:click("Paste Ad")
first:click("Copy Ad")
first:click("Save Ad")
first:click("Send to Trade")
equal(#first.sends, 0)
first:click("Link Profession")
first.env.C_TradeSkillUI.GetTradeSkillListLink = function() return nil end
first:click("Link Profession")
first.env.C_TradeSkillUI.GetTradeSkillListLink = function() return profession end
first:click("Link Profession")
first.env.ChatFrameUtil.InsertLink(item)
equal(first.box.text, profession .. item)
first:click("Copy Ad")
first.box:SetText("AB")
first.box:SetCursorPosition(1)
first:click("Paste Ad")
equal(first.box.text, "A" .. profession .. item .. "B")
first.box:OnEscapePressed()
first.env.ChatFrameUtil.InsertLink("ignored")
assert(not first.editor:IsShown() and not first.box:HasFocus())
equal(first.box.text, "A" .. profession .. item .. "B")

local state = install(first.db)
local ad = "WTS " .. item .. " " .. profession
state:chat(ad, 2, 7, "player")
state:chat("another player", 2, 7, "other")
state:chat("other channel", 1, 7, "player")
state:chat("secret", 2, 7, "player")
state:chat("secret author", 2, 7, "secret")
equal(state.db.lastSent.message, ad)
state.channels = {2, "General", false, 4, "Missing", false, 5, "Trade", false, 8, "Trade", true}
state:click("Send Again")
equal(#state.sends, 0)
assert(state.notice:find("unavailable"))
state.channels[12] = false
state:click("Send Again")
equal(state.sends[1][1], ad)
equal(state.sends[1][2], "CHANNEL")
equal(state.sends[1][3], 7)
equal(state.sends[1][4], 8)
assert(not state.editor:IsShown())
state.ui = state.named.TradeReplayResendButton
state.ui:OnEnter()
equal(state.lines[1], ad)
state.ui:OnLeave()
state.env.SlashCmdList.TRADEREPLAY()
assert(not state.ui:IsShown() and state.minimap:IsShown())
state.env.SlashCmdList.TRADEREPLAY()
assert(state.ui:IsShown())

state.minimap:OnClick("LeftButton")
equal(state.box.text, ad)
state:click("Save Ad")
state:click("Save Ad")
equal(#state.db.savedAds, 1)
equal(state.rows[1].caption.text, "1. WTS [Item] [Enchanting]")
assert(state.rows[1].selection:IsShown())
state.box:SetText("WTB " .. item .. "\r\n50g")
state:click("Save Ad")
equal(state.db.savedAds[2].message, "WTB " .. item .. " 50g")
state.rows[1]:OnClick()
equal(state.box.text, ad)
assert(state.rows[1].selection:IsShown() and not state.rows[2].selection:IsShown())
state.rows[1]:OnEnter()
equal(state.lines[#state.lines], ad)
state.rows[1]:OnLeave()
state.box:SetText("")
state:click("Update Saved Ad")
state.box:SetText(state.db.savedAds[2].message)
state:click("Update Saved Ad")
equal(state.db.savedAds[1].message, ad)
state.box:SetText(ad .. " 100g")
state:click("Update Saved Ad")
equal(state.db.savedAds[1].message, ad .. " 100g")
state.channels = {}
state:click("Send to Trade")
assert(state.editor:IsShown())
state.channels = {8, "Trade", false}
state:click("Send to Trade")
assert(not state.editor:IsShown())
equal(state.sends[2][1], ad .. " 100g")

local restored = install(state.db)
restored.channels = {8, "Trade", false}
restored.minimap:OnEnter()
restored.minimap:OnLeave()
restored.minimap:OnClick("RightButton")
restored.menu["1. WTS [Item] [Enchanting] 100g"]()
equal(restored.sends[1][1], ad .. " 100g")
restored.menu["Send Again"]()
equal(restored.sends[2][1], ad)
assert(not restored.editor:IsShown())
restored.minimap:OnClick("LeftButton")
restored.rows[1]:OnClick()
restored:click("Delete Saved Ad")
equal(#restored.db.savedAds, 1)
equal(restored.box.text, ad .. " 100g")
assert(not restored.rows[2]:IsShown())
assert(not restored.buttons["Update Saved Ad"].enabled)

local migrated = install({copiedAd = " " .. profession .. "\nWTS "})
equal(migrated.db.savedAds[1].message, profession .. " WTS")
equal(#install({copiedAd = " "}).db.savedAds, 0)
for index = 2, 13 do
    migrated.db.savedAds[index] = {message = string.rep("a", 59) .. "é Tail " .. index}
end
migrated.minimap:OnClick("LeftButton")
assert(migrated.sidebar:GetVerticalScrollRange() > 0)
equal(migrated.rows[2].caption.text, "2. " .. string.rep("a", 59) .. "...")
migrated.minimap:OnClick("RightButton")
equal(migrated.menu.scrollHeight, 360)
print("Holler Scholar Lua 5.1 regression checks passed")
