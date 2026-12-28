-- Settings.lua: BiA Guild Tools page in the game's settings (Esc → Options → AddOns).
-- Shows logo, title, version and description, and below them the tools in tabs: each tool can be
-- switched on or off and has its options (m.options) underneath.
local ADDON, ns = ...
local L = ns.L

local ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Icon"
local PAGE_WIDTH = 600
local SCROLLBAR_SPACE = 30 -- the scroll bar sits right of the scroll frame
local BOTTOM_PADDING = 16
local INFO_INDENT, OPTION_INDENT = 30, 26 -- description and options, from the tool's checkbox
local OPTION_HEIGHT = 22 -- an option's checkbox; the row gets higher when its text wraps

-- The tabs and their tools (module keys), in the order they are shown. A tool that is missing here
-- lands in the last tab.
local TABS = {
    { title = L.SETTINGS_TAB_GUILD, tools = { "professions", "recipes", "alts", "version" } },
    { title = L.SETTINGS_TAB_ITEMS, tools = { "bank", "bags", "tooltip", "fishing", "mount" } },
    { title = L.SETTINGS_TAB_COMBAT, tools = { "markers", "target", "rep" } },
}

local function Meta(field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, field)
end

-- The tools of each tab: { { title, tools = { module, ... } }, ... }
local function ToolsByTab()
    local tabs, placed = {}, {}
    for i, tab in ipairs(TABS) do
        tabs[i] = { title = tab.title, tools = {} }
        for _, key in ipairs(tab.tools) do
            local m = ns.modules[key]
            if m then
                table.insert(tabs[i].tools, m)
                placed[m] = true
            end
        end
    end
    for _, m in ipairs(ns.moduleOrder) do
        if not placed[m] then table.insert(tabs[#tabs].tools, m) end
    end
    return tabs
end

-- Logo, title, version and description at the top of the page. Returns the lowest part.
local function AddTitle(panel)
    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(56, 56)
    icon:SetPoint("TOPLEFT", 16, -16)
    icon:SetTexture(ICON)

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -4)
    title:SetText(Meta("Title") or ADDON)

    local version = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    version:SetText(L.SETTINGS_VERSION:format(Meta("Version") or "?"))

    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", version, "BOTTOMRIGHT", 16, 0)
    hint:SetText(L.SETTINGS_OVERVIEW_HINT:format("/bia"))

    local notes = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    notes:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -12)
    notes:SetWidth(PAGE_WIDTH)
    notes:SetJustifyH("LEFT")
    -- GetAddOnMetadata does not pick the localized notes by itself.
    notes:SetText(Meta("Notes-" .. ns.Locale) or Meta("Notes") or "")
    return notes
end

-- One option as a small checkbox with its text. The row is a frame of its own, so that the next one
-- starts below the text, however many lines it has (LayoutRow).
local function AddOption(parent, m, option)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(PAGE_WIDTH - OPTION_INDENT, OPTION_HEIGHT)
    row.option = option
    row.box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.box:SetSize(OPTION_HEIGHT, OPTION_HEIGHT)
    row.box:SetPoint("LEFT")
    row.box:SetScript("OnClick", function(self)
        m.db[option.key] = self:GetChecked() and true or false
        if option.onChange then option.onChange(m.db[option.key]) end
    end)
    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.label:SetPoint("LEFT", row.box, "RIGHT", 2, 1)
    row.label:SetWidth(PAGE_WIDTH - OPTION_INDENT - OPTION_HEIGHT - 2)
    row.label:SetJustifyH("LEFT")
    row.label:SetText(option.label)
    return row
end

local function LayoutRow(row)
    row:SetHeight(math.max(OPTION_HEIGHT, (row.label:GetStringHeight() or 0) + 4))
end

function ns.CreateSettingsPanel()
    if ns.settingsCategory or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end

    local panel = CreateFrame("Frame")
    local notes = AddTitle(panel)
    local tabs = ToolsByTab()

    local line = panel:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.15)
    line:SetSize(PAGE_WIDTH + 20, 1)
    line:SetPoint("TOPLEFT", notes, "BOTTOMLEFT", 0, -44) -- the tabs stand on it

    -- The tab's tools sit on content, the scroll child of a scroll frame that fills the rest.
    local scroll = CreateFrame("ScrollFrame", "BiAGuildToolsSettingsScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", line, "BOTTOMLEFT", -16, -4)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -SCROLLBAR_SPACE, 4)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(PAGE_WIDTH + 40, 1)
    scroll:SetScrollChild(content)

    local boxes, optionRows = {}, {} -- by module
    local selected = 1

    local function RefreshTool(m)
        local on = m:IsEnabled()
        boxes[m]:SetChecked(on)
        for _, row in ipairs(optionRows[m]) do
            row.box:SetChecked(m.db and m.db[row.option.key] and true or false)
            row.box:SetEnabled(on) -- options are greyed out while the tool is off
            row.label:SetFontObject(on and "GameFontHighlightSmall" or "GameFontDisableSmall")
        end
    end

    -- A tool's checkbox with its description and commands underneath, then its options. anchor: the
    -- last part of the tool above (nil for the first). Returns the tool's own last part.
    local function AddTool(page, m, anchor)
        local box = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
        if anchor then
            box:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -10)
        else
            box:SetPoint("TOPLEFT", 12, -8)
        end
        box:SetScript("OnClick", function(self)
            m:SetEnabled(self:GetChecked())
            RefreshTool(m)
        end)
        boxes[m] = box

        local label = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        label:SetPoint("LEFT", box, "RIGHT", 4, 1)
        label:SetText(m.title)

        local cmds = {}
        for _, c in ipairs(m.commands) do cmds[#cmds + 1] = c.cmd end
        local info = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        info:SetPoint("TOPLEFT", box, "BOTTOMLEFT", INFO_INDENT, 2)
        info:SetWidth(PAGE_WIDTH - INFO_INDENT)
        info:SetJustifyH("LEFT")
        local text = m.desc or ""
        if #cmds > 0 then text = text .. "\n|cff909090" .. L.SETTINGS_COMMANDS:format(table.concat(cmds, ", ")) .. "|r" end
        info:SetText(text)

        local last, indent = info, INFO_INDENT
        optionRows[m] = {}
        for i, option in ipairs(m.options or {}) do
            local row = AddOption(page, m, option)
            if i == 1 then
                row:SetPoint("TOPLEFT", info, "BOTTOMLEFT", OPTION_INDENT - INFO_INDENT, -4)
            else
                row:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, 0)
            end
            optionRows[m][i] = row
            last, indent = row, OPTION_INDENT
        end

        -- The next checkbox lines up with this one, not with the indented text.
        local spacer = page:CreateFontString(nil, "ARTWORK")
        spacer:SetPoint("TOPLEFT", last, "BOTTOMLEFT", -indent, 0)
        return spacer
    end

    -- Text heights are only known once the page is laid out, so rows and the scroll child get their
    -- height when the page or a tab shows.
    local function Layout()
        local tab = tabs[selected]
        for _, m in ipairs(tab.tools) do
            for _, row in ipairs(optionRows[m]) do LayoutRow(row) end
        end
        local top, bottom = content:GetTop(), tab.last and tab.last:GetBottom()
        if top and bottom then content:SetHeight(top - bottom + BOTTOM_PADDING) end
    end

    local function SelectTab(index)
        selected = index
        PanelTemplates_SetTab(panel, index)
        for i, tab in ipairs(tabs) do tab.page:SetShown(i == index) end
        scroll:SetVerticalScroll(0)
        Layout()
        ns.After(0, Layout) -- once more after the first layout
    end

    for index, tab in ipairs(tabs) do
        -- The template adds the button to panel.Tabs, where the game's tab functions look for it.
        tab.button = CreateFrame("Button", nil, panel, "PanelTopTabButtonTemplate")
        tab.button:SetText(tab.title)
        tab.button:SetScript("OnClick", function()
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            SelectTab(index)
        end)
        tab.page = CreateFrame("Frame", nil, content)
        tab.page:SetPoint("TOPLEFT")
        tab.page:SetSize(PAGE_WIDTH + 40, 1)
        for _, m in ipairs(tab.tools) do tab.last = AddTool(tab.page, m, tab.last) end
    end
    tabs[1].button:SetPoint("BOTTOMLEFT", line, "TOPLEFT", 4, 0)
    PanelTemplates_SetNumTabs(panel, #tabs) -- also lines the other tabs up next to the first
    SelectTab(1)

    -- Checkbox states can change through chat commands; refresh whenever the page opens. The tab
    -- stays the one used last.
    panel:SetScript("OnShow", function()
        for m in pairs(boxes) do RefreshTool(m) end
        Layout()
        ns.After(0, Layout)
    end)

    ns.settingsPage = { scroll = scroll, tabs = tabs, boxes = boxes, optionRows = optionRows }

    local category = Settings.RegisterCanvasLayoutCategory(panel, Meta("Title") or ADDON)
    Settings.RegisterAddOnCategory(category)
    ns.settingsCategory = category
end

function ns.OpenSettings()
    if ns.settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(ns.settingsCategory:GetID())
    else
        ns.Print(L.SETTINGS_UNAVAILABLE)
    end
end
