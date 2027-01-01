# Changelog

All notable changes to EasyFind: RestedXP Extension are documented in this file.

---

## [1.5.1] - 2027-01-01

### Fixed
- **Your own route**: on a route you start yourself, RestedXP's Active Targets and Active Items panels are now hidden along with its arrow. They showed the guide's targets over your route. Toggle on "Show it on your own routes" in the settings to keep the arrow and the panels

---

## [1.5.0] - 2026-12-31

### Added
- **Items still needed**: type @rxp items to list the items later steps of your guide ask for and you do not have enough of, the soonest step first. Each says the step, how many it needs and how many you have, and a click finds the item. Needs EasyFind 5.9.0 or later

---

## [1.4.0] - 2026-12-28

### Added
- **Targets as icons only**: the settings page has the GPS's "Targets as icons only" switch, for Target buttons under the arrow as icons without names (EasyFind: GPS Navigation Extension 1.20.0 or later)

### Fixed
- **Reset to default**: "Reset to default" on the settings page now puts the page's settings back. The button was greyed out

---

## [1.3.1] - 2026-12-23

### Fixed
- **With TomTom**: when the GPS follows both your guide and TomTom's arrow, a step RestedXP hands to TomTom no longer starts a second route

---

## [1.3.0] - 2026-12-09

### Changed
- **@rxp**: lists the steps ahead in the guide's order
- **Flight steps**: lead to the flight point by its name
- **Rides**: a step to take a ride to a zone leads to where it lands
- **Your own route**: a route of your own puts away the guide's buttons

### Fixed
- **Clear route**: a cleared guide route stays cleared until the guide moves on to its next step

---

## [1.2.0] - 2026-12-04

### Added
- **Stay on a step until done**: when a guide moves on from a step to finish it along the way, the route stays at that step's spot until it is done or you tick it off. On by default, in this extension's settings

### Changed
- **Settings page in sections**: following, RestedXP's arrow, what goes under the GPS arrow, and what the guide's steps add

### Fixed
- **Flight steps**: a step that says to fly somewhere leads to that place, and the GPS takes the fastest flight there. Before, it led to the flight master the step named, so hearthing to another town to fly from there sent you to the guide's flight master first
- **A reload in a fight** keeps the target buttons under the GPS arrow
- **A step on another continent**: the GPS leads you to a guide step's spot on another continent, where RestedXP shows no arrow, and Go to step in a step's right-click menu does too

---

## [1.1.2] - 2026-12-01

### Fixed
- Routes while following a guide now take any flight path your character knows when it is faster. Before, they flew only where the guide's step said to fly, so a guide written for a new character could send you walking or swimming past a flight you had
- RestedXP's own Active Targets and Active Items panels are hidden again while their buttons are under the GPS arrow. RestedXP 4.11.40 renamed them, so both showed beside the arrow's buttons

---

## [1.1.1] - 2026-11-23

### Changed
- Marked up to date for WoW 12.1.7, so the game no longer lists it as out of date there

---

## [1.1.0] - 2026-11-22

### Added
- **Items to use as icons**: the items, spells and macros a step says to use sit under the arrow as icons in one box, each with its tooltip and cooldown. Items to use as icons, in this extension's settings, puts them back as named buttons
- **Two targets to a row**: the Target buttons pair up where two fit side by side. Two targets to a row, in the settings, gives each its own row again

Both need EasyFind: GPS Navigation Extension 1.10.0

---

## [1.0.1] - 2026-11-21

### Fixed
- **Death skips on Zephras Isle**: on a step that says to die and respawn, your ghost is led to the Spirit Healer the step names, not back to your corpse. Needs EasyFind: GPS Navigation Extension 1.9.1

---

## [1.0.0] - 2026-11-21

### Added
- **The GPS follows your guide**: each waypoint and the next few after it as one route, by walks, lifts, flights and boats, moving on as the guide does, in a fight too; a route you start yourself holds until the guide moves on
- **Travel the guide's way**: the Hearthstone and flight paths are used only on the steps where the guide says to hearth or fly
- **Glide steps**: where the guide says to jump off and use Walk on Air, the GPS points straight at the waypoint, not down the walk around the mountain
- **The step's creatures under the arrow**: each one a step names gets a Target button, in place of RestedXP's Active Targets panel
- **The step's items under the arrow too**: an item, spell or macro a step says to use gets a button there, in place of RestedXP's Active Items panel
- **One arrow**: RestedXP's arrow is hidden while the GPS has a route. A setting brings it back on your own routes, another keeps it always
- **Death skips**: on a step that says to die and respawn, the GPS leads your ghost to the Spirit Healer
- **Grind steps**: the box under the arrow has your XP toward the step's goal
- **Farm circuits**: a step that loops through spots draws its loop on the world map and the minimap
- **Guides in search**: a click loads one
- **The guide's steps in search** and as a list (@rxp): a click jumps the guide there
- **Quests name their guide step**, with "Go to step" on their right-click menu
- **Bag items a later step still needs** are marked
