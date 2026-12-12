local _, core = ...

core.paletteGroups = {
    {name = "Original", ids = {"teal", "bronze", "contrast"}},
    {name = "Color wheel", ids = {
        "red", "vermilion", "orange", "amber", "yellow", "chartreuse",
        "green", "mint", "cyan", "azure", "blue", "violet",
        "magenta", "rose", "crimson",
    }},
    {name = "Styles", ids = {"wow", "modern", "dark"}},
}

local function rgb(hex)
    local r = math.floor(hex / 0x10000)
    local g = math.floor(hex / 0x100) % 0x100
    local b = hex % 0x100
    return {r / 255, g / 255, b / 255}
end

local function palette(name, surface, secondary, accent, flat)
    return {name = name, surface = rgb(surface), secondary = rgb(secondary), accent = rgb(accent), flat = flat}
end

-- Each preset specifies a base surface, a contrasting control color, and a selection accent.
core.palettes = {
    teal = palette("Dispatch Teal", 0x10242B, 0x28575C, 0xD8A569),
    bronze = palette("Warm Bronze", 0x2D1E17, 0x3B4A40, 0xE4A86C),
    contrast = palette("High Contrast", 0x0D1020, 0x283B66, 0xFFD656),
    red = palette("Red", 0x361C23, 0x365B56, 0xFF7675),
    vermilion = palette("Vermilion", 0x40211E, 0x304F60, 0xFF9A6D),
    orange = palette("Orange", 0x3C291D, 0x2B4C69, 0xFFAC62),
    amber = palette("Amber", 0x392D1B, 0x3A476E, 0xF9BF58),
    yellow = palette("Yellow", 0x35311B, 0x4C3D69, 0xF4DD66),
    chartreuse = palette("Chartreuse", 0x2D331D, 0x513753, 0xC9E66E),
    green = palette("Green", 0x203421, 0x5C3547, 0x83DB93),
    mint = palette("Mint", 0x1D352A, 0x613C39, 0x85EDBD),
    cyan = palette("Cyan", 0x17353F, 0x654237, 0x6DDFF2),
    azure = palette("Azure", 0x1A2C42, 0x674C34, 0x7ABAF8),
    blue = palette("Blue", 0x252747, 0x615032, 0x9DAAFF),
    violet = palette("Violet", 0x312442, 0x505633, 0xCCA0FA),
    magenta = palette("Magenta", 0x3C2140, 0x3A5A3B, 0xED90E1),
    rose = palette("Rose", 0x3D2134, 0x345C49, 0xFFA3C9),
    crimson = palette("Crimson", 0x391D2A, 0x325D60, 0xED769F),
    wow = palette("WoW Classic", 0x311B13, 0x683423, 0xF5C058),
    modern = palette("Modern", 0x202936, 0x334A66, 0x80DCDA, true),
    dark = palette("Dark Mode", 0x13151A, 0x343745, 0xC6B1EC),
}

core.destinations = {
    TRADE = "Trade", GUILD = "Guild", PARTY = "Party", RAID = "Raid",
    INSTANCE_CHAT = "Instance", WHISPER = "Whisper",
}
core.destinationOrder = {"TRADE", "GUILD", "PARTY", "RAID", "INSTANCE_CHAT", "WHISPER"}

function core.destinationLabel(destination)
    return core.destinations[destination or "TRADE"] or destination:match("^CHANNEL:(.+)$") or "Unknown"
end

function core.normalize(message)
    return message:gsub("[\r\n]+", " "):match("^%s*(.-)%s*$")
end

function core.resolve(destination, recipient)
    destination = destination or "TRADE"
    if destination == "TRADE" or destination:match("^CHANNEL:") then
        local channelName = destination:match("^CHANNEL:(.+)$")
        local channels = {GetChannelList()}
        for i = 1, #channels, 3 do
            local id, name, disabled = channels[i], channels[i + 1], channels[i + 2]
            if not disabled and (not channelName or channelName == name) then
                local info = C_ChatInfo.GetChannelInfoFromIdentifier(name)
                if info and info.localID == id and (channelName or info.zoneChannelID == 2) then
                    return "CHANNEL", id
                end
            end
        end
    elseif destination == "GUILD" and IsInGuild() then
        return "GUILD"
    elseif destination == "PARTY" and IsInGroup(LE_PARTY_CATEGORY_HOME) and not IsInRaid(LE_PARTY_CATEGORY_HOME) then
        return "PARTY"
    elseif destination == "RAID" and IsInRaid(LE_PARTY_CATEGORY_HOME) then
        return "RAID"
    elseif destination == "INSTANCE_CHAT" and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    elseif destination == "WHISPER" and recipient and recipient:match("^[^%s|/]+$") then
        return "WHISPER", recipient
    end
    return nil, core.destinationLabel(destination) .. " is unavailable. Check the destination and try again."
end

local function mapFields(message, replace)
    local chunks, position = {}, 1
    while true do
        local start, finish = message:find("|H.-|h.-|h", position)
        local plain = message:sub(position, start and start - 1 or #message)
        chunks[#chunks + 1] = plain:gsub("{([%w_][%w_ %-]*)}", replace)
        if not start then return table.concat(chunks) end
        chunks[#chunks + 1] = message:sub(start, finish)
        position = finish + 1
    end
end

function core.fields(message)
    local fields, seen = {}, {}
    mapFields(message, function(name)
        if not seen[name] then
            fields[#fields + 1] = name
            seen[name] = true
        end
    end)
    return fields
end

function core.render(message, values)
    local missing
    local rendered = mapFields(message, function(name)
        local value = values[name] and core.normalize(values[name])
        if not value or value == "" then
            missing = missing or name
            return
        end
        return value
    end)
    return rendered, missing
end

function core.export(ad)
    local fields = {ad.name or "", ad.destination or "TRADE", tostring(ad.category or 3), ad.message}
    return "HS1:" .. table.concat(fields, "\n"):gsub(".", function(char) return ("%02X"):format(char:byte()) end)
end

function core.import(encoded)
    local hex = encoded:match("^%s*HS1:([%x]+)%s*$")
    if not hex or #hex > 20000 or #hex % 2 ~= 0 then return nil end
    local payload = hex:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)
    local name, destination, category, message = payload:match("^([^\n]*)\n([^\n]*)\n([1-5])\n(.+)$")
    if not message or message:find("[%z\1-\8\11\12\14-\31]") or name:find("[%c|]") then return nil end
    if not core.destinations[destination] and not destination:match("^CHANNEL:[^%c|]+$") then return nil end
    message = core.normalize(message)
    if message == "" then return nil end
    return {name = name, destination = destination, category = tonumber(category), message = message}
end
