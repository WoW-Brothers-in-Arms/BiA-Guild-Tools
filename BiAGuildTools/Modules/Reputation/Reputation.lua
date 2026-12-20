-- Reputation.lua: a reputation tracker for farming. Every gain gets one tidy chat line (faction,
-- amount, place in the current standing, how many more of that gain to the next standing, rate per
-- hour) instead of the game's message, and a small window shows bars for the factions farmed lately.
--
-- How a gain is found: the tool remembers each faction's standing (C_Reputation) and compares after
-- FACTION_STANDING_CHANGED, UPDATE_FACTION and the game's chat message. Comparing doesn't depend on
-- the chat text, which the game may hand over as a secret value (e.g. in combat). The chat text is
-- read only where it can be: to hide the game's message, and for the amount of a faction the tool
-- has no earlier standing for (e.g. one under a collapsed header in the reputation pane).
local _, ns = ...
local L = ns.L

local M = ns:NewModule("rep", {
    title = L.REP_TITLE,
    desc = L.REP_DESC,
    defaults = {
        hideChat = true, -- hide the game's "Reputation with ... increased" message
        autoShow = true, -- show the window on the first gain of a session
        -- window = { point, relPoint, x, y } once the player moved the window
    },
})

M.MAX_ROWS = 3 -- factions in the window
local PROCESS_DELAY = 0.2 -- seconds after an event before comparing (the game sends several at once)
-- Between the parts of a line. The game's font draws "·" close to the next character, so one space
-- before and two after look even (tried in game: one on each side looked cramped after the dot,
-- two on each side too wide).
local SEP = " ·  "
local MIN_RATE_TIME = 30 -- seconds between the first and the last gain before a rate is shown
-- The game's chat messages for reputation changes (GlobalStrings). Each one that exists in the
-- client becomes a pattern; sign: +1 gained, -1 lost.
local MESSAGES = {
    { "FACTION_STANDING_INCREASED", 1 },
    { "FACTION_STANDING_INCREASED_ACCOUNT_WIDE", 1 },
    { "FACTION_STANDING_INCREASED_BONUS", 1 },
    { "FACTION_STANDING_INCREASED_DOUBLE_BONUS", 1 },
    { "FACTION_STANDING_INCREASED_ACH_BONUS", 1 },
    { "FACTION_STANDING_INCREASED_ACH_BONUS_ACCOUNT_WIDE", 1 },
    { "FACTION_STANDING_INCREASED_GENERIC", 1 },
    { "FACTION_STANDING_DECREASED", -1 },
    { "FACTION_STANDING_DECREASED_ACCOUNT_WIDE", -1 },
    { "FACTION_STANDING_DECREASED_GENERIC", -1 },
}

local standings = {} -- factionID -> standing as last seen
local names = {}     -- faction name -> factionID
local queuedIDs = {} -- factionIDs from FACTION_STANDING_CHANGED, not compared yet
local chatGains = {} -- { name, amount } read from chat messages, not matched yet
local scheduled = false
local session = {}   -- factionID -> { gained, firstAmount, first, last, lastAmount }
local recent = {}    -- factionIDs, most recent gain first
local autoShown = false -- the window showed itself this session already
local window

local function Clear(t)
    for k in pairs(t) do t[k] = nil end
end

---------------------------------------------------------------------------
-- The game's chat messages
---------------------------------------------------------------------------
-- A format string such as "Reputation with %s increased by %d." as a pattern. Returns the pattern
-- and which capture holds the name and which the amount (nil if the message has none).
local function ToPattern(format)
    local parts, nameAt, amountAt, n = {}, nil, nil, 0
    local i = 1
    while i <= #format do
        -- "%s", "%d", "%.1f" or positional "%1$s" (some languages reorder)
        local index, spec, nextI = format:match("^%%(%d)%$([sd])()", i)
        if not spec then spec, nextI = format:match("^%%[%d%.]*([sdf])()", i) end
        if spec == "s" then
            n = n + 1
            parts[#parts + 1] = "(.-)"
            if index == "1" or (not index and not nameAt) then nameAt = n end
        elseif spec == "d" then
            n = n + 1
            parts[#parts + 1] = "(%d+)"
            amountAt = amountAt or n
        elseif spec == "f" then
            parts[#parts + 1] = "[%d%.,]+" -- a bonus such as "2.5": not needed
        else
            local c = format:sub(i, i)
            parts[#parts + 1] = c:match("[%^%$%(%)%%%.%[%]%*%+%-%?]") and ("%" .. c) or c
            nextI = i + 1
        end
        i = nextI
    end
    return "^" .. table.concat(parts) .. "$", nameAt, amountAt
end

local patterns
local function Patterns()
    if patterns then return patterns end
    patterns = {}
    for _, m in ipairs(MESSAGES) do
        local format = _G[m[1]]
        if type(format) == "string" and format:find("%", 1, true) then
            local pattern, nameAt, amountAt = ToPattern(format)
            if nameAt then patterns[#patterns + 1] = { pattern, nameAt, amountAt, m[2] } end
        end
    end
    -- the more specific messages first (a bonus message would also match a shorter one's start)
    table.sort(patterns, function(a, b) return #a[1] > #b[1] end)
    return patterns
end

-- Reads a reputation message: faction name and signed amount (amount nil when the message has
-- none). nil when the text can't be read or isn't one of these messages.
function M.ParseMessage(text)
    if not ns.Readable(text) or type(text) ~= "string" then return nil end
    for _, p in ipairs(Patterns()) do
        local caps = { text:match(p[1]) }
        if caps[1] then
            local amount = p[3] and tonumber(caps[p[3]])
            return caps[p[2]], amount and amount * p[4], p[4]
        end
    end
end

---------------------------------------------------------------------------
-- Factions
---------------------------------------------------------------------------
local function FactionData(id)
    if not (C_Reputation and C_Reputation.GetFactionDataByID) then return nil end
    local data = C_Reputation.GetFactionDataByID(id)
    if data and ns.Readable(data.currentStanding) and ns.Readable(data.name) then return data end
end

-- The factions the reputation pane lists (not those under collapsed headers): their IDs, and
-- names -> ID for reading chat messages.
local function VisibleFactions()
    local ids = {}
    if not (C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex) then return ids end
    for i = 1, C_Reputation.GetNumFactions() or 0 do
        local data = C_Reputation.GetFactionDataByIndex(i)
        local id = data and data.factionID
        if id and id > 0 and (not data.isHeader or data.isHeaderWithRep) then
            ids[#ids + 1] = id
            if ns.Readable(data.name) then names[data.name] = id end
        end
    end
    return ids
end

local function Remember()
    for _, id in ipairs(VisibleFactions()) do
        local data = FactionData(id)
        if data then standings[id] = data.currentStanding end
    end
end

local function StandingLabel(reaction)
    return _G["FACTION_STANDING_LABEL" .. tostring(reaction)] or tostring(reaction)
end

-- Number with thousands separators, as the game writes them.
local function Num(n)
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
    return tostring(n)
end

-- Progress in the current standing: value, size, whether it is the highest standing.
local function Progress(data)
    local low, high = data.currentReactionThreshold or 0, data.nextReactionThreshold or 0
    if high <= low then return 0, 0, true end
    return data.currentStanding - low, high - low, false
end

---------------------------------------------------------------------------
-- Session
---------------------------------------------------------------------------
local function Track(id, amount)
    local now = GetTime()
    local s = session[id]
    if not s then
        s = { gained = 0, firstAmount = amount, first = now }
        session[id] = s
    end
    s.gained = s.gained + amount
    s.last, s.lastAmount = now, amount
    for i, other in ipairs(recent) do
        if other == id then table.remove(recent, i) break end
    end
    table.insert(recent, 1, id)
end

-- Reputation per hour, from the first to the last gain; nil while too little time passed.
function M.Rate(id)
    local s = session[id]
    if not s or not s.last or s.last - s.first < MIN_RATE_TIME then return nil end
    local rate = (s.gained - s.firstAmount) / (s.last - s.first) * 3600
    if rate > 0 then return math.floor(rate + 0.5) end
end

local function Duration(seconds)
    local minutes = math.ceil(seconds / 60)
    if minutes < 60 then return L.REP_MINUTES:format(minutes) end
    return L.REP_HOURS:format(math.floor(minutes / 60), minutes % 60)
end

function M.Reset()
    Clear(session)
    Clear(recent)
    autoShown = false
    if window then M.UpdateWindow() end
end

---------------------------------------------------------------------------
-- The chat line
---------------------------------------------------------------------------
-- A line in the color of the game's reputation messages (chat type "COMBAT_FACTION_CHANGE", which
-- the player can change in the chat settings), with the tool's name in front.
local function Say(text)
    local info = ChatTypeInfo and ChatTypeInfo.COMBAT_FACTION_CHANGE
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffBiA " .. M.title .. ":|r " .. text,
        info and info.r, info and info.g, info and info.b)
end

function M.Line(data, amount)
    local parts = { data.name .. " " .. (amount >= 0 and "+" or "") .. Num(amount) }
    local value, size, max = Progress(data)
    local label = StandingLabel(data.reaction)
    if max then
        parts[#parts + 1] = label
    else
        parts[#parts + 1] = ("%s %s/%s (%d %%)"):format(label, Num(value), Num(size), math.floor(value / size * 100))
        if amount > 0 then
            parts[#parts + 1] = L.REP_TIMES_LEFT:format(math.ceil((size - value) / amount))
        end
    end
    local rate = M.Rate(data.factionID)
    if rate and amount > 0 then parts[#parts + 1] = L.REP_PER_HOUR:format(Num(rate)) end
    return table.concat(parts, SEP)
end

local function Report(data, amount)
    if amount > 0 then Track(data.factionID, amount) end
    Say(M.Line(data, amount))
end

---------------------------------------------------------------------------
-- Comparing
---------------------------------------------------------------------------
local function Process()
    scheduled = false
    local ids, seen = {}, {}
    local function add(id)
        if id and not seen[id] then
            seen[id] = true
            ids[#ids + 1] = id
        end
    end
    for _, id in ipairs(queuedIDs) do add(id) end
    for _, id in ipairs(VisibleFactions()) do add(id) end
    for _, g in ipairs(chatGains) do add(names[g.name]) end
    Clear(queuedIDs)

    local shown = false
    for _, id in ipairs(ids) do
        local data = FactionData(id)
        if data then
            names[data.name] = id
            local old = standings[id]
            local amount = old and data.currentStanding - old
            for i, g in ipairs(chatGains) do
                if g.name == data.name then
                    amount = amount or g.amount
                    table.remove(chatGains, i)
                    break
                end
            end
            if amount and amount ~= 0 then
                Report(data, amount)
                shown = true
            end
            standings[id] = data.currentStanding
        end
    end
    -- a message about a faction the tool can't look up: at least the game's facts, as it was hidden
    for _, g in ipairs(chatGains) do
        if M.db.hideChat then
            Say(g.name .. (g.amount and (" " .. (g.amount >= 0 and "+" or "") .. Num(g.amount)) or ""))
        end
    end
    Clear(chatGains)

    if shown and window then M.UpdateWindow() end
    if shown and M.db.autoShow and not autoShown then
        autoShown = true
        M.ShowWindow()
    end
end

local function Schedule()
    if scheduled then return end
    scheduled = true
    ns.After(PROCESS_DELAY, Process)
end

M:RegisterEvent("FACTION_STANDING_CHANGED", function(id)
    if type(id) == "number" then queuedIDs[#queuedIDs + 1] = id end
    Schedule()
end)
M:RegisterEvent("UPDATE_FACTION", Schedule)
M:RegisterEvent("CHAT_MSG_COMBAT_FACTION_CHANGE", function(text)
    local name, amount = M.ParseMessage(text)
    if name then chatGains[#chatGains + 1] = { name = name, amount = amount } end
    Schedule()
end)
M:RegisterEvent("PLAYER_ENTERING_WORLD", function() Remember() end)

-- Hides the game's message when the tool shows its own line instead: only messages it could read
-- (a secret text stays, the tool can't tell what it says).
local function ChatFilter(_, _, text)
    if M:IsEnabled() and M.db and M.db.hideChat and M.ParseMessage(text) then return true end
    return false
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
-- TOP: below the title bar; INSET: inside the side borders; BOTTOM: above the bottom border
local ROW_HEIGHT, TOP, INSET, BOTTOM, WIDTH = 52, 32, 16, 14, 320

local function CreateRow(f, i)
    local row = CreateFrame("Frame", nil, f)
    row:SetSize(WIDTH - 2 * INSET, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", INSET, -TOP - (i - 1) * ROW_HEIGHT)
    row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.Name:SetPoint("TOPLEFT", 0, 0)
    row.Bar = CreateFrame("StatusBar", nil, row)
    row.Bar:SetSize(WIDTH - 2 * INSET, 14)
    row.Bar:SetPoint("TOPLEFT", 0, -18)
    row.Bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    ns.UI.Fill(row.Bar, "BACKGROUND", { 0, 0, 0 }, 0.5):SetAllPoints()
    row.BarText = row.Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.BarText:SetPoint("CENTER")
    row.Info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.Info:SetPoint("TOPLEFT", 0, -36)
    return row
end

local function FillRow(row, id)
    local data = FactionData(id)
    if not data then row:Hide() return end
    local value, size, max = Progress(data)
    row.Name:SetText(data.name)
    local color = FACTION_BAR_COLORS and FACTION_BAR_COLORS[data.reaction]
    if color then row.Bar:SetStatusBarColor(color.r, color.g, color.b) end
    row.Bar:SetMinMaxValues(0, max and 1 or size)
    row.Bar:SetValue(max and 1 or value)
    local label = StandingLabel(data.reaction)
    row.BarText:SetText(max and label or ("%s %s/%s"):format(label, Num(value), Num(size)))
    local s = session[id]
    local info = { "+" .. Num(s and s.gained or 0) }
    local rate = M.Rate(id)
    if rate then
        info[#info + 1] = L.REP_PER_HOUR:format(Num(rate))
        if not max then
            info[#info + 1] = L.REP_TIME_TO:format(Duration((size - value) / rate * 3600),
                StandingLabel(data.reaction + 1))
        end
    end
    row.Info:SetText(table.concat(info, SEP))
    row:Show()
end

function M.UpdateWindow()
    if not window then return end
    local count = math.min(#recent, M.MAX_ROWS)
    for i, row in ipairs(window.rows) do
        if i <= count then FillRow(row, recent[i]) else row:Hide() end
    end
    window.Empty:SetShown(count == 0)
    window:SetHeight(TOP + math.max(count, 1) * ROW_HEIGHT + BOTTOM)
end

local function CreateWindow()
    local f = ns.CreateWindow("BiAGuildToolsRepFrame", { width = WIDTH, height = TOP + ROW_HEIGHT + BOTTOM,
        title = L.REP_WINDOW_TITLE, db = M.db, y = 200 })
    f:SetFrameStrata("MEDIUM") -- a display next to the game, not a dialog over it
    f.rows = {}
    for i = 1, M.MAX_ROWS do f.rows[i] = CreateRow(f, i) end
    f.Empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.Empty:SetPoint("TOP", 0, -TOP - 14)
    f.Empty:SetText(L.REP_EMPTY)
    f:SetScript("OnShow", M.UpdateWindow)
    return f
end

function M.ShowWindow()
    window = window or CreateWindow()
    window:Show()
    M.UpdateWindow()
end

function M.Toggle()
    if window and window:IsShown() then window:Hide() else M.ShowWindow() end
end

M:OnToggled(function(on)
    if not on and window then window:Hide() end
end)

---------------------------------------------------------------------------
-- Settings and commands
---------------------------------------------------------------------------
function M:OnLogin()
    Remember()
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then add("CHAT_MSG_COMBAT_FACTION_CHANGE", ChatFilter) end
end

M.options = {
    { key = "hideChat", label = L.REP_OPTION_HIDE_CHAT },
    { key = "autoShow", label = L.REP_OPTION_AUTO_SHOW },
}

M.slashAllowsEmpty = true
M:RegisterSlash("rep", function(msg, lower)
    if lower == "" then
        M.Toggle()
    elseif lower == "reset" then
        M.Reset()
        M:Print(L.REP_RESET_DONE)
    else
        M:Print(L.REP_UNKNOWN:format("/bia rep help"))
    end
end, {
    "– " .. L.REP_HELP_TOGGLE,
    "reset – " .. L.REP_HELP_RESET,
})
