-- RestedXP read in one place: its guides, the guide's steps and the
-- waypoint its arrow points at. None of it is a promised interface (its
-- addon object is left global for debugging), so every read checks what it
-- finds and gives nothing rather than an error.
local _, ns = ...
local IsAddOnLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
if not (IsAddOnLoaded and IsAddOnLoaded("RXPGuides")) then return end

local Reader = {}
ns.Reader = Reader

local type, tonumber, ipairs, pairs, tostring = type, tonumber, ipairs, pairs, tostring
local sformat = string.format
local NONE = {}

local function RXP()
    local r = _G.RXP
    return type(r) == "table" and r or nil
end

function Reader.Arrow()
    local a = _G.RXPG_ARROW
    return type(a) == "table" and type(a.SetAlpha) == "function" and a or nil
end

-- Whether this RestedXP reads as this extension expects.
function Reader.Ready()
    local rxp = RXP()
    return rxp ~= nil and type(rxp.guides) == "table" and Reader.Arrow() ~= nil
end

function Reader.Guide()
    local rxp = RXP()
    local g = rxp and rxp.currentGuide
    return type(g) == "table" and type(g.steps) == "table" and g or nil
end

function Reader.GuideName(g)
    return g and (g.displayname or g.name) or nil
end

-- The step the guide is on.
function Reader.CurrentIndex()
    local data = _G.RXPCData
    return type(data) == "table" and tonumber(data.currentStep) or 1
end

function Reader.Step()
    local g = Reader.Guide()
    local step = g and g.steps[Reader.CurrentIndex()]
    return type(step) == "table" and step or nil
end

-- The guides it offers this character, as its own guide menu lists them.
function Reader.Guides()
    local rxp = RXP()
    local out = {}
    if not (rxp and type(rxp.guides) == "table") then return out end
    local active = type(rxp.IsGuideActive) == "function" and rxp.IsGuideActive or nil
    for _, g in ipairs(rxp.guides) do
        if type(g) == "table" and type(g.name) == "string" and not g.internal and (not active or active(g)) then
            out[#out + 1] = g
        end
    end
    return out
end

function Reader.GroupName(g)
    local group = g and (g.groupdisplayname or g.group)
    return type(group) == "string" and (group:gsub("^%*", "")) or nil
end

function Reader.LoadGuide(g)
    local rxp = RXP()
    if not (rxp and type(rxp.LoadGuide) == "function") then return false end
    rxp:LoadGuide(g)
    return true
end

function Reader.SetStep(index)
    local rxp = RXP()
    if not (rxp and type(rxp.SetStep) == "function" and Reader.Guide()) then return false end
    rxp.SetStep(index)
    return true
end

local function Elements(step)
    return type(step) == "table" and type(step.elements) == "table" and step.elements or NONE
end
Reader.Elements = Elements

-- A spot element: a map and x, y in hundredths, as its guides write them.
local function Spot(e)
    return type(e) == "table" and type(e.zone) == "number" and type(e.x) == "number" and type(e.y) == "number"
end
Reader.IsSpot = Spot
Reader.Spot = Spot

function Reader.FirstSpot(step)
    for _, e in ipairs(Elements(step)) do
        if Spot(e) then return e end
    end
end

local function QuestName(id)
    local name = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if type(name) ~= "string" or name == "" then
        local rxp = RXP()
        name = rxp and type(rxp.GetQuestName) == "function" and rxp.GetQuestName(id) or nil
    end
    return type(name) == "string" and name ~= "" and name or nil
end
Reader.QuestName = QuestName

-- A guide line as plain words: its icons, its color tags, its creature
-- ids ("Al'Aketh Brutes::251145") and its leading ">>" gone, the first
-- line only; a line with no word ("+1", a loop's count) is none.
function Reader.Clean(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("(%w)(|c)", "%1 %2")   -- "Talk to|cRXP_FRIENDLY_Johaan|r"
    text = text:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|cRXP_[%u_]-_", ""):gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", ""):gsub("::%d+", ""):match("^[^\n]*"):gsub("%s%s+", " "):gsub("^[%s>]+", ""):gsub("%s+$", "")
    return text:find("%a") and text or nil
end

local function Text(e)
    local t = Reader.Clean(type(e) == "table" and e.text)
    if t and t:find("*quest*", 1, true) then
        local name = tonumber(e.questId) and QuestName(tonumber(e.questId))
        t = t:gsub("%*quest%*", ((name or ""):gsub("%%", "%%%%")))
    end
    return t
end

-- What a step says, its first line with words; first: an element to try first.
function Reader.StepText(step, first)
    local t = first and Text(first)
    if t then return t end
    for _, e in ipairs(Elements(step)) do
        t = Text(e)
        if t then return t end
    end
end

-- A creature id's name: the client's, else as a step's text spells it.
local function CreatureName(id, step)
    local api = EasyFind and EasyFind.API
    local name = api and api.CreatureName and api.CreatureName(id)
    if type(name) == "string" and name ~= "" then return name end
    for _, e in ipairs(Elements(step)) do
        name = type(e.text) == "string" and e.text:match("|cRXP_FRIENDLY_([^|]-)::" .. id .. "|r")
        if name then return name end
    end
end

-- The creature a step names: its ".target", else the one it sells to
-- (".vendor"), else the first its text names ("Talk to Veena Vericloud"
-- carried neither target nor button, 2026-11-18); nil when none.
function Reader.TargetName(step)
    local vendor
    for _, e in ipairs(Elements(step)) do
        local t = type(e.targets) == "table" and e.targets[1]
        if type(t) == "string" and t ~= "" then return t end
        if e.tag == "vendor" and tonumber(e.id) then vendor = vendor or tonumber(e.id) end
    end
    local name = vendor and CreatureName(vendor, step)
    if name then return name end
    for _, e in ipairs(Elements(step)) do
        local id = type(e.text) == "string" and e.text:match("|cRXP_FRIENDLY_[^|]-::(%d+)|r")
        if id then return CreatureName(tonumber(id), step) end
    end
end

-- The quests a step takes or hands in: { [questID] = "accept" | "turnin" | "complete" }.
function Reader.Quests(step, out)
    out = out or {}
    for _, e in ipairs(Elements(step)) do
        local id = tonumber(e.questId)
        if id and (e.tag == "accept" or e.tag == "turnin" or e.tag == "complete") and not out[id] then out[id] = e.tag end
    end
    return out
end

-- The items a step still asks for: { [itemID] = count }.
function Reader.Items(step, out)
    out = out or {}
    for _, e in ipairs(Elements(step)) do
        if e.tag == "collect" and tonumber(e.id) then
            out[tonumber(e.id)] = tonumber(e.qty) or 1
        elseif e.tag == "itemcount" and type(e.ids) == "table" then
            for _, id in ipairs(e.ids) do
                if tonumber(id) then out[tonumber(id)] = tonumber(e.total) or 1 end
            end
        end
    end
    return out
end

-- The first element of a step the guide is on that pass(e) takes, or nil.
local function OnSteps(pass)
    local g = Reader.Guide()
    for _, step in ipairs(g and g.steps or NONE) do
        if type(step) == "table" and step.active then
            for _, e in ipairs(Elements(step)) do
                if pass(e) then return e end
            end
        end
    end
end

local function IsDeathSkip(e) return e.tag == "deathskip" end
local function IsGrind(e) return e.tag == "xp" and not e.textOnly and not e.reverseLogic and tonumber(e.level) ~= nil end
local function Open(e) return not e.completed and not (e.step and e.step.completed) end
local function IsHearth(e) return (e.tag == "hs" or e.tag == "hsbatching") and Open(e) end

-- Whether a step the guide is on says to die and respawn (.deathskip):
-- where its Spirit Healer stands, { mapID, x, y, name }, when the step
-- says so (the GPS knows no healer on Zephras Isle and led its ghosts to
-- their corpses, 2026-11-21); true with no spot on it; else false.
function Reader.DeathSkip()
    local e = OnSteps(IsDeathSkip)
    if not e then return false end
    for _, el in ipairs(Elements(e.step)) do
        if el.tag == "goto" and Reader.IsSpot(el) then
            return { mapID = el.zone, x = el.x / 100, y = el.y / 100, name = Reader.TargetName(e.step) }
        end
    end
    return true
end

-- Whether a step the guide is on says to hearth (.hs): only then may the
-- GPS use the Hearthstone, whose cooldown the guide plans around.
function Reader.Hearth() return OnSteps(IsHearth) ~= nil end

-- A grind goal of a step the guide is on (.xp, its conditions left out):
-- the level, and the XP as the guide writes it (0 the level itself, 1 or
-- more into it, under 1 a share of its bar, below 0 short of it); or nil.
function Reader.GrindGoal()
    local e = OnSteps(IsGrind)
    if e then return tonumber(e.level), tonumber(e.xp) or 0 end
end

-- Whether RestedXP would put e on its arrow, by its own rule: a spot made
-- for the arrow, or an active step's not hidden under a done line.
local function ArrowTakes(e)
    if e.hidden then return false end
    if (tonumber(e.generated) or 0) % 2 == 1 then return true end
    local step, parent = e.step, e.parent
    if not (e.arrow and type(step) == "table" and step.active) then return false end
    if type(parent) == "table" and (parent.completed or parent.skip) then return false end
    return not (e.text and e.completed)
end

local KEPT_YARDS = 60   -- a spot kept from the step before leads while the player is this near

-- Yards from the player to spot e, nil where the client cannot say.
local function YardsTo(e)
    if not (C_Map and C_Map.GetPlayerMapPosition and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, e.zone, "player")
    if not (ok and pos) then return nil end
    local _, a = C_Map.GetWorldPosFromMapPos(e.zone, pos)
    local _, b = C_Map.GetWorldPosFromMapPos(e.zone, CreateVector2D(e.x / 100, e.y / 100))
    if not (a and b) then return nil end
    local ax, ay = a:GetXY()
    local bx, by = b:GetXY()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- The world (continent instance) a map point lies on, or nil.
local function WorldOf(mapID, x, y)
    if not (mapID and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    return (C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y)))
end

-- The step's own spot on another continent than the player's: RestedXP
-- shows no arrow for it, and the GPS goes there all the same (Undercity to
-- Thousand Needles, "Go to step" too, 2026-12-04).
function Reader.FarSpot()
    local step = Reader.Step()
    local e = step and Reader.FirstSpot(step)
    if not e then return nil end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return nil end
    local here, there = WorldOf(map, pos:GetXY()), WorldOf(e.zone, e.x / 100, e.y / 100)
    return here ~= nil and there ~= nil and here ~= there and e or nil
end

-- The waypoint its arrow points at, or nil. Shown, the arrow's own: a done
-- spot stays on it while its step lasts. Switched off in its settings, the
-- one it would show. Hidden on a step with no spot of its own, the spot it
-- keeps from the step before while the player stands by it (a book in the
-- shelf there); on a step whose spot is on another continent, that spot.
function Reader.Target()
    local arrow = Reader.Arrow()
    if arrow and not arrow:IsShown() then
        local far = Reader.FarSpot()
        if far then return far end
    end
    local e = arrow and arrow.element
    if not Spot(e) then return nil end
    if arrow:IsShown() then return e end
    local rxp = RXP()
    local profile = rxp and type(rxp.settings) == "table" and rxp.settings.profile
    if not (type(profile) == "table" and profile.showEnabled) or rxp.hideArrow then return nil end
    if profile.disableArrow and ArrowTakes(e) then return e end
    local now = Reader.Step()
    local from = type(e.step) == "table" and tonumber(e.step.index)
    if not (now and from and from < (tonumber(now.index) or 0) and not Reader.FirstSpot(now)) then return nil end
    local yards = YardsTo(e)
    return yards and yards <= KEPT_YARDS and e or nil
end

-- The quest lines a step can still wait on.
local WORK = { collect = true, complete = true, accept = true, turnin = true }
local function WorkOpen(step)
    for _, el in ipairs(Elements(step)) do
        if WORK[el.tag] and not el.completed and not el.skip then return true end
    end
    return false
end

-- A step the guide left with work still open: one it gives up further on
-- (#completewith), still up, its spot reached and its arrow already on a
-- later step's (2026-11-30, a patrolling quest starter: "telling me to
-- travel to elevators when i havent even done the galak messenger quest
-- yet"). The earliest such step's first spot before e's step, or nil.
function Reader.LeftOpen(e)
    local g = Reader.Guide()
    local upto = type(e) == "table" and type(e.step) == "table" and tonumber(e.step.index)
    if not (g and upto) then return nil end
    for _, step in ipairs(g.steps or NONE) do
        local index = type(step) == "table" and tonumber(step.index)
        if index and index >= upto then return nil end
        if index and step.active and step.completewith and not step.completed and WorkOpen(step) then
            local spot = Reader.FirstSpot(step)
            if spot then return spot end
        end
    end
end

-- The step a waypoint speaks for: its own, unless that step is gone by
-- and down, then the one the guide is on (its arrow can keep such a spot).
local function WordsStep(e)
    local own = type(e) == "table" and type(e.step) == "table" and e.step or nil
    local now = Reader.Step()
    if not own then return now end
    if own.active or not now or (tonumber(own.index) or 0) >= (tonumber(now.index) or 0) then return own end
    return now
end
Reader.WordsStep = WordsStep

-- The creatures its steps name now, as its Active Targets panel lists
-- them: { name, kind = "talk" | "kill" } each, talk ones first; the
-- waypoint's step's creature leads (its panel leaves out a step's with no
-- .target).
function Reader.Targets(e)
    local rxp = RXP()
    local t = rxp and type(rxp.targeting) == "table" and rxp.targeting
    if not (t and type(t.GetCurrentTargets) == "function") then return {} end
    local talk, mobs, scan = t.GetCurrentTargets()
    local out, seen = {}, {}
    local own = Reader.TargetName(WordsStep(e))
    if own then
        seen[own] = true
        out[1] = { name = own, kind = "talk" }
    end
    local function Add(list, kind)
        for _, name in ipairs(type(list) == "table" and list or NONE) do
            if type(name) == "string" and name ~= "" and not seen[name] then
                seen[name] = true
                out[#out + 1] = { name = name, kind = kind }
            end
        end
    end
    Add(talk, "talk")
    Add(mobs, "kill")
    Add(scan, "kill")
    return out
end

-- Its Active Targets panel, and its own redraw of it (outside a fight).
-- A panel's frame: since RestedXP 4.11.40 a window widget's (.frame),
-- before it the frame itself under another name.
local function PanelFrame(window, old)
    local f = type(window) == "table" and window.frame or old
    return type(f) == "table" and type(f.Hide) == "function" and f or nil
end

function Reader.TargetPanel()
    local rxp = RXP()
    local t = rxp and type(rxp.targeting) == "table" and rxp.targeting
    return t and PanelFrame(t.activeTargetWindow, t.activeTargetFrame) or nil
end

function Reader.RedrawTargetPanel()
    local rxp = RXP()
    local t = rxp and type(rxp.targeting) == "table" and rxp.targeting
    if t and type(t.UpdateTargetFrame) == "function" then t:UpdateTargetFrame() end
end

-- What its steps say to use now, as its Active Items panel lists them:
-- { kind = "spell" | "macro" | "item", id, name, icon, macro } each, in
-- that order. A spell once known and an item while carried or worn, as
-- its panel has them, or either the guide keeps shown ("p").
local USE_ORDER = { spell = 1, macro = 2, item = 3 }
local MACRO_ICON = 134400
local function UseLess(a, b)
    if a.kind ~= b.kind then return USE_ORDER[a.kind] < USE_ORDER[b.kind] end
    if a.id and b.id and a.id ~= b.id then return a.id < b.id end
    return tostring(a.name) < tostring(b.name)
end

local function SpellKnown(id)
    if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) end
    local known = IsPlayerSpell or IsSpellKnown
    return known ~= nil and known(id) or false
end

local function SpellNameIcon(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        return info and info.name, info and info.iconID
    end
    if GetSpellInfo then
        local name, _, icon = GetSpellInfo(id)
        return name, icon
    end
end

local function Carried(id)
    local count = C_Item and C_Item.GetItemCount or GetItemCount
    if count and (count(id) or 0) > 0 then return true end
    local worn = C_Item and C_Item.IsEquippedItem or IsEquippedItem
    if worn and worn(id) then return true end
    return PlayerHasToy ~= nil and PlayerHasToy(id) or false
end

function Reader.Uses()
    local rxp = RXP()
    local out = {}
    if not rxp then return out end
    for id, arg in pairs(type(rxp.activeSpells) == "table" and rxp.activeSpells or NONE) do
        if type(id) == "number" and (arg == "p" or SpellKnown(id)) then
            local name, icon = SpellNameIcon(id)
            if name then out[#out + 1] = { kind = "spell", id = id, name = name, icon = icon } end
        end
    end
    -- A macro is kept under "icon:name", its text the value.
    for key, text in pairs(type(rxp.activeMacros) == "table" and rxp.activeMacros or NONE) do
        local icon, name
        if type(key) == "string" then icon, name = key:match("^(%d+):(.+)$") end
        if name and type(text) == "string" and text ~= "" then
            icon = tonumber(icon)
            out[#out + 1] = { kind = "macro", name = name, icon = icon and icon ~= 0 and icon or MACRO_ICON, macro = text }
        end
    end
    for id, arg in pairs(type(rxp.activeItems) == "table" and rxp.activeItems or NONE) do
        if type(id) == "number" and (arg == "p" or Carried(id)) then
            out[#out + 1] = { kind = "item", id = id, name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or nil,
                              icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or nil }
        end
    end
    table.sort(out, UseLess)
    return out
end

-- Its Active Items panel, its own redraw of it (outside a fight), and a
-- call after each of its redraws: bags, spells and steps all end in one.
function Reader.UsePanel()
    local rxp = RXP()
    return rxp and PanelFrame(rxp.activeItemWindow, rxp.activeItemFrame) or nil
end

function Reader.RedrawUsePanel()
    local rxp = RXP()
    if rxp and type(rxp.UpdateItemFrame) == "function" then rxp.UpdateItemFrame() end
end

function Reader.OnUsesChanged(fn)
    local rxp = RXP()
    if rxp and type(rxp.UpdateItemFrame) == "function" then hooksecurefunc(rxp, "UpdateItemFrame", fn) end
end

-- Called after it rebuilds its target lists.
function Reader.OnTargetsChanged(fn)
    local rxp = RXP()
    local t = rxp and type(rxp.targeting) == "table" and rxp.targeting
    if t and type(t.UpdateMacro) == "function" then hooksecurefunc(t, "UpdateMacro", fn) end
end

-- Called after its step menu's "Go to step" (the menu holds SetStep
-- itself, so a hook on SetStep misses it); false where it reads otherwise.
function Reader.OnGoToStep(fn)
    local rxp = RXP()
    local frame = rxp and type(rxp.RXPFrame) == "table" and rxp.RXPFrame
    local item = frame and type(frame.bottomMenu) == "table" and frame.bottomMenu[1]
    if not (type(item) == "table" and item.func ~= nil and item.func == rxp.SetStep) then return false end
    local go = item.func
    item.func = function(...)
        go(...)
        fn()
    end
    return true
end

function Reader.Key(e)
    local step = e.step
    return sformat("%d|%.4f|%.4f|%s", e.zone, e.x, e.y, tostring(step and step.index))
end

local function SameSpot(a, b)
    return a.zone == b.zone and math.abs(a.x - b.x) < 0.05 and math.abs(a.y - b.y) < 0.05
end

-- A loop step's circuit (#loop): its spots in order, { mapID, x, y } in
-- map fractions, from the waypoint's step or the step the guide is on;
-- nil with fewer than three.
function Reader.Circuit(e)
    local step = type(e) == "table" and type(e.step) == "table" and e.step.loop and e.step or nil
    if not step then
        local now = Reader.Step()
        step = now and now.loop and now or nil
    end
    if not step then return nil end
    local out, last = {}, nil
    for _, el in ipairs(Elements(step)) do
        if Spot(el) and not (last and SameSpot(el, last)) then
            out[#out + 1] = { mapID = el.zone, x = el.x / 100, y = el.y / 100 }
            last = el
        end
    end
    return #out >= 3 and out or nil
end

-- The guide's next waypoints after e's step, the first spot of each step
-- the guide shows: a step it hides (a loop run beside another) is none,
-- nor a spot where the last one is.
function Reader.Ahead(e, n)
    local out = {}
    local g = Reader.Guide()
    local from = e and type(e.step) == "table" and tonumber(e.step.index)
    if not (g and from and n and n > 0) then return out end
    local last = e
    for i = from + 1, #g.steps do
        local step = g.steps[i]
        local spot = not step.hidewindow and Reader.FirstSpot(step)
        if spot and not SameSpot(spot, last) then
            out[#out + 1] = spot
            last = spot
        end
        if #out >= n then break end
    end
    return out
end

-- Spells a guide casts to reach a waypoint through the air. A step that
-- says to cast one is led straight to its spot: the walk there goes down
-- and round what the guide jumps off (Walk on Air, 2026-11-21).
local GLIDES = { [1259416] = true }
local function Glides(step)
    for _, el in ipairs(Elements(step)) do
        if el.tag == "cast" and type(el.ids) == "table" then
            for _, id in ipairs(el.ids) do
                if GLIDES[id] then return true end
            end
        end
    end
    return false
end

-- The continent a map is on (the game's flight maps are per continent).
local CONTINENT = 2   -- Enum.UIMapType.Continent
local function Continent(mapID)
    local info = mapID and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    while info and (info.mapType or 0) > CONTINENT and (info.parentMapID or 0) ~= 0 do
        info = C_Map.GetMapInfo(info.parentMapID)
    end
    return info and info.mapType == CONTINENT and info.mapID or nil
end

-- The flight point a name finds on these continents, the player's side or
-- a neutral one: { mapID, x, y } in map fractions.
local FACTION = { Horde = 1, Alliance = 2 }   -- Enum.FlightPathFaction
local function FlightPoint(location, maps)
    if not (C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return nil end
    local side = FACTION[UnitFactionGroup and UnitFactionGroup("player") or ""]
    for _, map in ipairs(maps) do
        for _, node in ipairs(C_TaxiMap.GetTaxiNodesForMap(map) or NONE) do
            local name = type(node.name) == "string" and node.name:upper()
            local theirs = (node.faction or 0) ~= 0 and side and node.faction ~= side
            if name and not theirs and node.position and name:find(location, 1, true) then
                local x, y = node.position:GetXY()
                return { mapID = map, x = x, y = y, name = node.name }
            end
        end
    end
end

-- A step whose open work is a flight (".fly Thunder Bluff") leads to the
-- flight point it lands at: the master it names is one way there, not the goal.
function Reader.FlightGoal(step)
    for _, el in ipairs(Elements(step)) do
        if el.tag == "fly" and type(el.location) == "string" and not el.completed then
            local spot = Reader.FirstSpot(step)
            local here = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
            local maps = {}
            for _, m in ipairs({ Continent(spot and spot.zone) or false, Continent(here) or false }) do
                if m and m ~= maps[1] then maps[#maps + 1] = m end
            end
            local goal = FlightPoint(el.location, maps)
            if goal then
                goal.text = Reader.Clean(el.text)
                return goal
            end
        end
    end
end

-- A step whose open work is reaching a zone (".zone Stranglethorn Vale")
-- with its spot where a ride boards (the zeppelin tower) leads to where
-- that ride lands there, by any way: the tower is one way there, not the
-- goal (2026-12-07: off the wrong zeppelin at Undercity, the GPS took him
-- back to Orgrimmar's tower past the zeppelin from Undercity to Grom'gol).
function Reader.RideGoal(step)
    local API = EasyFind and EasyFind.API
    if not (API and API.HasAction("gps", "rideLanding")) then return nil end
    local here = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    for _, el in ipairs(Elements(step)) do
        if el.tag == "zone" and type(el.map) == "number" and el.map ~= here and not el.completed then
            local spot = Reader.FirstSpot(step)
            local goal = spot and API.CallAction("gps", "rideLanding",
                { mapID = spot.zone, x = spot.x / 100, y = spot.y / 100 }, el.map)
            if type(goal) == "table" and goal.mapID then
                goal.text = Reader.Clean(el.text)
                local info = C_Map.GetMapInfo and C_Map.GetMapInfo(el.map)
                goal.name = goal.name or (info and info.name)
                return goal
            end
        end
    end
end

-- A spot as the GPS takes it: the step's creature, its words, its quest
-- mark, from the step it speaks for; a flight step, the place it flies to;
-- a ride's step, where it lands.
function Reader.Dest(e)
    local step = WordsStep(e)
    -- The place, never the guide's sentence: the GPS words the way it takes
    -- ("Fly to Booty Bay" titled a walk with flights avoided, 2026-12-09).
    local fly = Reader.FlightGoal(step) or Reader.RideGoal(step)
    if fly then
        return { name = fly.name or fly.text or "", mapID = fly.mapID, x = fly.x, y = fly.y,
                 quietArrival = true, hold = true }
    end
    local npc = Reader.TargetName(step)
    local mark, quest
    for id, kind in pairs(Reader.Quests(step)) do
        if kind == "turnin" then
            mark, quest = "turnin", id
        elseif kind == "accept" and not mark then
            mark = "offer"
        end
    end
    local text = Reader.StepText(step, step == e.step and e or nil)
    local index = type(step) == "table" and tonumber(step.index)
    -- hold: the GPS stays on it till the guide moves on (GPS 1.9.0).
    return { name = npc or text or sformat(ns.L["STEP_FMT"], index or 0), npcName = npc,
             mapID = e.zone, x = e.x / 100, y = e.y / 100, step = text,
             questMark = mark, questID = quest, quietArrival = true, hold = true,
             direct = type(e.step) == "table" and Glides(e.step) or nil }
end
