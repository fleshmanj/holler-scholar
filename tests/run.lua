local function equal(actual, expected)
    assert(actual == expected, ("expected %s, got %s"):format(tostring(expected), tostring(actual)))
end

local function install(db)
    local state = {buttons = {}, named = {}, rows = {}, tiles = {}, sends = {}, lines = {}, fields = {}}
    local env = setmetatable({
        SlashCmdList = {}, UISpecialFrames = {}, UIParent = {}, ChatFrame1 = {},
        TradeReplayDB = db, tinsert = table.insert, ChatFrameUtil = {},
        Minimap = {GetFrameLevel = function() return 3 end},
        CreateColor = function(...) return {...} end,
    }, {__index = _G})
    local widget = {}
    widget.__index = function(_, key)
        if widget[key] then return widget[key] end
        return function() end
    end
    local function frame(kind, name, parent, template)
        local w = setmetatable({shown = true, enabled = true, text = "", cursor = 0, width = 440, height = 1, scroll = 0}, widget)
        if name then state.named[name] = w end
        if template == "InputBoxTemplate" then table.insert(state.fields, w) end
        if template == "BasicFrameTemplateWithInset" then w.TitleText = frame() end
        if template == "InputScrollFrameTemplate" then
            w.EditBox, w.CharCount = frame(), frame()
            state.input, state.box = w, w.EditBox
        end
        if template == "UIPanelScrollFrameTemplate" then
            w.ScrollBar = frame()
            if not state.sidebar then state.sidebar = w end
        end
        if name == "HollerScholarDispatchFeed" then state.feed = w end
        if template == "UIPanelButtonTemplate" then w.editorButton = true end
        if kind == "Button" then
            w.button = true
            if state.sidebar and parent == state.sidebar.child then table.insert(state.rows, w) end
            if state.feed and parent == state.feed.child then table.insert(state.tiles, w) end
        end
        if kind == "Frame" and not parent then state.events = w end
        return w
    end
    function widget:SetScript(key, handler) self[key] = handler end
    function widget:HookScript(key, handler)
        local original = rawget(self, key)
        self[key] = function(...)
            if original then original(...) end
            handler(...)
        end
    end
    function widget:SetText(text)
        self.text = text
        if self.button == true and (not state.buttons[text] or self.editorButton == true) then
            state.buttons[text] = self
        end
        if self.button == true and text == "Send to Trade" and self.editorButton ~= true then
            state.quickSend = self
        end
    end
    function widget:GetText() return self.text end
    function widget:SetWidth(width) self.width = width end
    function widget:SetGradient(_, low, high) self.colors = {low, high} end
    function widget:SetVertexColor() self.colors = nil end
    function widget:SetBackdropColor(...) self.backgroundColor = {...} end
    function widget:SetBackdropBorderColor(...) self.borderColor = {...} end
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
    env.GetTime = function() return 20 end
    env.GetServerTime = function() return 1800000000 end
    env.LE_PARTY_CATEGORY_HOME, env.LE_PARTY_CATEGORY_INSTANCE = 1, 2
    env.IsInGuild = function() return state.guild == true end
    env.IsInGroup = function(category) return category == 1 and state.party == true or category == 2 and state.instance == true end
    env.IsInRaid = function() return state.raid == true end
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
    local core = {}
    setfenv(assert(loadfile("Core.lua")), env)("TradeReplay", core)
    setfenv(assert(loadfile("TradeReplay.lua")), env)("TradeReplay", core)
    state.events:OnEvent("ADDON_LOADED", "AnotherAddon")
    state.events:OnEvent("ADDON_LOADED", "TradeReplay")
    state.db = env.TradeReplayDB
    state.env = env
    state.core = core
    state.editor = state.named.TradeReplayEditor
    state.minimap = state.named.TradeReplayMinimapButton
    function state:click(label) self.buttons[label]:OnClick() end
    function state:openEditor()
        self.minimap:OnClick("RightButton")
        self.menu["Edit Trade"]()
    end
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
state:openEditor()
equal(state.box.text, "A" .. profession .. item .. "B")
state:click("New Post")
state.box:OnEscapePressed()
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

state:openEditor()
equal(state.box.text, ad)
state:click("Save Ad")
state:click("Save Ad")
equal(#state.db.savedAds, 1)
equal(state.rows[1].caption.text, "WTS [Item] [Enchanting]")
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
restored.menu["Send to Trade · 1. WTS [Item] [Enchanting] 100g"]()
equal(restored.sends[1][1], ad .. " 100g")
restored.menu["Send Again"]()
equal(restored.sends[2][1], ad)
assert(not restored.editor:IsShown())
restored:openEditor()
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
migrated:openEditor()
assert(migrated.sidebar:GetVerticalScrollRange() > 0)
equal(migrated.rows[2].caption.text, string.rep("a", 59) .. "...")
migrated.minimap:OnClick("RightButton")
equal(migrated.menu.scrollHeight, 360)
local ledger = install({savedAds = {{name = "Friday Raid", message = "Ready?"}, {message = "Buying " .. item}}})
ledger:openEditor()
local name, search = unpack(ledger.fields)
equal(ledger.rows[1].caption.text, "Friday Raid")
search:SetText("ITEM")
search:OnTextChanged()
equal(ledger.rows[1].ad.message, "Buying " .. item)
assert(not ledger.rows[2]:IsShown())
search:SetText("Friday")
search:OnTextChanged()
ledger.rows[1]:OnClick()
equal(name.text, "Friday Raid")
name:SetText("Saturday Raid")
ledger:click("Update Saved Ad")
equal(ledger.db.savedAds[1].name, "Saturday Raid")
ledger:click("New Post")
equal(name.text, "")
equal(ledger.box.text, "")
assert(not ledger.buttons["Update Saved Ad"].enabled)
name:SetText("Guild social")
ledger.box:SetText("Meetup at 8")
ledger:click("Save Ad")
equal(ledger.db.savedAds[3].name, "Guild social")
equal(ledger.rows[3].caption.text, "Guild social")

local dispatch = install({savedAds = {{name = "Buying Ore", message = "WTB " .. item}}})
dispatch.channels = {8, "Trade", false}
dispatch.minimap:OnClick("LeftButton")
assert(dispatch.named.HollerScholarDispatchBoard:IsShown())
assert(not dispatch.editor:IsShown())
local teal = dispatch.core.palettes.teal
assert(dispatch.tiles[1].fill.colors[2][2] > teal.surface[2])
equal(dispatch.tiles[1].borderColor[1], teal.accent[1])
dispatch.feed:OnMouseWheel(-1)
equal(dispatch.feed:GetVerticalScroll(), 0)
dispatch.quickSend:OnClick()
equal(dispatch.sends[1][1], dispatch.db.savedAds[1].message)
dispatch:click("Pin Post")
assert(dispatch.db.savedAds[1].pinned)
dispatch:click("Pinned")
dispatch:click("Manage Posts")
assert(not dispatch.named.HollerScholarDispatchBoard:IsShown())
equal(dispatch.box.text, dispatch.db.savedAds[1].message)
dispatch:click("Category: Trade")
dispatch.menu["Events"]()
dispatch:click("Update Saved Ad")
equal(dispatch.db.savedAds[1].category, 4)
dispatch.minimap:OnClick("LeftButton")
dispatch:click("Events")
dispatch:click("Manage Posts")
equal(dispatch.box.text, dispatch.db.savedAds[1].message)

local announcement = {name = "Friday Raid", message = "Need {roles needed} at {time}. " .. profession, category = 2, destination = "GUILD"}
local release = install({savedAds = {announcement, {name = "Weekend", message = "At the bank", destination = "WHISPER"}}, palette = "removed"})
local core = release.core
equal(release.db.palette, "teal")
local hyper = "|Hitem:12|h[{keep link text}]|h"
local template = "{roles needed} " .. hyper .. " {roles needed} {time}"
equal(#core.fields(template), 2)
local rendered, missing = core.render(template, {["roles needed"] = "50% ready"})
equal(missing, "time")
equal(rendered, "50% ready " .. hyper .. " 50% ready {time}")
equal(#(core.render(string.rep("abc ", 150) .. "{time}", {time = "8pm"})), 603)
local encoded = core.export(announcement)
assert(not encoded:find("|", 1, true))
local imported = core.import(encoded)
equal(imported.message, announcement.message)
equal(imported.destination, "GUILD")
equal(core.import("HS9:0012"), nil)
equal(core.import("HS1:0"), nil)
equal(core.import(core.export({message = "Ignore", destination = "BOGUS"})), nil)
equal(core.import(core.export({message = "", destination = "TRADE"})), nil)
release.channels = {2, "General", false, 8, "Trade", false}
local route, target = core.resolve("CHANNEL:General")
equal(route, "CHANNEL")
equal(target, 2)
release.channels = {2, "Trade", false, 8, "General", false}
equal(core.resolve("CHANNEL:General"), nil)
equal(core.resolve("TRADE"), nil)
equal(core.resolve("GUILD"), nil)
release.guild, release.party, release.instance = true, true, true
equal(core.resolve("GUILD"), "GUILD")
equal(core.resolve("PARTY"), "PARTY")
equal(core.resolve("INSTANCE_CHAT"), "INSTANCE_CHAT")
release.raid = true
equal(core.resolve("PARTY"), nil)
equal(core.resolve("RAID"), "RAID")
equal(core.resolve("WHISPER", "bad name"), nil)

release.minimap:OnClick("RightButton")
release.menu["Fill for Guild · 1. Friday Raid"]()
assert(release.named.HollerScholarFill:IsShown())
release:click("Send to Guild")
equal(#release.sends, 0)
local firstField, secondField = release.fields[#release.fields - 1], release.fields[#release.fields]
firstField:SetText("Tank")
secondField:SetText("8 PM")
release:click("Send to Guild")
equal(release.sends[1][1], "Need Tank at 8 PM. " .. profession)
equal(release.sends[1][2], "GUILD")
equal(announcement.lastSentAt, nil)
release.events:OnEvent("CHAT_MSG_GUILD", release.sends[1][1], nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, "other")
equal(announcement.lastSentAt, nil)
release.events:OnEvent("CHAT_MSG_GUILD", release.sends[1][1], nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, "player")
equal(announcement.lastSentAt, 1800000000)
release.menu["Fill for Whisper · 2. Weekend"]()
firstField:SetText("Friend-Realm")
release:click("Send to Whisper")
equal(release.sends[2][2], "WHISPER")
equal(release.sends[2][4], "Friend-Realm")

release:openEditor()
release.rows[1]:OnClick()
release.box:SetText("Unsaved " .. profession)
release.rows[2]:OnClick()
equal(release.box.text, "At the bank")
release.rows[1]:OnClick()
equal(release.box.text, "Unsaved " .. profession)
release:click("Duplicate")
equal(release.fields[1].text, "Friday Raid copy")
release:click("Save Ad")
equal(release.db.savedAds[3].message, "Unsaved " .. profession)
equal(release.db.savedAds[3].destination, "GUILD")
release.box:SetText("Draft still open on reload")
release.events:OnEvent("PLAYER_LOGOUT")
equal(release.db.savedAds[3].draft.message, "Draft still open on reload")

release.minimap:OnClick("LeftButton")
release:click("Groups")
release:click("Settings")
release:click("Warm Bronze")
equal(release.db.palette, "bronze")
assert(release.tiles[1].fill.colors[2][2] < 0.31)
local bronze = install(release.db)
equal(bronze.db.palette, "bronze")
bronze:click("High Contrast")
equal(bronze.db.palette, "contrast")
bronze:click("Reset palette")
equal(bronze.db.palette, "teal")
local paletteCount = 0
local gradients = {}
local function colorKey(color) return string.format("%.4f,%.4f,%.4f", color[1], color[2], color[3]) end
for _, group in ipairs(release.core.paletteGroups) do
    for _, id in ipairs(group.ids) do
        local preset = release.core.palettes[id]
        release:click(preset.name)
        equal(release.db.palette, id)
        assert(colorKey(preset.surface) ~= colorKey(preset.secondary))
        assert(colorKey(preset.surface) ~= colorKey(preset.accent))
        assert(colorKey(preset.secondary) ~= colorKey(preset.accent))
        equal(colorKey(release.named.HollerScholarSettings.backgroundColor), colorKey(preset.surface))
        equal(colorKey(release.tiles[1].borderColor), colorKey(preset.accent))
        local colors = release.tiles[1].fill.colors[2]
        local key = colorKey(colors)
        assert(not gradients[key], "Duplicate palette gradient for " .. preset.name)
        gradients[key] = true
        paletteCount = paletteCount + 1
    end
end
equal(paletteCount, 21)
equal(install(release.db).db.palette, "dark")
release:click("Reset palette")
equal(release.db.palette, "teal")

release:click("Share")
local shareField = release.fields[3]
assert(shareField.text:match("^HS1:"))
release:click("Preview Import")
release:click("Save Template")
equal(#release.db.savedAds, 3)
shareField:SetText(core.export({name = "Guild Social", message = "Meet at {time} " .. item, destination = "GUILD"}))
release:click("Preview Import")
release:click("Save Template")
equal(#release.db.savedAds, 4)
equal(release.db.savedAds[4].message, "Meet at {time} " .. item)
equal(#release.sends, 2)
print("Holler Scholar Lua 5.1 regression checks passed")
