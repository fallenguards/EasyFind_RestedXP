-- The extension's settings page: its switches, the GPS arrow's box among
-- them (hidden from the box's own menu, it was looked for on this page,
-- 2026-11-18), and every switch's label short enough for its row (one cut
-- to "Hide RestedXP's arrow and ta...").
local Harness = require("Harness")
local Eq, True = Harness.Eq, Harness.True

local T = {}
local LOCALES = { "enUS", "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
-- The keys a switch's label reads, and the room its row has: about 28
-- Latin letters (a cut showed at 28), a CJK or Hangul character two.
local SWITCHES = { "FOLLOW", "HIDE_ARROW", "OWN_ARROW", "BOX", "USE_ICONS", "TARGET_PAIRS", "TARGET_ICONS_ONLY",
                   "DEATH_SKIP", "GRIND_XP", "CIRCUITS", "FINISH" }
local ROOM = 28

-- The page built with a stand-in kit: its rows in order.
local function Page(ctx)
    local rows = {}
    local function Row(kind, label)
        local r = { kind = kind, label = label }
        function r.SetPoint() end
        rows[#rows + 1] = r
        return r
    end
    local kit = {}
    function kit.Title() return Row("title") end
    function kit.Checkbox(_, label, get, set, tooltip)
        local r = Row("check", label)
        r.get, r.set, r.tooltip = get, set, tooltip
        return r
    end
    function kit.Stepper(_, label) return Row("stepper", label) end
    if ctx.sections then
        function kit.Section(_, title) return Row("section", title) end
    end
    ctx.extension.settings({}, kit)
    return rows
end

local function Find(rows, label)
    for _, r in ipairs(rows) do
        if r.label == label then return r end
    end
end

function T.theGPSArrowsBox_isSwitchedOnThisPage()
    local ctx = Harness.Load()
    local box = Find(Page(ctx), "Box under the arrow")
    True(box ~= nil, "the box's switch")
    True(box.tooltip ~= nil, "saying what the box is")
    True(box.get(), "shown")
    box.set(false)
    Eq(ctx.box, false, "hidden through the GPS")
    Eq(box.get(), false, "and read back")
    box.set(true)
    Eq(box.get(), true)
end

-- Its arrow on a route of the player's own: a switch under the hide one,
-- off until set (asked for, 2026-11-20).
function T.itsArrowOnTheirOwnRoutes_isSwitchedOnThisPage()
    local ctx = Harness.Load()
    local rows = Page(ctx)
    local own = Find(rows, "Show it on your own routes")
    True(own ~= nil, "the switch")
    True(own.tooltip ~= nil, "saying both arrows show")
    Eq(own.get(), false, "off until set")
    for i, r in ipairs(rows) do
        if r == own then Eq(rows[i - 1].label, "Hide RestedXP's arrow", "under the switch it changes") end
    end
    own.set(true)
    Eq(own.get(), true)
    Eq(ctx.env.EasyFindRestedXPDB.ownArrow, true, "kept")
    own.set(false)
    Eq(ctx.env.EasyFindRestedXPDB.ownArrow, nil, "off leaves nothing saved")
end

-- The GPS's buttons under its arrow, as asked: "allow these things to be
-- configured in the rxp extension settings" (2026-11-21).
function T.theButtonsUnderTheArrow_areSwitchedOnThisPage()
    local ctx = Harness.Load()
    local rows = Page(ctx)
    for _, x in ipairs({ { label = "Items to use as icons", action = "useIcons" },
                         { label = "Two targets to a row", action = "targetPairs" } }) do
        local row = Find(rows, x.label)
        True(row ~= nil, x.label)
        True(row.tooltip ~= nil, "saying what off does")
        True(row.get(), "on as the GPS has it")
        row.set(false)
        Eq(ctx.look[x.action], false, "set through the GPS")
        Eq(row.get(), false, "and read back")
        row.set(true)
        Eq(row.get(), true)
    end
    for i, r in ipairs(rows) do
        if r.label == "Items to use as icons" then Eq(rows[i - 1].label, "Box under the arrow", "under the box's switch") end
    end
end

-- The Target buttons as icons alone: an option, off as the GPS has it.
function T.targetsAsIconsOnly_isOffUntilSwitchedOn_throughTheGPS()
    local ctx = Harness.Load()
    local rows = Page(ctx)
    local row = Find(rows, "Targets as icons only")
    True(row ~= nil and row.tooltip ~= nil, "on this page, saying where the name went")
    Eq(row.get(), false, "off as the GPS has it")
    row.set(true)
    Eq(ctx.look.targetIconsOnly, true, "set through the GPS")
    Eq(row.get(), true, "and read back")
    row.set(false)
    Eq(row.get(), false)
    for i, r in ipairs(rows) do
        if r.label == "Targets as icons only" then Eq(rows[i - 1].label, "Two targets to a row", "under the pairs switch") end
    end
    True(Find(Page(Harness.Load({ iconsOnly = false })), "Targets as icons only") == nil, "a GPS from before it: no row")
end

-- Reset to default on its page: every row back as a new install has it.
function T.resetToDefault_putsEveryRowBack_theGPSsToo()
    local ctx = Harness.Load()
    local rows = Page(ctx)
    local was = {}
    for i, r in ipairs(rows) do
        if r.kind == "check" then
            was[i] = r.get()
            r.set(not was[i])
        end
    end
    ctx.env.EasyFindRestedXPDB.ahead = 4
    ctx.extension.resetSettings()
    for i, r in ipairs(rows) do
        if r.kind == "check" then Eq(r.get(), was[i], r.label) end
    end
    Eq(Find(rows, "Targets as icons only").get(), false, "an option stays off")
    Eq(ctx.env.EasyFindRestedXPDB.ahead, nil, "steps ahead at its default")
end

function T.aGPSFromBeforeThem_showsNeither()
    local rows = Page(Harness.Load({ look = false }))
    Eq(Find(rows, "Items to use as icons"), nil)
    Eq(Find(rows, "Two targets to a row"), nil)
    True(Find(rows, "Box under the arrow") ~= nil, "the rest of the page stays")
end

function T.withoutTheGPSsBoxAction_noSwitch()
    local ctx = Harness.Load({ gps = false })
    Eq(Find(Page(ctx), "Box under the arrow"), nil)
end

-- The width a label takes, in Latin letters.
local function Width(text)
    local w = 0
    for _, code in utf8.codes(text) do
        w = w + ((code >= 0x1100 and code <= 0x11FF or code >= 0x2E80) and 2 or 1)
    end
    return w
end

function T.everySwitchLabel_fitsItsRow()
    for _, locale in ipairs(LOCALES) do
        local text = Harness.Read("Locales/" .. locale .. ".lua")
        for _, key in ipairs(SWITCHES) do
            local label = text:match('L%["' .. key .. '"%] = "(.-)"\r?\n')
            if label then
                True(Width(label) <= ROOM, locale .. " " .. key .. " is " .. Width(label) .. " wide: " .. label)
            end
        end
    end
end

-- The page in sections where the window has headings (2026-11-30: "why
-- not properly section things"); without them, the same rows in a column.
function T.thePage_isInSections()
    local ctx = Harness.Load()
    ctx.sections = true
    local order = {}
    for _, r in ipairs(Page(ctx)) do
        if r.kind == "section" then order[#order + 1] = r.label end
    end
    Eq(table.concat(order, ","), "Following,RestedXP's arrow,Under the GPS arrow,From the guide's steps")
    local plain = Harness.Load()
    local n, sectioned = 0, 0
    for _, r in ipairs(Page(plain)) do
        if r.kind == "check" or r.kind == "stepper" then n = n + 1 end
    end
    for _, r in ipairs(Page(ctx)) do
        if r.kind == "check" or r.kind == "stepper" then sectioned = sectioned + 1 end
    end
    Eq(n, sectioned, "the same controls either way")
    True(Find(Page(plain), "Stay on a step until done") ~= nil, "the hold's switch among them")
end

-- In a section, the rows of a kind stand together: its dropdowns and
-- number rows first, then its switches (2026-11-30: "why are they not
-- like all dropdowns by each other and radios by each other, for a given
-- section").
function T.inASection_theSwitchesComeAfterTheNumberRows()
    local ctx = Harness.Load()
    ctx.sections = true
    local switched
    for _, r in ipairs(Page(ctx)) do
        if r.kind == "section" then
            switched = nil
        elseif r.kind == "check" then
            switched = r.label
        elseif r.kind == "stepper" then
            Eq(switched, nil, tostring(r.label) .. " stands under a switch")
        end
    end
end

return T
