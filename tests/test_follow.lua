-- Follow.lua: the GPS following the guide, giving way to the player's own
-- routes, and RestedXP's arrow faded while the GPS leads.
local Harness = require("Harness")
local Eq, True = Harness.Eq, Harness.True

local T = {}

local function Last(ctx) return ctx.navigated[#ctx.navigated] end

function T.atLogin_theGPSLeadsToTheWaypoint_andTheNextTwo()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    Eq(#ctx.navigated, 1)
    local sent = Last(ctx)
    Eq(sent.action, "navigateTrip")
    Eq(#sent.dest, 3, "the waypoint and the next two")
    Eq(sent.dest[1].name, "Farmer Furlbrow")
    Eq(sent.dest[3].name, "Travel to Saldean's Farm")
    True(sent.opts.quiet, "the GPS window is not opened")
    Eq(ctx.arrow.alpha, 0, "its arrow faded while the GPS leads")
    ctx.arrow:SetAlpha(1)
    Eq(ctx.arrow.alpha, 0, "its own drawing does not bring it back")
end

-- The Hearthstone only where the guide says to hearth (2026-11-19: the
-- GPS hearthed on "Travel back to Brill", whose cooldown the guide plans
-- around): every route leaves it out until a step the guide is on says
-- .hs, and that change alone sends the same spots again.
function T.theHearthstone_onlyWhereTheGuideSaysToHearth()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    True(Last(ctx).opts.avoid and Last(ctx).opts.avoid.hearth, "left out")
    local sent = #ctx.navigated
    local step = ctx.guide.steps[1]
    local hs = { tag = "hs", text = "Hearth to Brill", step = step }
    step.elements[#step.elements + 1] = hs
    ctx.Message("RXPGuidesV2_GuideStepsChanged")
    ctx.Settle()
    Eq(#ctx.navigated, sent + 1, "the same spots sent again")
    Eq(Last(ctx).opts.avoid, nil, "the guide says to hearth: the GPS may")
    hs.completed = true
    ctx.Message("RXPGuidesV2_GuideStepsChanged")
    ctx.Settle()
    True(Last(ctx).opts.avoid and Last(ctx).opts.avoid.hearth, "hearthed: left out again")
end

-- Flight paths the character knows are never left out (Forever,
-- 2026-11-30: a guide for a new character walked an alt from Orgrimmar to
-- the Crossroads, whose flight it had: "i literally have the crossroads fp.
-- what are you doing telling me to walk????"). Only the Hearthstone waits
-- for the guide's word.
function T.flightPaths_areNeverLeftOut_onlyTheHearthstone()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    local avoid = Last(ctx).opts.avoid
    True(avoid and avoid.hearth, "the Hearthstone left out")
    Eq(avoid.taxi, nil, "a flight path the GPS may take")
    local step = ctx.guide.steps[1]
    step.elements[#step.elements + 1] = { tag = "hs", text = "Hearth to Brill", step = step }
    ctx.Message("RXPGuidesV2_GuideStepsChanged")
    ctx.Settle()
    Eq(Last(ctx).opts.avoid, nil, "the guide says to hearth: nothing left out")
end

-- "Jump off the mountain and use Walk on Air to fly towards the waypoint"
-- (Forever, 2026-11-21): the GPS planned the walk down and round, its
-- arrow away from its beacon. A step that casts a glide is led straight.
function T.aStepThatGlidesToItsSpot_isLedStraight()
    local ctx = Harness.Load()
    ctx.Point(3)
    ctx.Login()
    Eq(Last(ctx).dest[1].direct, nil, "a walk as ever")
    local sent = #ctx.navigated
    local step = ctx.guide.steps[3]
    step.elements[#step.elements + 1] = { tag = "cast", ids = { 1259416 }, step = step }
    ctx.Message("RXPGuidesV2_GuideStepsChanged")
    ctx.Settle()
    Eq(#ctx.navigated, sent + 1, "the same spot sent again")
    Eq(Last(ctx).dest[1].direct, true, "straight this time")
    Eq(Last(ctx).dest[2].direct, nil, "the stops after keep their walks")
    local other = Harness.Load()
    local walked = other.guide.steps[3]
    walked.elements[#walked.elements + 1] = { tag = "cast", ids = { 8690 }, step = walked }
    other.Point(3)
    other.Login()
    Eq(Last(other).dest[1].direct, nil, "another spell cast at a spot: walked to")
end

function T.eachNewWaypoint_isLedTo_once()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.Point(1)
    ctx.Settle()
    Eq(#ctx.navigated, 1, "the same waypoint: no new route")
    ctx.Point(2)
    ctx.Settle()
    Eq(#ctx.navigated, 2)
    Eq(Last(ctx).dest[1].name, "Verna Furlbrow")
end

-- Their own route holds while the arrow stays on its waypoint; the next
-- waypoint takes the GPS back (2026-11-18).
function T.aRouteOfThePlayersOwn_holdsUntilTheArrowMovesOn()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.PlayerRoute("Booty Bay")
    Eq(ctx.arrow.alpha, 0, "their route: the GPS arrow alone")
    ctx.Point(1)
    ctx.Settle()
    Eq(#ctx.navigated, 1, "the same waypoint: their route holds")
    ctx.Point(2)
    ctx.Settle()
    Eq(#ctx.navigated, 2, "the next waypoint: the guide's again")
    Eq(Last(ctx).dest[1].name, "Verna Furlbrow")
    Eq(ctx.arrow.alpha, 0, "and it leads")
end

function T.aRouteOfThePlayersOwnEnded_theGuidesAgain()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.PlayerRoute("Booty Bay")
    ctx.ClearRoute()
    ctx.Settle()
    Eq(#ctx.navigated, 2, "their route over: the same waypoint led again")
    Eq(Last(ctx).dest[1].name, "Farmer Furlbrow")
end

-- Both arrows showed on a route of the player's own, each its own way
-- (Forever, 2026-11-20): one arrow while the GPS has any route, RestedXP's
-- back once it has none.
function T.aRouteOfThePlayersOwn_showsOneArrow()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.PlayerRoute("Booty Bay")
    ctx.Point(1)
    ctx.Settle()
    Eq(ctx.arrow.alpha, 0, "held on the same waypoint: still the GPS arrow alone")
    ctx.arrow:SetAlpha(1)
    Eq(ctx.arrow.alpha, 0, "its own drawing does not bring it back")
    ctx.holdStart = true
    ctx.ClearRoute()
    Eq(ctx.arrow.alpha, 1, "no route: its arrow its own")
    local kept = Harness.Load()
    kept.gps.dest = { name = "Booty Bay", mapID = 1434, x = 0.4, y = 0.7 }
    kept.Point(1)
    kept.Login()
    Eq(kept.arrow.alpha, 0, "their route kept over a reload: the same")
    local off = Harness.Load()
    off.ns.Follow.SetOn(false)
    off.Point(1)
    off.Login()
    off.PlayerRoute("Booty Bay")
    Eq(off.arrow.alpha, 1, "following off: its arrow is never touched")
end

-- Kept there by its switch: both on a route of the player's own, the GPS
-- arrow alone on the guide's; the switch acts at once.
function T.itsArrowKeptOnTheirOwnRoutes_showsBothThere()
    local ctx = Harness.Load()
    ctx.ns.Follow.SetOwnArrow(true)
    ctx.Point(1)
    ctx.Login()
    Eq(ctx.arrow.alpha, 0, "the guide's route: the GPS arrow alone")
    ctx.PlayerRoute("Booty Bay")
    Eq(ctx.arrow.alpha, 1, "their route: its arrow too")
    ctx.ns.Follow.SetOwnArrow(false)
    Eq(ctx.arrow.alpha, 0, "switched off on their route: out at once")
    ctx.ns.Follow.SetOwnArrow(true)
    Eq(ctx.arrow.alpha, 1, "and back")
    ctx.Point(2)
    ctx.Settle()
    Eq(ctx.arrow.alpha, 0, "the guide leads again: the GPS arrow alone")
end

-- Started while the arrow showed nothing: its first waypoint takes over.
function T.aRouteOfThePlayersOwn_withNoWaypointShown()
    local ctx = Harness.Load()
    ctx.Login()
    ctx.PlayerRoute("Booty Bay")
    ctx.Point(1)
    ctx.Settle()
    Eq(#ctx.navigated, 1)
end

-- The guide's route cleared by the player stays cleared for that waypoint
-- ("if i'm trying to clear the route, i don't want it immediately back",
-- 2026-12-09); the guide's next waypoint leads again, so following is never
-- left off for good (that read as broken, 2026-11-18), and a step picked
-- leads at once.
function T.aGuideRouteThePlayerCleared_staysClearedTillTheGuideMoves()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.ClearRoute()
    ctx.Settle()
    Eq(#ctx.navigated, 1, "not led straight back")
    ctx.Point(1)
    ctx.Settle()
    Eq(#ctx.navigated, 1, "the same waypoint stays cleared")
    ctx.Point(2)
    ctx.Settle()
    Eq(#ctx.navigated, 2, "the next one leads again")
end

function T.aClearedGuideRoute_aStepPicked_leadsAtOnce()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.ClearRoute()
    ctx.Settle()
    ctx.ns.Follow.Picked()
    ctx.Settle()
    Eq(#ctx.navigated, 2, "a step picked")
end

-- Arrived at, the route the GPS clears itself stays ended for that waypoint.
function T.aGuideRouteArrivedAt_isNotStartedAgain()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.FireGPS("arrived", ctx.gps.dest)
    ctx.ClearRoute()
    ctx.Point(1)
    ctx.Settle()
    Eq(#ctx.navigated, 1, "the same waypoint stays ended")
    ctx.Point(2)
    ctx.Settle()
    Eq(#ctx.navigated, 2, "the next one leads again")
end

function T.leadNow_leadsAgain()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.ClearRoute()
    ctx.ns.Follow.LeadNow()
    Eq(#ctx.navigated, 2)
end

-- Its log on Forever (2026-11-18): the player's own route held, its arrow
-- on a done spot of the step before, Lead now sent nothing.
function T.leadNow_overTheirRoute_toADoneSpotOnTheArrow()
    local ctx = Harness.Load()
    ctx.gps.dest = { name = "The Glowing Shard", mapID = 1413, x = 0.482, y = 0.328 }
    ctx.Point(1)
    ctx.guide.steps[1].elements[1].completed = true
    ctx.Login()
    Eq(#ctx.navigated, 0, "their route kept: it holds on this waypoint")
    ctx.ns.Follow.LeadNow()
    Eq(#ctx.navigated, 1)
    Eq(Last(ctx).dest[1].name, "Farmer Furlbrow")
end

-- Its arrow kept a spot of the step before while the guide went on to one
-- with none (the book's shelf by Carolai Anise, Forever, 2026-11-18): the
-- GPS goes there with the guide's step's words, sent anew as they change.
function T.aSpotOfAStepGoneBy_speaksForTheStepTheGuideIsOn()
    local ctx = Harness.Load()
    ctx.Point(3)
    ctx.Login()
    Eq(Last(ctx).dest[1].name, "Travel to Saldean's Farm")
    for k, step in ipairs(ctx.guide.steps) do step.active = k == 4 end
    ctx.rxpData.currentStep = 4
    ctx.Message("RXPGuidesV2_GuideStepsChanged")
    ctx.Settle()
    Eq(#ctx.navigated, 2, "the same spot, new words: sent again")
    local d = Last(ctx).dest[1]
    Eq(d.name, "Collect Okra", "the step the guide is on")
    True(math.abs(d.x - 0.5604) < 1e-9, "at the spot its arrow kept")
    Eq(Last(ctx).dest[2].name, "Gryan Stoutmantle", "the stops after keep their own")
end

-- Step 40, "Loot the Book in the shelf", has no spot and its arrow hides,
-- keeping step 39's by the shelf (its log, Forever, 2026-11-18): the
-- player standing there is led there with step 40's words; away from it,
-- nothing (a hearth step must not lead back to the last quest).
function T.aStepWithNoSpot_keepsTheSpotBefore_whileThePlayerStandsByIt()
    local ctx = Harness.Load()
    ctx.rxp.settings = { profile = { showEnabled = true } }
    ctx.player = { map = 1436, x = 0.5600, y = 0.3120 }
    ctx.Point(3)
    ctx.Login()
    ctx.Point(4)
    ctx.Settle()
    Eq(ctx.cleared, nil, "not taken away")
    Eq(#ctx.navigated, 2)
    Eq(Last(ctx).dest[1].name, "Collect Okra", "the words of the step it is on")
    True(math.abs(Last(ctx).dest[1].x - 0.5604) < 1e-9, "at the spot kept")
    local away = Harness.Load()
    away.rxp.settings = { profile = { showEnabled = true } }
    away.player = { map = 1436, x = 0.30, y = 0.80 }
    away.Point(3)
    away.Login()
    away.Point(4)
    away.Settle()
    Eq(away.cleared, 1, "far from it: the route goes")
end

-- Go to step on the step it is on put nothing right (2026-11-18): a pick
-- in its step menu leads again, over a route of the player's own too.
function T.goToStep_theStepItIsOn_leadsAgain()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.GoToStep(1)
    ctx.Settle()
    Eq(#ctx.navigated, 2, "the same step: led again")
    Eq(ctx.setStep, 1, "its own step change ran first")
    ctx.PlayerRoute("Booty Bay")
    ctx.GoToStep(1)
    ctx.Settle()
    Eq(#ctx.navigated, 3, "over their route")
    Eq(Last(ctx).dest[1].name, "Farmer Furlbrow")
    ctx.GoToStep(2)
    ctx.Settle()
    Eq(Last(ctx).dest[1].name, "Verna Furlbrow", "another step: led there")
end

-- The guide's step on another continent (Forever, 2026-12-04: in Undercity,
-- the step in Thousand Needles): RestedXP shows no arrow for it, and the
-- GPS was sent nothing, Go to step neither. Its spot is led to across the
-- sea; on this continent a hidden arrow leads nowhere, as before.
function T.aStepOnAnotherContinent_isLedTo_byGoToStepToo()
    local ctx = Harness.Load()
    ctx.player = { map = 18, x = 0.60, y = 0.60 }
    ctx.continent = { [1436] = 1 }
    ctx.Point(2)
    ctx.arrow:Hide()
    ctx.Login()
    Eq(#ctx.navigated, 1, "led at login")
    local d = Last(ctx).dest
    True(math.abs((d[1] or d).x - 0.5992) < 1e-9, "to its step's spot")
    ctx.PlayerRoute("Booty Bay")
    ctx.ClearRoute()
    ctx.GoToStep(5)
    ctx.arrow:Hide()
    ctx.Settle()
    d = Last(ctx).dest
    True(math.abs((d[1] or d).x - 0.5632) < 1e-9, "Go to step: that step's spot")
    local here = Harness.Load()
    here.player = { map = 1436, x = 0.30, y = 0.80 }
    here.Point(2)
    here.arrow:Hide()
    here.Login()
    Eq(#here.navigated, 0, "the same continent, no arrow: no route")
end

-- A step with no waypoint and none kept: the guide's route goes, so the
-- GPS never points at a step the guide has left.
function T.aStepWithNoWaypoint_takesTheGuidesRouteAway()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.Point(4)
    ctx.Settle()
    Eq(ctx.cleared, 1, "the route cleared")
    Eq(#ctx.navigated, 1, "and nothing sent")
    Eq(ctx.arrow.alpha, 1, "its arrow its own")
    ctx.Point(5)
    ctx.Settle()
    Eq(#ctx.navigated, 2, "the next waypoint leads")
    Eq(Last(ctx).action, "navigate", "the guide's last: one stop")
    Eq(Last(ctx).dest.name, "Gryan Stoutmantle")
    local theirs = Harness.Load()
    theirs.Point(1)
    theirs.Login()
    theirs.PlayerRoute("Booty Bay")
    theirs.Point(4)
    theirs.Settle()
    Eq(theirs.cleared, nil, "a route of the player's own is never cleared")
end

function T.switchedOff_nothingIsLed_andItsArrowStays()
    local ctx = Harness.Load()
    ctx.ns.Follow.SetOn(false)
    ctx.Point(1)
    ctx.Login()
    Eq(#ctx.navigated, 0)
    Eq(ctx.arrow.alpha, 1)
end

function T.keepingItsArrow_leavesItShown()
    local ctx = Harness.Load()
    ctx.ns.Follow.SetHidesArrow(false)
    ctx.Point(1)
    ctx.Login()
    Eq(#ctx.navigated, 1)
    Eq(ctx.arrow.alpha, 1)
end

function T.noWaypointsAhead_orAnOlderGPS_oneDestination()
    local ctx = Harness.Load()
    ctx.ns.Follow.SetAhead(0)
    ctx.Point(1)
    ctx.Login()
    Eq(Last(ctx).action, "navigate")
    Eq(Last(ctx).dest.name, "Farmer Furlbrow")
    local old = Harness.Load({ trip = false })
    old.Point(1)
    old.Login()
    Eq(Last(old).action, "navigate")
end

-- A step done in a fight: the GPS showed it until the fight ended, the
-- guide already on the next (Forever, 2026-11-21). The route follows in
-- the fight; only the target buttons wait for its end.
function T.inAFight_theRouteFollowsTheGuide()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.combat = true
    ctx.Point(2)
    ctx.Settle()
    Eq(#ctx.navigated, 2, "led on in the fight")
    Eq(Last(ctx).dest[1].name, "Verna Furlbrow")
    Eq(ctx.arrow.alpha, 0, "its arrow still out")
    ctx.combat = false
    ctx.Fire("PLAYER_REGEN_ENABLED")
    Eq(#ctx.navigated, 2, "nothing sent twice at its end")
    local login = Harness.Load()
    login.combat = true
    login.Point(1)
    login.Login()
    Eq(#login.navigated, 1, "logged in mid-fight: led at once")
end

function T.dead_theGPSsCorpseRunIsLeftAlone()
    local ctx = Harness.Load()
    ctx.dead = true
    ctx.Point(1)
    ctx.Login()
    Eq(#ctx.navigated, 0)
    ctx.dead = false
    ctx.Fire("PLAYER_ALIVE")
    ctx.Settle()
    Eq(#ctx.navigated, 1, "alive: the guide again")
end

function T.aRouteKeptOverAReload_isKnownAsTheGuides()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    local char = ctx.env.EasyFindRestedXPCharDB
    local after = Harness.Load()
    after.env.EasyFindRestedXPCharDB = char
    after.gps.dest = ctx.gps.dest
    after.Point(1)
    after.Login()
    -- Sent again as this version plans it: one kept from an older version
    -- walked on past the guide's stop for the rest of the session.
    Eq(#after.navigated, 1, "the guide's kept route sent again")
    Eq(Last(after).dest[1].name, "Farmer Furlbrow")
    Eq(after.arrow.alpha, 0, "and it leads")
    local theirs = Harness.Load()
    theirs.gps.dest = { name = "Booty Bay", mapID = 1434, x = 0.4, y = 0.7 }
    theirs.Point(1)
    theirs.Login()
    Eq(#theirs.navigated, 0, "a route of their own kept: it holds on the same waypoint")
    theirs.Point(2)
    theirs.Settle()
    Eq(#theirs.navigated, 1, "the next waypoint takes over")
end

-- The waypoint their route held at is kept over a reload.
function T.aRouteOfThePlayersOwn_holdsOverAReload()
    local ctx = Harness.Load()
    ctx.Point(1)
    ctx.Login()
    ctx.PlayerRoute("Booty Bay")
    local after = Harness.Load()
    after.env.EasyFindRestedXPCharDB = ctx.env.EasyFindRestedXPCharDB
    after.gps.dest = ctx.gps.dest
    after.Login()
    after.Point(1)
    after.Settle()
    Eq(#after.navigated, 0, "the arrow back on the same waypoint: theirs holds")
    after.Point(2)
    after.Settle()
    Eq(#after.navigated, 1)
end

function T.withoutTheGPS_orAnUnreadableRestedXP_nothingIsLed()
    local ctx = Harness.Load({ gps = false })
    ctx.Point(1)
    ctx.Login()
    Eq(#ctx.navigated, 0)
    local broken = Harness.Load({ broken = true })
    broken.Point(1)
    broken.Login()
    Eq(#broken.navigated, 0)
end

-- Its Active Targets under the GPS arrow, its own panel hidden with its
-- arrow meanwhile (2026-11-18). On step 3, which names no creature of its
-- own (test_reader covers a step's own leading the list).
function T.itsTargets_goUnderTheGPSArrow_itsPanelHidden()
    local ctx = Harness.Load()
    ctx.Point(3)
    ctx.Login()
    ctx.SetTargets({ "Bareth Dawnstone" }, { "Scarlet Warrior" })
    ctx.Settle()
    Eq(#ctx.targets, 2)
    Eq(ctx.targets[1].name, "Bareth Dawnstone")
    Eq(ctx.targets[1].kind, "talk")
    Eq(ctx.targets[2].kind, "kill")
    Eq(ctx.panel.shown, false, "its panel hidden")
    ctx.rxp.targeting:UpdateTargetFrame()
    Eq(ctx.panel.shown, false, "and kept so when it redraws")
    local sets = ctx.targetSets
    ctx.SetTargets({ "Bareth Dawnstone" }, { "Scarlet Warrior" })
    ctx.Settle()
    Eq(ctx.targetSets, sets, "the same creatures: nothing sent again")
    ctx.SetTargets({}, {})
    ctx.Settle()
    Eq(#ctx.targets, 0, "none left: the buttons go")
    Eq(ctx.panel.shown, true, "and its panel is its own again")
end

-- RestedXP before 4.11.40 kept its panels' frames under other names: a
-- client still on it hides them all the same (the new names found nothing
-- and the panel stayed up beside the arrow's buttons, 2026-11-24).
function T.itsPanels_underTheirOlderNames_hideToo()
    local ctx = Harness.Load({ oldPanels = true })
    ctx.Point(3)
    ctx.Login()
    ctx.SetTargets({ "Bareth Dawnstone" }, {})
    ctx.Settle()
    Eq(ctx.panel.shown, false, "its targets panel hidden")
    ctx.rxp.targeting:UpdateTargetFrame()
    Eq(ctx.panel.shown, false, "and kept so when it redraws")
end

function T.keepingItsArrow_keepsItsPanel_followingOff_noButtons()
    local ctx = Harness.Load()
    ctx.Point(3)
    ctx.Login()
    ctx.ns.Follow.SetHidesArrow(false)
    ctx.SetTargets({}, { "Scarlet Warrior" })
    ctx.Settle()
    Eq(#ctx.targets, 1, "the buttons still")
    Eq(ctx.panel.shown, true, "its panel kept")
    ctx.ns.Follow.SetOn(false)
    Eq(#ctx.targets, 0, "following off: no buttons")
end

function T.inAFight_theTargetsWaitForItsEnd()
    local ctx = Harness.Load()
    ctx.Point(3)
    ctx.Login()
    ctx.combat = true
    ctx.SetTargets({}, { "Scarlet Warrior" })
    ctx.Settle()
    Eq(ctx.targets, nil, "nothing in the fight")
    ctx.combat = false
    ctx.Fire("PLAYER_REGEN_ENABLED")
    Eq(#ctx.targets, 1)
    Eq(ctx.panel.shown, false)
end

-- A route of the player's own: no guide button under the arrow, and the
-- guide's panels out as its arrow is. With its arrow kept on such routes
-- its panels stay; under the arrow again once the guide leads.
function T.aRouteOfThePlayersOwn_hasNoGuideButtons_itsPanelsOutWithItsArrow()
    local ctx = Harness.Load()
    ctx.Point(3)
    ctx.Login()
    ctx.SetTargets({}, { "Scarlet Warrior" })
    ctx.rxp.activeItems[6948] = "p"
    ctx.rxp.UpdateItemFrame()
    ctx.Settle()
    Eq(#ctx.targets, 1)
    Eq(#ctx.uses, 1)
    ctx.PlayerRoute("Priest Trainer")
    Eq(#ctx.targets, 0, "no guide creature under the arrow to the trainer")
    Eq(#ctx.uses, 0, "nor its things to use")
    Eq(ctx.panel.shown, false, "its targets panel out, as its arrow is")
    Eq(ctx.itemPanel.shown, false, "its items panel too")
    ctx.ns.Follow.SetOwnArrow(true)
    Eq(ctx.panel.shown, true, "its arrow kept on their routes: its panels with it")
    Eq(ctx.itemPanel.shown, true)
    ctx.ns.Follow.SetOwnArrow(false)
    Eq(ctx.panel.shown, false, "switched off: out at once")
    Eq(ctx.itemPanel.shown, false)
    ctx.SetTargets({}, { "Scarlet Warrior", "Lashtail Raptor" })
    ctx.Settle()
    Eq(#ctx.targets, 0, "a new step's list waits too")
    Eq(ctx.panel.shown, false, "and its panel stays out as RestedXP draws it again")
    ctx.ClearRoute()
    ctx.Settle()
    Eq(#ctx.targets, 2, "the guide leads again: back")
    Eq(#ctx.uses, 1)
    Eq(ctx.panel.shown, false)
end

-- A reload in a fight still loads unlocked, but RestedXP's guide arrives
-- only after the lockdown starts (/efd reloadfight, 2026-11-24): its own
-- panel stood in for the arrow's buttons until the fight ended. The
-- buttons the guide last gave go back up at login, its panel hidden.
local function ReloadAfterTargets()
    local first = Harness.Load()
    first.Point(3)
    first.Login()
    first.SetTargets({ "Bareth Dawnstone" }, { "Scarlet Warrior" })
    first.Settle()
    local ctx = Harness.Load({ char = first.env.EasyFindRestedXPCharDB })
    ctx.gps.dest = first.gps.dest
    ctx.rxp.currentGuide = nil   -- not loaded yet at login
    return ctx
end

function T.aReloadInAFight_putsTheLastTargetsBackAtLogin()
    local ctx = ReloadAfterTargets()
    ctx.Login()
    ctx.combat = true   -- the lockdown, right after the load
    Eq(#ctx.targets, 2, "the buttons back before the lockdown")
    Eq(ctx.targets[1].name, "Bareth Dawnstone")
    Eq(ctx.targets[2].kind, "kill")
    Eq(ctx.panel.shown, false, "its panel hidden")
    ctx.rxp.targeting:UpdateTargetFrame()
    Eq(ctx.panel.shown, false, "and kept hidden in the fight: nothing of it locked")
    -- The guide arrives in the fight; its own list once the fight ends.
    ctx.rxp.currentGuide = ctx.guide
    ctx.Point(3)
    ctx.SetTargets({}, { "Scarlet Warrior" })
    ctx.Settle()
    Eq(#ctx.targets, 2, "nothing changes in the fight")
    ctx.combat = false
    ctx.Fire("PLAYER_REGEN_ENABLED")
    Eq(#ctx.targets, 1, "the guide's own after it")
    Eq(ctx.targets[1].name, "Scarlet Warrior")
end

function T.aReloadOnTheGuidesRoute_only()
    local ctx = ReloadAfterTargets()
    ctx.gps.dest = { name = "Somewhere of mine", mapID = 1429, x = 0.1, y = 0.1 }
    ctx.Login()
    Eq(ctx.targets, nil, "the player's own route: nothing put back")
end

function T.aLockedPanel_isLeftAsItIs_inAFight()
    local ctx = ReloadAfterTargets()
    ctx.Login()
    ctx.combat, ctx.panel.protected = true, true
    ctx.panel.shown = true
    ctx.rxp.targeting:UpdateTargetFrame()
    Eq(ctx.panel.shown, true, "no Hide on a panel the fight locked")
end

-- A step the guide leaves before it is done (#completewith): a patrolling
-- quest starter by the road, its spot reached, its arrow already on the
-- travel step after it (Forever, 2026-11-30: "telling me to travel to
-- elevators when i havent even done the galak messenger quest yet"). The
-- route stays at its spot with its words until it is done or ticked off.
local function LeftOpenAtStepTwo(ctx)
    local steps = ctx.guide.steps
    steps[2].completewith = "Farm"
    ctx.Point(3)
    steps[2].active = true
    ctx.Login()
end

function T.aStepLeftWithWorkOpen_holdsTheRoute()
    local ctx = Harness.Load()
    LeftOpenAtStepTwo(ctx)
    local d = Last(ctx).dest[1]
    Eq(d.name, "Verna Furlbrow", "the step left open, not the travel after it")
    True(math.abs(d.x - 0.5992) < 1e-9, "at its own spot")
    Eq(Last(ctx).dest[2].name, "Travel to Saldean's Farm", "then the guide's own waypoint")
    Eq(Last(ctx).dest[3].name, "Gryan Stoutmantle", "and on from it")
    Eq(#Last(ctx).dest, 3, "as many stops as before")
end

function T.onceItIsDone_orTickedOff_theGuidesWaypointLeads()
    local ctx = Harness.Load()
    LeftOpenAtStepTwo(ctx)
    for _, e in ipairs(ctx.guide.steps[2].elements) do
        if e.tag == "accept" then e.completed = true end
    end
    ctx.Message("RXPGuidesV2_UpdateActiveSteps")
    ctx.Settle()
    Eq(Last(ctx).dest[1].name, "Travel to Saldean's Farm", "its quest line done")
    local ticked = Harness.Load()
    LeftOpenAtStepTwo(ticked)
    ticked.guide.steps[2].completed = true
    ticked.Message("RXPGuidesV2_UpdateActiveSteps")
    ticked.Settle()
    Eq(Last(ticked).dest[1].name, "Travel to Saldean's Farm", "ticked off")
end

function T.switchedOff_theRouteGoesWhereTheGuideDoes()
    local ctx = Harness.Load()
    LeftOpenAtStepTwo(ctx)
    ctx.ns.Follow.SetExtra("finish", false)
    Eq(Last(ctx).dest[1].name, "Travel to Saldean's Farm", "at once")
    ctx.ns.Follow.SetExtra("finish", true)
    Eq(Last(ctx).dest[1].name, "Verna Furlbrow")
end

-- Only a step the guide gives up further on is held: one it keeps beside
-- the next (#sticky) is the guide's own to come back to, and one with no
-- quest line open (a travel step) has nothing to wait for.
function T.aStepTheGuideKeeps_orOneWithNothingOpen_isNotHeld()
    local kept = Harness.Load()
    kept.Point(3)
    kept.guide.steps[2].active = true
    kept.Login()
    Eq(Last(kept).dest[1].name, "Travel to Saldean's Farm", "no completewith on it")
    local travel = Harness.Load()
    travel.guide.steps[3].completewith = "next"
    travel.Point(5)
    travel.guide.steps[3].active = true
    travel.Login()
    Eq(Last(travel).dest.name, "Gryan Stoutmantle", "a travel step left behind (the last stop: one destination)")
end

-- Its creature stays under the arrow with it.
function T.theStepHeld_namesItsCreature()
    local ctx = Harness.Load()
    LeftOpenAtStepTwo(ctx)
    local e = ctx.ns.Follow.Lead()
    Eq(e.step.index, 2)
    Eq(ctx.ns.Reader.Targets(e)[1].name, "Verna Furlbrow")
end


-- Hearthed to Ratchet to fly on to Thunder Bluff (Forever, 2026-12-03):
-- the guide's two flight steps named Gadgetzan's master and Camp Taurajo's,
-- and the GPS flew to each in turn. A flight step leads where it flies.
local function Vec(x, y) return { GetXY = function() return x, y end } end
function T.flightSteps_leadWhereTheyFly_asOneStop()
    local ctx = Harness.Load()
    local KALIMDOR, TANARIS, BARRENS = 1414, 1446, 1413
    ctx.mapParents[TANARIS], ctx.mapParents[BARRENS] = KALIMDOR, KALIMDOR
    ctx.taxi[KALIMDOR] = {
        { name = "Thunder Bluff, Mulgore", faction = 2, position = Vec(0.9, 0.9) },
        { name = "Gadgetzan, Tanaris", faction = 1, position = Vec(0.52, 0.72) },
        { name = "Thunder Bluff, Mulgore", faction = 1, position = Vec(0.46, 0.55) },
    }
    local steps = ctx.guide.steps
    steps[1].elements = {
        { tag = "goto", zone = TANARIS, x = 51.6, y = 25.4, text = "Talk to |cRXP_FRIENDLY_Bulkrek|r" },
        { tag = "fly", location = "THUNDER BLUFF", text = "Fly to Thunder Bluff" },
        { tag = "target", targets = { "Bulkrek Ragefist" }, textOnly = true },
    }
    steps[2].elements = {
        { tag = "goto", zone = BARRENS, x = 44.5, y = 59.1, text = "Talk to |cRXP_FRIENDLY_Omusa|r" },
        { tag = "fly", location = "THUNDER BLUFF", text = "Fly to Thunder Bluff" },
        { tag = "target", targets = { "Omusa Thunderhorn" }, textOnly = true },
    }
    for i = 1, 2 do
        for _, e in ipairs(steps[i].elements) do e.step = steps[i] end
    end
    ctx.Point(1)
    ctx.Login()
    local dest = Last(ctx).dest
    Eq(dest[1].mapID, KALIMDOR, "Thunder Bluff's flight point")
    Eq(dest[1].x, 0.46, "the player's side's, not the other's")
    -- The place by the game's name, no sentence: the GPS words the way it
    -- takes, a walk with flights avoided (2026-12-09).
    Eq(dest[1].name, "Thunder Bluff, Mulgore")
    Eq(dest[1].step, nil, "the guide's sentence is not the GPS's step")
    Eq(dest[1].npcName, nil, "no master named to talk to")
    True(dest[2] and dest[2].name ~= "Thunder Bluff, Mulgore", "the second flight there is no stop of its own")
    steps[1].elements[2].completed = true
    steps[2].elements[2].completed = true
    ctx.Message("RXPGuidesV2_GuideStepsChanged")
    ctx.Settle()
    Eq(Last(ctx).dest[1].x, 0.516, "flown: the step's own spot again")
end

return T
