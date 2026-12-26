# LibGoThere-1.0

[![CI](https://github.com/Langmans/LibGoThere-1.0/actions/workflows/ci.yml/badge.svg)](https://github.com/Langmans/LibGoThere-1.0/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Langmans/LibGoThere-1.0?include_prereleases)](https://github.com/Langmans/LibGoThere-1.0/releases)
![Coverage](https://img.shields.io/badge/coverage-100%25-brightgreen)
![WoW: Forever](https://img.shields.io/badge/WoW-Forever%20%2816001%29-c79c6e)
[![License: MIT](https://img.shields.io/badge/license-MIT-yellow)](https://github.com/Langmans/LibGoThere-1.0/blob/main/LICENSE)

A library that sends the player somewhere through whichever route or waypoint
addon they have. The calling addon names itself, a map and a spot on it; the
library hands that to the best provider present, or to the one the player chose
in that addon's options.

> [!NOTE]
> **Inspiration:** several of my addons wanted to send the player somewhere, each with its own
> list of waypoint addons to try. Now they share one.


![An addon calls Navigate with a map and a spot; LibGoThere tries the providers best first, skips Shortest Path Forever and PathLab (not installed), falls back past Polestar (an error), and Move Fast takes the spot: a route with steps and an arrow, and Navigate returns "movefast". The providers after it are not asked.](docs/images/providers.svg)

| Provider | Needs | What the player gets |
|---|---|---|
| `spf` | [Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever) | a route by foot, flight path, boat and hearthstone; travel times |
| `pathlab` | [PathLab](https://www.curseforge.com/wow/addons/pathlab) (Forever) | a route over PathLab's 3D model of the world, by foot, flight path, boat and lift, with its arrow; no travel times beforehand |
| `polestar` | [Polestar](https://github.com/fitzforge/polestar) (Forever) | Polestar's own route and arrow, through its Nav API; travel times |
| `movefast` | [Move Fast](https://www.curseforge.com/wow/addons/move-fast-travel-guide-item-finder) | a route with steps and an arrow; travel times, the nearest of many spots in one plan (kept a minute on the same map) |
| `waypointui` | [Waypoint UI](https://www.curseforge.com/wow/addons/waypoint-ui) (Forever, Retail) | a waypoint shown in the world, routed by Waypoint UI itself when FarstriderLib or Mapzeroth is there |
| `carbonite` | [Carbonite All in One](https://www.curseforge.com/wow/addons/carbonite-classic) (every client) | a target on Carbonite's map with its arrow |
| `tomtom` | [TomTom](https://www.curseforge.com/wow/addons/tomtom) | a waypoint with TomTom's arrow, which many other addons follow too |
| `waypoint` | the game (Forever, Retail) | the game's own map pin, tracked; AzerothGPS, Waypoint UI, Northstar and most arrows follow it |
| `pinlink` | nothing | a map pin link in chat; clicking it sets the game's waypoint. Classic Era has neither the link nor the waypoint: there the zone and coordinates as text |

Every call into another addon goes through `pcall`, so a provider that changes
or breaks only falls back to the next; its error goes to the error handler.

## Use

Coordinates are 0 to 1, as `C_Map` takes them.

```lua
local GoThere = LibStub("LibGoThere-1.0")

-- To one spot. Returns the provider's id ("spf", "tomtom", ...), or nil and "invalid".
GoThere:Navigate("MyAddon", 1436, 0.42, 0.61, "Greater Fleshripper")

-- To the nearest of several. Returns the provider's id and the spot's index.
GoThere:NavigateNearest("MyAddon", {
    { 1436, 0.42, 0.61, "Westfall" },
    { 1429, 0.33, 0.70, "Elwynn Forest" },
})

-- Only which one that is: its index, and the seconds to it when a provider has travel times. Of
-- the five nearest in a straight line on the player's continent the one reached first; without
-- travel times the nearest in that line; with none there, or no position, the first.
local index, seconds = GoThere:Nearest({ { 1436, 0.42, 0.61 }, { 1429, 0.33, 0.70 } })

-- Takes back MyAddon's own target (not another addon's, not one the player replaced).
GoThere:Cancel("MyAddon")

-- Seconds from where the player stands, and which provider worked it out; nil without one.
local seconds, by = GoThere:TravelTime(1436, 0.42, 0.61)

-- Seconds to whichever of several spots the player reaches first, its index, and the provider.
local seconds, index, by = GoThere:TravelTimeNearest({ { 1436, 0.42, 0.61 }, { 1429, 0.33, 0.70 } })

-- Whether a provider with travel times is there to ask, without working one out (to offer a
-- "hold Shift for the travel time" only when there would be one).
local can = GoThere:HasTravelTimes()

-- After something that changes travel times (a flight path learned): drop the ones kept.
GoThere:ForgetTravelTimes()

-- What the player has, for an options page or to say what to install:
-- { id, addon, installed, loaded, usable, chosen } per provider, best first.
for _, p in ipairs(GoThere:Providers()) do print(p.id, p.usable, p.chosen) end

-- A map pin link as the game writes it.
print(GoThere:PinLink(1436, 0.42, 0.61))
```

### Let the player choose

Someone with two route addons may want the other one. Your addon keeps that choice in its own
settings; the library asks for it each time, so a change of profile is followed.

```lua
-- The provider's id, or nil or "auto" for the best there is.
GoThere:Prefer("MyAddon", function() return db.profile.route end)

-- The setting as an AceConfig select, with its texts in every language of the game.
args.route = GoThere:Option("MyAddon", function(id) db.profile.route = id end)
args.route.order = 5

-- Without AceConfig: the names by id, the ids in order, and the ones that cannot be chosen now.
local names, order, missing = GoThere:Choices()
local id = GoThere:Preferred("MyAddon") -- the choice now, "auto" for none
```

- The addons the player does not have, or has switched off, are in the list too, in grey and at the
  bottom. They cannot be chosen. Addons that are not made for the client are left out,
  unless one is loaded after all.
- **A chosen addon that is gone** (removed, switched off, or failing on this target): the best of the
  others takes the target. The choice stays, and counts again once the addon is back.
- `Navigate`, `NavigateNearest` and `Cancel` know the choice by their owner. `TravelTime`,
  `TravelTimeNearest`, `Nearest` and `Providers` take the owner as an optional last argument, to
  ask the chosen one for its travel times first. One without travel times (PathLab, TomTom) leaves
  those to the others.

### Who asks

The owner (your addon's name) goes to the provider where it takes one (SPF's
owner, TomTom's `from`), and lets `Cancel` touch only your own target.

### Your own provider

Another addon can add a provider: a table with an `id`, an `order` (lower is
tried first; the built-in ones use 10, 20, 30, 40 and 50), and `Usable` and
`Navigate` methods; `Cancel`, `TravelTime`, `Nearest` (weigh several spots at
once: seconds and the index of the one reached first, for a router that plans
to the nearest of many in one go, as Move Fast does) and `Forget` (drop kept
travel times) are optional, and so is a `name` for the list the player chooses
from (else its `addon`). `Navigate` returns
a handle (anything but nil or false) that `Cancel` gets back.

```lua
GoThere:RegisterProvider({
    id = "myrouter", addon = "MyRouter", order = 20,
    Usable = function(self) return MyRouter ~= nil end,
    Navigate = function(self, owner, map, x, y, label) return MyRouter.Go(map, x, y, label) end,
    Cancel = function(self, owner, handle) return MyRouter.Stop(handle) end,
    TravelTime = function(self, fromMap, fromX, fromY, map, x, y) return MyRouter.Seconds(fromMap, fromX, fromY, map, x, y) end,
})
```

## Embedding

List it as an external in your `.pkgmeta`, pinned to a tag or commit:

```yaml
externals:
  Libs/LibGoThere-1.0:
    url: https://github.com/Langmans/LibGoThere-1.0.git
    tag: "1"
```

and include `Libs\LibGoThere-1.0\lib.xml` after LibStub (in `embeds.xml` or the
`.toc`). Several addons may embed it; LibStub keeps the newest copy, and a
newer copy keeps what an older one knew. The `.toc` also lets it load on its
own, from the AddOns folder.

## Versions

The major version is in the name: `LibGoThere-1.0` keeps its API; a change
that breaks it becomes `LibGoThere-2.0`, a library of its own. Within it, the
minor version (`MINOR` in `LibGoThere-1.0.lua`) is a whole number that goes up
by one with every new feature, so two addons that embed different copies get the
one that can do the most; a release's tag is the MINOR it ships (`1`, `2`,
...). When several addons embed the library, LibStub keeps the copy with the
highest minor. CI fails on a release tag that is not MINOR. An addon embedding
the library pins a commit.

## Development

The same setup as [Huntsworn](https://github.com/Langmans/Huntsworn): busted and
luacov on Lua 5.1, StyLua, WoW Lua LS, all through `tests/check.lua`
(`tests\setup-lua.ps1` builds the tools on Windows). Line and type coverage are
held at 100%. A copy straight from the repository says in chat at login when a
provider's addon is loaded on a client `Choices.lua` says it is not made for; the
packager takes that out (`@debug@`), also where an addon embeds the library.
`tests/wow.lua` simulates the client and each provider addon,
recording every call a provider receives.

## License

MIT, see [LICENSE](https://github.com/Langmans/LibGoThere-1.0/blob/main/LICENSE).
Shortest Path Forever (GPL-3), PathLab (all rights reserved), Polestar (GPL-3), Move Fast, Waypoint UI,
Carbonite (GPL-3) and TomTom are only called, never copied. Move Fast documents no API; the provider calls what Move Fast's own
code does, each part checked first.
