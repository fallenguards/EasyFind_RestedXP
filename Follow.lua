-- The GPS following the guide: each waypoint RestedXP's arrow points at,
-- and the guide's next few after it as stops, routed for real (walks,
-- lifts, flights, boats). A route of the player's own holds until it ends
-- or the arrow moves to another waypoint. The guide's route cleared by the
-- player, or arrived at, stays ended until the arrow moves on.
local _, ns = ...
local Reader = ns.Reader
local API = EasyFind and EasyFind.API
if not (Reader and API) then return end

local Follow = {}
ns.Follow = Follow

local mabs, tonumber, ipairs = math.abs, tonumber, ipairs
local SAME = 0.0005           -- map fractions this close are one spot
local SETTLE = 0.2            -- seconds: a burst of guide changes acts once
local AHEAD_MAX, AHEAD_DEFAULT = 5, 2

local function DB()
    EasyFindRestedXPDB = EasyFindRestedXPDB or {}
    return EasyFindRestedXPDB
end
ns.DB = DB

-- This character's trip: what was last sent, and where it ends.
local function Char()
    EasyFindRestedXPCharDB = EasyFindRestedXPCharDB or {}
    return EasyFindRestedXPCharDB
end

function Follow.On() return DB().follow ~= false end
function Follow.HidesArrow() return DB().keepArrow ~= true end
-- Its arrow beside the GPS's on a route of the player's own: off unless set.
function Follow.OwnArrow() return DB().ownArrow == true end
function Follow.Ahead()
    local n = tonumber(DB().ahead) or AHEAD_DEFAULT
    return n < 0 and 0 or n > AHEAD_MAX and AHEAD_MAX or n
end
Follow.AHEAD_MAX, Follow.AHEAD_DEFAULT = AHEAD_MAX, AHEAD_DEFAULT

-- force: send the guide's route even when it is the one sent last.
-- routed: the GPS has a route up, the guide's or the player's own.
local state = { leading = false, yielded = false, routed = false, faded = false, pending = false, panelHidden = false,
                itemsHidden = false, force = false, replayed = false }
Follow._state = state

local function Same(a, b)
    return type(a) == "table" and type(b) == "table" and a.mapID == b.mapID and a.name == b.name
        and mabs((a.x or 0) - (b.x or 0)) < SAME and mabs((a.y or 0) - (b.y or 0)) < SAME
end

-- A route the GPS has is the guide's when it ends at one of the stops sent
-- (one it cannot reach is left out of the trip).
local function Ours(dest)
    for _, s in ipairs(Char().sent or {}) do
        if Same(dest, s) then return true end
    end
    return false
end

-- RestedXP's arrow faded while the GPS has a route, the player's own too
-- unless they keep it there (two arrows at once, 2026-11-20): its own
-- drawing sets the alpha every frame, so each set is answered with 0.
local hooked, busy
local function KeepFaded(frame, alpha)
    if busy or not state.faded or not alpha or alpha <= 0 then return end
    busy = true
    frame:SetAlpha(0)
    busy = false
end

local function Fade(on)
    on = on and Follow.On() and Follow.HidesArrow() or false
    local arrow = Reader.Arrow()
    if not arrow or on == state.faded then return end
    if on and not hooked then
        hooked = true
        hooksecurefunc(arrow, "SetAlpha", KeepFaded)
    end
    state.faded = on
    busy = true
    arrow:SetAlpha(on and 0 or 1)
    busy = false
end
Follow.Fade = Fade

local function ArrowOut()
    return state.routed and (state.leading or not Follow.OwnArrow())
end

local function Plain(d)
    return { name = d.name, mapID = d.mapID, x = d.x, y = d.y, direct = d.direct }
end

local function SameList(a, b)
    if type(b) ~= "table" or #a ~= #b or a.hearth ~= b.hearth then return false end
    for i = 1, #a do
        if not Same(a[i], b[i]) or a[i].direct ~= b[i].direct then return false end
    end
    return true
end

-- The waypoint the route leads to: the guide's arrow's, or first the spot
-- of a step it left with work still open.
local function Lead()
    local e = Reader.Target()
    if e and Follow.Extra("finish") then return Reader.LeftOpen(e) or e end
    return e
end
Follow.Lead = Lead

-- The GPS made to say what the guide says now: its route sent whenever it
-- differs from the one sent last (force: even when it does not), and gone
-- while the guide has no waypoint.
function Follow.Sync(force)
    if not (Follow.On() and Reader.Ready() and API.HasAction("gps", "navigate")) then return Fade(false) end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
    force = force or state.force
    local char = Char()
    local e = Lead()
    if not e then
        if state.leading then
            state.leading, char.sent = false, nil
            API.CallAction("gps", "clear")
        end
        return Fade(ArrowOut())
    end
    local key = Reader.Key(e)
    -- A route of the player's own holds while the arrow stays on the
    -- waypoint it was on (false: none); unknown (kept from before), the
    -- one it is on now.
    if state.yielded then
        if char.heldAt == nil then char.heldAt = key end
        if key == char.heldAt then return Fade(ArrowOut()) end
        state.yielded, char.heldAt = false, nil
    end
    local list = { Reader.Dest(e) }
    if API.HasAction("gps", "navigateTrip") then
        -- After a step held open, the guide's own waypoint and on from it:
        -- the steps between are done.
        local from, n = e, Follow.Ahead()
        local arrow = Reader.Target()
        if arrow ~= e and n > 0 then
            list[#list + 1] = Reader.Dest(arrow)
            from, n = arrow, n - 1
        end
        -- Steps leading to one place (two masters' flights there) are one stop.
        for _, spot in ipairs(Reader.Ahead(from, n)) do
            local dest = Reader.Dest(spot)
            if not Same(dest, list[#list]) then list[#list + 1] = dest end
        end
    end
    -- The Hearthstone only where the guide says so: it plans around the
    -- stone's cooldown (2026-11-19: hearthed on "Travel back to Brill").
    -- Flight paths the character knows are always taken where faster: a
    -- guide written for a new character walks where an alt has the flight
    -- (2026-11-30: "i literally have the crossroads fp. what are you doing
    -- telling me to walk????").
    local hearth = Reader.Hearth() or nil
    local plain = { hearth = hearth }
    for i = 1, #list do plain[i] = Plain(list[i]) end
    if not force and SameList(plain, char.sent) then return Fade(ArrowOut()) end
    -- Kept before the call: its route can start inside it.
    local before = char.sent
    char.sent = plain
    local avoid = not hearth and { hearth = true } or nil
    local opts = { quiet = true, avoid = avoid }
    local ok
    if #list > 1 then
        ok = API.CallAction("gps", "navigateTrip", list, opts)
    else
        ok = API.CallAction("gps", "navigate", list[1], opts)
    end
    if ok then state.force = false else char.sent = before end
end

local events = CreateFrame("Frame")

-- RestedXP's own Active Targets and Active Items panels, hidden while the
-- GPS arrow carries their buttons (RestedXP shows them only outside a
-- fight), and kept hidden as RestedXP shows them again; a panel a fight
-- has locked stays as it is.
local PANELS = {
    targets = { flag = "panelHidden", find = function() return Reader.TargetPanel() end,
                redraw = function() Reader.RedrawTargetPanel() end },
    items = { flag = "itemsHidden", find = function() return Reader.UsePanel() end,
              redraw = function() Reader.RedrawUsePanel() end },
}

local function Hideable(panel)
    return not (InCombatLockdown() and panel:IsProtected())
end

local function KeepHidden(which)
    local flag = PANELS[which].flag
    return function(panel, shown)
        if shown ~= false and state[flag] and Hideable(panel) then panel:Hide() end
    end
end

local function HidePanel(which, hide)
    local p = PANELS[which]
    local panel = p.find()
    if not panel or (hide == state[p.flag] and (not hide or p.hooked == panel)) then return end
    state[p.flag] = hide
    if hide then
        if p.hooked ~= panel then
            p.hooked = panel
            hooksecurefunc(panel, "Show", KeepHidden(which))
            hooksecurefunc(panel, "SetShown", KeepHidden(which))
        end
        if Hideable(panel) then panel:Hide() end
    else
        p.redraw()
    end
end

local function TargetsKey(list)
    local parts = {}
    for i, t in ipairs(list) do parts[i] = t.kind .. ":" .. t.name end
    return table.concat(parts, "\n")
end

local function UsesKey(list)
    local parts = {}
    for i, u in ipairs(list) do
        parts[i] = u.kind .. ":" .. tostring(u.id) .. ":" .. tostring(u.name) .. ":" .. (u.macro or "")
    end
    return table.concat(parts, "\n")
end

-- Lists put back at login stand until the guide is there to say otherwise.
local function AwaitingGuide()
    if not state.replayed then return false end
    if not Reader.Guide() then return true end
    state.replayed = false
    return false
end

-- The guide's buttons belong under its own route: none on a route of the
-- player's own.
local function Guiding() return Follow.On() and not state.yielded and Reader.Ready() end

-- Its panels are out with n buttons under the arrow, and on a route of the
-- player's own as its arrow is.
local function PanelsOut(n)
    return Follow.HidesArrow() and (n > 0 or (Follow.On() and state.yielded and ArrowOut())) or false
end

-- The guide's creatures under the GPS arrow while it follows, a Target
-- button each, kept per character for a reload (Follow.Replay).
local sentTargets = ""
function Follow.SyncTargets()
    if InCombatLockdown() then return events:RegisterEvent("PLAYER_REGEN_ENABLED") end
    if AwaitingGuide() then return end
    local can = API.HasAction("gps", "setTargets")
    local list = can and Guiding() and Reader.Targets(Lead()) or {}
    local key = TargetsKey(list)
    if can and key ~= sentTargets then
        sentTargets = key
        API.CallAction("gps", "setTargets", list)
        local kept = {}
        for i, t in ipairs(list) do kept[i] = { kind = t.kind, name = t.name } end
        Char().targets = kept
    end
    HidePanel("targets", PanelsOut(#list))
end

-- What the guide's steps say to use (an item, a spell, a macro) under the
-- GPS arrow while it follows, a button each, kept as the targets are.
local sentUses = ""
function Follow.SyncUses()
    if InCombatLockdown() then return events:RegisterEvent("PLAYER_REGEN_ENABLED") end
    if AwaitingGuide() then return end
    local can = API.HasAction("gps", "setUses")
    local list = can and Guiding() and Reader.Uses() or {}
    local key = UsesKey(list)
    if can and key ~= sentUses then
        sentUses = key
        API.CallAction("gps", "setUses", list)
        local kept = {}
        for i, u in ipairs(list) do
            kept[i] = { kind = u.kind, id = u.id, name = u.name, icon = u.icon, macro = u.macro }
        end
        Char().uses = kept
    end
    HidePanel("items", PanelsOut(#list))
end

-- A reload in a fight still loads unlocked, but RestedXP's guide arrives
-- only once the lockdown has started, and the arrow's buttons are secure
-- (/efd reloadfight, 2026-11-24): at login the buttons the guide last gave
-- go back up at once; the guide's own replace them when the fight ends.
function Follow.Replay()
    if not Follow.On() then return end
    state.replayed = true
    local char = Char()
    local targets, uses = char.targets, char.uses
    if type(targets) == "table" and #targets > 0 and API.HasAction("gps", "setTargets") then
        sentTargets = TargetsKey(targets)
        API.CallAction("gps", "setTargets", targets)
        HidePanel("targets", Follow.HidesArrow())
    end
    if type(uses) == "table" and #uses > 0 and API.HasAction("gps", "setUses") then
        sentUses = UsesKey(uses)
        API.CallAction("gps", "setUses", uses)
        HidePanel("items", Follow.HidesArrow())
    end
end

-- The extras a guide's steps lay over the GPS, each on unless its switch
-- is off: a death skip's Spirit Healer, a grind's XP under the step, a
-- loop step's circuit on the maps (the last two while the guide leads).
function Follow.Extra(key) return DB()[key] ~= false end

function Follow.SetExtra(key, on)
    if on then DB()[key] = nil else DB()[key] = false end
    Follow.Sync()
    Follow.SyncExtras()
end

-- The grind's XP for the box under the arrow: toward the goal at its
-- level, else the level it is reached at; nil once there or unknown.
function Follow.GrindText()
    local level, xp = Reader.GrindGoal()
    if not level then return nil end
    local cur, max, now = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
    if issecretvalue and (issecretvalue(cur) or issecretvalue(max)) then return nil end
    if not (cur and max and now and max > 0) then return nil end
    -- The level the goal sits on: the one before it for 0 and below.
    local at = xp <= 0 and level - 1 or level
    if now < at then return ns.L["GRIND_LEVEL_FMT"]:format(now, level) end
    if now > at then return nil end
    local goal = xp == 0 and max or xp < 0 and max + xp or xp >= 1 and xp or math.floor(max * xp)
    if cur >= goal or goal <= 0 then return nil end
    local Big = BreakUpLargeNumbers or tostring
    return ns.L["GRIND_XP_FMT"]:format(Big(cur), Big(goal), math.floor(cur / goal * 100))
end

local sent = { circuit = "" }
local function CircuitKey(list)
    local parts = {}
    for i, s in ipairs(list) do parts[i] = string.format("%d:%.4f:%.4f", s.mapID, s.x, s.y) end
    return table.concat(parts, "|")
end

function Follow.SyncExtras()
    local on = Follow.On() and Reader.Ready()
    if API.HasAction("gps", "deathSkip") then
        -- true, or the Spirit Healer's spot as the guide's step gives it.
        local skip = on and Follow.Extra("deathSkip") and Reader.DeathSkip() or false
        local key = type(skip) == "table" and string.format("%d:%.4f:%.4f", skip.mapID, skip.x, skip.y) or skip
        if key ~= sent.deathSkip then
            sent.deathSkip = key
            API.CallAction("gps", "deathSkip", skip)
        end
    end
    local leading = on and state.leading
    if API.HasAction("gps", "setStatus") then
        local text = leading and Follow.Extra("grindXP") and Follow.GrindText() or nil
        if text ~= sent.status then
            sent.status = text
            API.CallAction("gps", "setStatus", text)
        end
    end
    if API.HasAction("gps", "setCircuit") then
        local list = leading and Follow.Extra("circuits") and Reader.Circuit(Lead()) or nil
        local key = list and CircuitKey(list) or ""
        if key ~= sent.circuit then
            sent.circuit = key
            API.CallAction("gps", "setCircuit", list)
        end
    end
end

-- One sync for a burst of changes, in a fight too: the GPS holds its own
-- secure buttons back there, and a route kept till the fight's end showed
-- a step the guide had left (2026-11-21). The targets wait by themselves.
function Follow.Schedule()
    if state.pending then return end
    state.pending = true
    C_Timer.After(SETTLE, function()
        state.pending = false
        Follow.Sync()
        Follow.SyncTargets()
        Follow.SyncUses()
        Follow.SyncExtras()
    end)
end

function Follow.LeadNow()
    state.yielded, Char().heldAt = false, nil
    Follow.Sync(true)
end

-- Its step menu's Go to step, the step it is on too: the guide leads again
-- once its arrow has moved.
function Follow.Picked()
    state.yielded, Char().heldAt = false, nil
    state.force = true
    Follow.Schedule()
end

function Follow.SetOn(on)
    if on then DB().follow = nil else DB().follow = false end
    if on then Follow.LeadNow() else Fade(false) end
    Follow.SyncTargets()
    Follow.SyncUses()
    Follow.SyncExtras()
end

function Follow.SetHidesArrow(on)
    if on then DB().keepArrow = nil else DB().keepArrow = true end
    Fade(ArrowOut())
    Follow.SyncTargets()
    Follow.SyncUses()
end

function Follow.SetOwnArrow(on)
    DB().ownArrow = on and true or nil
    Fade(ArrowOut())
    Follow.SyncTargets()
    Follow.SyncUses()
end

function Follow.SetAhead(n)
    DB().ahead = n ~= AHEAD_DEFAULT and n or nil
    if state.leading then Follow.LeadNow() end
end

-- Asked by the GPS before it follows a waypoint given to TomTom.
if API.RegisterAction then API.RegisterAction("restedxp", "leads", Follow.On) end

-- The player's own route: it holds until the guide's arrow moves on.
API.On("gps", "routeStarted", function(dest)
    local mine = Ours(dest)
    state.leading, state.arrived, state.routed = mine, false, true
    if not mine then
        state.yielded = true
        local e = Lead()
        Char().heldAt = e and Reader.Key(e) or false
    end
    Fade(ArrowOut())
    Follow.SyncTargets()
    Follow.SyncUses()
    Follow.SyncExtras()
end)

API.On("gps", "arrived", function() state.arrived = true end)

-- A route over: the player's own, the guide leads again; the guide's
-- cleared by the player, held at its waypoint as a route of their own is,
-- led again once the arrow moves on or a step is picked (it came straight
-- back: "if i'm trying to clear the route, i don't want it immediately
-- back", 2026-12-09; left off for good it read as broken, 2026-11-18); the
-- guide's arrived at, not again for that waypoint.
API.On("gps", "routeCleared", function()
    local theirs, arrived, leading = state.yielded, state.arrived, state.leading
    state.leading, state.yielded, state.arrived, state.routed = false, false, false, false
    Fade(false)
    Follow.SyncExtras()
    if theirs then
        Char().heldAt = nil
        state.force = true
        Follow.Schedule()
    elseif leading and not arrived then
        local e = Lead()
        state.yielded = true
        Char().heldAt = e and Reader.Key(e) or false
        Fade(ArrowOut())
    end
end)

-- RestedXP shows or hides the arrow as it picks a waypoint, and sets the
-- waypoint after the show: each show or hide is a look once it settles (a
-- sync of the route already sent does nothing).
local function Hook()
    local arrow = Reader.Arrow()
    if not arrow then return end
    hooksecurefunc(arrow, "SetShown", Follow.Schedule)
    hooksecurefunc(arrow, "Show", Follow.Schedule)
    hooksecurefunc(arrow, "Hide", Follow.Schedule)
    Reader.OnTargetsChanged(Follow.Schedule)
    Reader.OnUsesChanged(Follow.SyncUses)
    Reader.OnGoToStep(Follow.Picked)
    local AceEvent = LibStub and LibStub("AceEvent-3.0", true)
    if AceEvent then
        local listener = {}
        AceEvent:Embed(listener)
        listener:RegisterMessage("RXPGuidesV2_UpdateActiveSteps", Follow.Schedule)
        listener:RegisterMessage("RXPGuidesV2_GuideStepsChanged", Follow.Schedule)
    end
end

events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_UNGHOST")
events:RegisterEvent("PLAYER_ALIVE")
-- A grind's XP under the step, as it grows.
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then return Follow.SyncExtras() end
    if event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        state.pending = false
        Follow.Sync()
        Follow.SyncTargets()
        Follow.SyncUses()
        Follow.SyncExtras()
        return
    end
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        if not Reader.Ready() then return end
        Hook()
        -- A route kept from before the reload: the player's holds; the
        -- guide's is sent again, planned as this version plans it (one
        -- kept from an older one walked on past the guide's stop).
        Char().key = nil   -- a save from before the route was compared whole
        local dest = API.CallAction("gps", "destination")
        if dest then
            state.leading = Ours(dest)
            state.yielded = not state.leading
            if state.leading then state.force = true end
        end
        state.routed = dest ~= nil
        if state.leading then Follow.Replay() end
        Fade(ArrowOut())
    elseif not (state.leading or state.yielded) then
        -- Back from the dead: the corpse run ended the guide's route.
        state.force = true
    end
    Follow.Schedule()
end)
