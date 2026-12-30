-- RestedXP in EasyFind: its guides as rows (a click loads one), the loaded
-- guide's steps as rows and as a page (a click jumps the guide there, the
-- GPS button routes to the step), EasyFind's quest and bag rows marked
-- with the step that takes them, and the tile's switches for following.
local _, ns = ...
local API = EasyFind and EasyFind.API
local Reader, Follow = ns.Reader, ns.Follow
if not (API and API.VERSION == 1 and Reader and Follow) then return end

local L = ns.L
local KEY = "restedxp"
local STEPS_KEY, GUIDES_KEY = "rxpsteps", "rxpguides"
local ICON = "Interface\\AddOns\\EasyFind_RestedXP\\restedxp"
local LOGO = "Interface\\AddOns\\RXPGuides\\Textures\\rxp_logo-64"
local OFFER_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local TURNIN_ICON = "Interface\\GossipFrame\\ActiveQuestIcon"
local CHAT_COLOR = "|cff66ccff"
local ITEM_ROWS = { Bag = true, Bank = true }

local sformat, slower, ipairs, pairs, next, tostring = string.format, string.lower, ipairs, pairs, next, tostring

local function Say(text)
    print(CHAT_COLOR .. L["EXT_NAME"] .. ":|r " .. text)
end

if (API.MINOR or 0) < 13 then
    Say(L["NEEDS_EASYFIND"])
    return
end

local function Lower(list)
    local out = {}
    for i = 1, #list do out[i] = slower(list[i]) end
    return out
end

-- ==== its guides ===============================================================

local function GuideKey(g) return tostring(g.group) .. "||" .. g.name end

local function FindGuide(key)
    for _, g in ipairs(Reader.Guides()) do
        if GuideKey(g) == key then return g end
    end
end

local function GuideRows()
    local out = {}
    for _, g in ipairs(Reader.Guides()) do
        local name = Reader.GuideName(g)
        local group = Reader.GroupName(g)
        local words = { L["KW_GUIDE"], L["EXT_NAME"] }
        if group then words[#words + 1] = group end
        out[#out + 1] = { name = name, nameLower = slower(name), keywords = words, keywordsLower = Lower(words),
                          searchCommandDesc = group and sformat(L["GUIDE_SUB"], group) or L["EXT_NAME"],
                          icon = LOGO, rxpGuideKey = GuideKey(g),
                          -- RestedXP's own guide order, which EasyFind keeps
                          -- among equal scores (an empty scope) only so.
                          clipOrder = #out + 1 }
    end
    return out
end

-- ==== the loaded guide's steps =================================================

local function StepIcon(step)
    local kinds = Reader.Quests(step)
    for _, kind in pairs(kinds) do
        if kind == "turnin" then return TURNIN_ICON end
    end
    if next(kinds) then return OFFER_ICON end
    return LOGO
end

local builtFor                      -- the guide the step rows were made from
local function StepRows()
    local out = {}
    local g = Reader.Guide()
    builtFor = g
    if not g then return out end
    local guideName = Reader.GuideName(g) or ""
    for i, step in ipairs(g.steps) do
        local text = Reader.StepText(step)
        if text then
            local words = { L["KW_STEP"] }
            local npc = Reader.TargetName(step)
            if npc then words[#words + 1] = npc end
            for id in pairs(Reader.Quests(step)) do
                local q = Reader.QuestName(id)
                if q then words[#words + 1] = q end
            end
            local spot = Reader.FirstSpot(step)
            out[#out + 1] = { name = text, nameLower = slower(text), keywords = words, keywordsLower = Lower(words),
                              searchCommandDesc = sformat(L["STEP_SUB"], i, guideName), mapID = spot and spot.zone,
                              icon = StepIcon(step), rxpStep = i,
                              -- The guide's order: an empty @rxp lists the
                              -- steps ahead in it, not sorted by name.
                              clipOrder = i }
        end
    end
    return out
end

local function StepPlace(row)
    local g = row.rxpStep and Reader.Guide()
    local spot = g and Reader.FirstSpot(g.steps[row.rxpStep])
    if not spot then return nil end
    return { name = row.name, mapID = spot.zone, x = spot.x / 100, y = spot.y / 100, step = row.name }
end

-- ==== EasyFind's quest and bag rows: the step that takes them ==================

local index = { quests = {}, items = {} }

-- Where each quest and item comes up in the loaded guide, built again when
-- the guide or its steps change.
local function Index()
    local g = Reader.Guide()
    if g == index.guide and (g and #g.steps or 0) == index.n then return index end
    index.guide, index.n, index.quests, index.items = g, g and #g.steps or 0, {}, {}
    for i, step in ipairs(g and g.steps or {}) do
        for id, kind in pairs(Reader.Quests(step)) do
            local list = index.quests[id] or {}
            index.quests[id] = list
            list[#list + 1] = { step = i, kind = kind }
        end
        for id, count in pairs(Reader.Items(step)) do
            local list = index.items[id] or {}
            index.items[id] = list
            list[#list + 1] = { step = i, count = count }
        end
    end
    return index
end

-- The first mention from the step the guide is on; a quest's last one when
-- the guide is past them all.
local function Upcoming(list, keepLast)
    if not list then return nil end
    local now = Reader.CurrentIndex()
    for _, m in ipairs(list) do
        if m.step >= now then return m end
    end
    return keepLast and list[#list] or nil
end

local function QuestMention(row)
    local id = row.questId or row.questID
    return id and Upcoming(Index().quests[id], true)
end

local function ItemMention(row)
    return row.itemID and ITEM_ROWS[row.category] and Upcoming(Index().items[row.itemID]) or nil
end

-- ==== the items the guide still asks for ========================================

-- What the steps ahead ask for and the bags and bank lack, the soonest first.
local function ItemRows()
    local out = {}
    for id, list in pairs(Index().items) do
        local m = Upcoming(list)
        local have = m and C_Item.GetItemCount(id, true) or 0
        if m and have < m.count then
            local name = C_Item.GetItemNameByID(id)
            if name then
                out[#out + 1] = { name = name, nameLower = slower(name), itemID = id, icon = C_Item.GetItemIconByID(id),
                                  searchCommandDesc = sformat(L["ITEM_NEED"], m.step, m.count, have),
                                  rxpItem = m.step, ownCounted = true, scopedName = true, noPin = true, noLearn = true }
            else
                C_Item.RequestLoadItemDataByID(id)
            end
        end
    end
    table.sort(out, function(a, b)
        if a.rxpItem ~= b.rxpItem then return a.rxpItem < b.rxpItem end
        return a.name < b.name
    end)
    for i = 1, #out do out[i].clipOrder = i end
    return out
end

local pages
local function Pages()
    pages = pages or { { title = L["PAGE_ITEMS"], words = { L["PAGE_ITEMS"], "items", "needed" }, rows = ItemRows } }
    return pages
end

-- An item's sources where EasyFind lists them, else a search for it.
local function FindItem(row)
    if API.ShowItemSources and API.ShowItemSources(row.itemID) then return end
    API.OpenSearch(row.name)
end

-- ==== settings, tile and registration ==========================================

-- The page in sections: following, RestedXP's arrow, what sits under the
-- GPS arrow, what the guide's steps add. The GPS's own settings for a
-- guide's things stand here too: hidden, they were missed on this page.
local function Settings(page, kit)
    local prev, first = kit.Title(page, L["EXT_NAME"], L["SETTINGS_HINT"]), true
    local function Put(control, gap)
        -- A row's label sits 8 in: its text lines up with the title's.
        control:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", first and -8 or 0, gap or -4)
        prev, first = control, false
        return control
    end
    local function Section(key)
        if kit.Section then Put(kit.Section(page, L[key]), first and -4 or -10) end
    end
    local function GPSSwitch(action, label)
        if not API.HasAction("gps", action) then return end
        Put(kit.Checkbox(page, L[label], function() return API.CallAction("gps", action) ~= false end,
            function(on) API.CallAction("gps", action, on) end, L[label .. "_TT"]))
    end
    local function Extra(key, action, label)
        if not API.HasAction("gps", action) then return end
        Put(kit.Checkbox(page, L[label], function() return Follow.Extra(key) end,
            function(on) Follow.SetExtra(key, on) end, L[label .. "_TT"]))
    end

    -- In a section: its number and dropdown rows, then its switches.
    Section("SEC_FOLLOW")
    Put(kit.Stepper(page, L["AHEAD"], 0, Follow.AHEAD_MAX, 1, Follow.Ahead, Follow.SetAhead, L["AHEAD_TT"]), first and -8 or nil)
    Put(kit.Checkbox(page, L["FOLLOW"], Follow.On, Follow.SetOn, L["FOLLOW_TT"]))
    Extra("finish", "navigate", "FINISH")

    Section("SEC_ARROW")
    Put(kit.Checkbox(page, L["HIDE_ARROW"], Follow.HidesArrow, Follow.SetHidesArrow, L["HIDE_ARROW_TT"]))
    Put(kit.Checkbox(page, L["OWN_ARROW"], Follow.OwnArrow, Follow.SetOwnArrow, L["OWN_ARROW_TT"]))

    Section("SEC_BOX")
    GPSSwitch("arrowBox", "BOX")
    GPSSwitch("useIcons", "USE_ICONS")
    GPSSwitch("targetPairs", "TARGET_PAIRS")
    GPSSwitch("targetIconsOnly", "TARGET_ICONS_ONLY")

    Section("SEC_STEPS")
    Extra("deathSkip", "deathSkip", "DEATH_SKIP")
    Extra("grindXP", "setStatus", "GRIND_XP")
    Extra("circuits", "setCircuit", "CIRCUITS")
end

-- The page as a new install has it, the GPS's own switches on it too. Only
-- what differs is set: a setter acts on the route.
local GPS_DEFAULTS = { arrowBox = true, useIcons = true, targetPairs = true, targetIconsOnly = false }
local function ResetSettings()
    local function Back(get, set, want, key)
        if get(key) ~= want then
            if key then set(key, want) else set(want) end
        end
    end
    Back(Follow.Ahead, Follow.SetAhead, Follow.AHEAD_DEFAULT)
    Back(Follow.On, Follow.SetOn, true)
    Back(Follow.HidesArrow, Follow.SetHidesArrow, true)
    Back(Follow.OwnArrow, Follow.SetOwnArrow, false)
    for _, key in ipairs({ "finish", "deathSkip", "grindXP", "circuits" }) do
        Back(Follow.Extra, Follow.SetExtra, true, key)
    end
    for action, want in pairs(GPS_DEFAULTS) do
        if API.HasAction("gps", action) and API.CallAction("gps", action) ~= want then
            API.CallAction("gps", action, want)
        end
    end
end

API.RegisterExtension({
    id = KEY,
    name = L["EXT_NAME"],
    description = L["EXT_DESC"],
    icon = ICON,
    keywords = { L["KW_GUIDE"] },
    scope = STEPS_KEY,
    settings = Settings,
    resetSettings = ResetSettings,
    menu = function()
        return {
            { kind = "check", label = L["FOLLOW"], get = Follow.On, set = Follow.SetOn },
            { kind = "action", label = L["LEAD_NOW"], onClick = Follow.LeadNow },
        }
    end,
})

API.RegisterSearchProvider({
    key = GUIDES_KEY,
    extension = KEY,
    label = L["GUIDES_LABEL"],
    icon = ICON,
    eager = true,
    aliases = { "guides", "rxpguides" },
    words = { L["KW_GUIDE"] },
    hint = { click = L["HINT_GUIDE"] },
    rows = GuideRows,
    select = function(row)
        local g = FindGuide(row.rxpGuideKey)
        if g then Reader.LoadGuide(g) end
    end,
})

API.RegisterSearchProvider({
    key = STEPS_KEY,
    extension = KEY,
    label = L["STEPS_LABEL"],
    icon = ICON,
    lowResults = true,
    aliases = { "rxp", "guide" },
    words = { L["KW_STEP"] },
    hint = function(row) return { click = row.rxpItem and L["HINT_ITEM"] or L["HINT_STEP"] } end,
    rows = StepRows,
    pages = Pages,
    browse = function(row) return row.rxpStep ~= nil and row.rxpStep >= Reader.CurrentIndex() end,
    place = StepPlace,
    tooltip = function(row, tt)
        if not row.rxpItem then return false end
        tt:SetItemByID(row.itemID)
        return true
    end,
    select = function(row)
        if row.rxpItem then return FindItem(row) end
        Reader.SetStep(row.rxpStep)
    end,
})

API.RegisterRowDecorator({
    id = KEY,
    label = L["EXT_NAME"],
    applies = function(row) return QuestMention(row) ~= nil or ItemMention(row) ~= nil end,
    subtext = function(row)
        local q = QuestMention(row)
        if q then return sformat(L["QUEST_STEP"], q.step) end
        local item = ItemMention(row)
        return item and sformat(L["ITEM_STEP"], item.step, item.count) or nil
    end,
    menu = function(row)
        local m = QuestMention(row) or ItemMention(row)
        if not m then return nil end
        return { { kind = "action", label = sformat(L["GO_TO_STEP"], m.step), onClick = function() Reader.SetStep(m.step) end } }
    end,
})

-- The guide loaded or changed: its steps are rows again; the step moved
-- on: the marks on the shown rows are read again.
local function GuideChanged()
    if Reader.Guide() ~= builtFor then API.RefreshSearchProvider(STEPS_KEY) end
    API.RefreshRowDecorations()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    if not Reader.Ready() then
        Say(L["NO_RXP"])
        return
    end
    local AceEvent = LibStub and LibStub("AceEvent-3.0", true)
    if AceEvent then
        local listener = {}
        AceEvent:Embed(listener)
        listener:RegisterMessage("RXPGuidesV2_UpdateActiveSteps", GuideChanged)
        listener:RegisterMessage("RXPGuidesV2_GuideStepsChanged", GuideChanged)
    end
end)

-- What the tests read.
ns.RestedXP = { GuideRows = GuideRows, StepRows = StepRows, StepPlace = StepPlace, Index = Index,
                QuestMention = QuestMention, ItemMention = ItemMention, FindGuide = FindGuide }
