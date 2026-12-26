-- A simulated WoW client for the library: the game's map and waypoint API, chat, and the route
-- addons the library hands a target to (Shortest Path Forever, Polestar, MoveFast, TomTom, ...),
-- each only when a test asks for it. Every value a test may vary is on the client object, and every call a provider
-- receives is recorded in client.calls. NewClient() resets the globals and loads the .toc's files
-- (LibStub included) into a fresh state, so tests never share it.

---@class TestClientOptions
---@field spf boolean|table? Shortest Path Forever loaded; a table overrides API functions
---@field pathlab boolean|table? PathLab loaded; a table overrides PathlabAPI's fields
---@field polestar boolean|table?Polestar loaded; a table overrides its Nav API functions
---@field moveFast boolean|table? MoveFast loaded and initialised; a table overrides parts
---@field tomTom boolean|table? TomTom loaded; a table overrides methods
---@field waypointUI boolean|table? Waypoint UI loaded; a table overrides its Navigation API
---@field carbonite boolean|table? Carbonite loaded; a table overrides Nx's methods
---@field noWaypoint boolean? no C_Map.SetUserWaypoint (an old client)
---@field interface number? the client's interface number, else 16001 (WoW: Forever)
---@field locale string? the client's language, else enUS
---@field installed string[]? addons in the AddOns folder but not loaded

---Loads every file of the .toc into the current globals.
local function LoadToc()
    for _, file in ipairs(TOC_FILES) do
        assert(loadfile(file))("LibGoThere-1.0", {})
    end
end

---@param opts TestClientOptions?
function NewClient(opts)
    opts = opts or {}
    local client = { calls = {}, printed = {}, inCombat = false, time = 100 }
    -- Where the player stands: Elwynn Forest, in the middle.
    client.map, client.x, client.y = 1429, 0.5, 0.5

    ---Records a call to a provider: { name, args... }.
    local function record(name, ...)
        client.calls[#client.calls + 1] = { name, ... }
    end

    client.frames = {}
    function CreateFrame()
        local frame = { events = {}, scripts = {} }
        function frame:RegisterEvent(event)
            self.events[event] = true
        end
        function frame:SetScript(script, handler)
            self.scripts[script] = handler
        end
        client.frames[#client.frames + 1] = frame
        return frame
    end

    ---The recorded calls with this name, each as its argument list.
    function client:called(name)
        local found = {}
        for _, call in ipairs(self.calls) do
            if call[1] == name then found[#found + 1] = { unpack(call, 2) } end
        end
        return found
    end

    function GetTime()
        return client.time
    end
    function GetBuildInfo()
        return "1.60.1", "1", "", opts.interface or 16001
    end
    function GetLocale()
        return opts.locale or "enUS"
    end
    function InCombatLockdown()
        return client.inCombat
    end
    MAP_PIN_HYPERLINK = "Map Pin Location"
    DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, text)
            client.printed[#client.printed + 1] = text
        end,
    }

    -- The map: the player's position, map names, the game's own waypoint.
    local MAP_NAMES = { [1429] = "Elwynn Forest", [1436] = "Westfall", [1413] = "The Barrens" }
    client.userWaypoint = nil
    function CreateVector2D(x, y)
        return { x = x, y = y }
    end
    C_Map = {
        GetBestMapForUnit = function(unit)
            return unit == "player" and client.map or nil
        end,
        GetPlayerMapPosition = function(map, unit)
            if unit ~= "player" or map ~= client.map or not client.x then return nil end
            return {
                GetXY = function()
                    return client.x, client.y
                end,
            }
        end,
        -- Each map 1000 yards square, Westfall west of Elwynn, the Barrens on another continent. The
        -- world's x goes north and its y west; a map's x goes east and its y south.
        GetWorldPosFromMapPos = function(map, position)
            local west = ({ [1429] = 0, [1436] = 1000, [1413] = 0 })[map]
            if not west then return nil end
            return map == 1413 and 1 or 0, CreateVector2D(-position.y * 1000, west - position.x * 1000)
        end,
        GetMapInfo = function(map)
            return MAP_NAMES[map] and { mapID = map, name = MAP_NAMES[map] } or nil
        end,
        CanSetUserWaypointOnMap = function(map)
            return MAP_NAMES[map] ~= nil
        end,
        GetUserWaypoint = function()
            local point = client.userWaypoint
            -- The game hands out a new table each time.
            return point and { uiMapID = point.uiMapID, position = { x = point.position.x, y = point.position.y } }
        end,
        ClearUserWaypoint = function()
            record("ClearUserWaypoint")
            client.userWaypoint = nil
        end,
    }
    if not opts.noWaypoint then
        C_Map.SetUserWaypoint = function(point)
            record("SetUserWaypoint", point.uiMapID, point.position.x, point.position.y)
            client.userWaypoint = point
            return true
        end
    end
    C_SuperTrack = {
        SetSuperTrackedUserWaypoint = function(on)
            record("SetSuperTrackedUserWaypoint", on)
        end,
    }
    UiMapPoint = {
        CreateFromCoordinates = function(map, x, y)
            return { uiMapID = map, position = { x = x, y = y } }
        end,
    }

    -- Which addons are in the AddOns folder and which are loaded.
    local loaded, installed = {}, {}
    C_AddOns = {
        DoesAddOnExist = function(name)
            return installed[name] == true
        end,
        IsAddOnLoaded = function(name)
            return loaded[name] == true
        end,
    }
    for _, name in ipairs(opts.installed or {}) do
        installed[name] = true
    end
    local function present(name)
        installed[name], loaded[name] = true, true
    end

    ---@param overrides boolean|table?
    ---@param target table
    local function override(overrides, target)
        if type(overrides) ~= "table" then return end
        for key, value in pairs(overrides) do
            target[key] = value
        end
    end

    -- Shortest Path Forever: ShortestPathForever.API, version 1.1. client.estimates: seconds per
    -- "map:x:y" target, else no route.
    ShortestPathForever = nil
    client.estimates = {}
    if opts.spf then
        present("ShortestPathForever")
        local api = {
            version = 1,
            minor = 1,
            Navigate = function(owner, map, x, y, title)
                record("spf.Navigate", owner, map, x, y, title)
                return true
            end,
            Cancel = function(owner)
                record("spf.Cancel", owner)
                return true
            end,
            Estimate = function(fromMap, fromX, fromY, toMap, toX, toY)
                record("spf.Estimate", fromMap, fromX, fromY, toMap, toX, toY)
                local seconds = client.estimates[toMap .. ":" .. toX .. ":" .. toY]
                if seconds then return seconds end
                return nil, "unreachable"
            end,
        }
        override(opts.spf, api)
        ShortestPathForever = { API = api }
    end

    -- PathLab: PathlabAPI, version 3. It has one goal at a time, client.pathlabGoal, with a new id
    -- each; ClearGoal clears it only by its own id. No goal on a map it has no data for (9999).
    PathlabAPI = nil
    client.pathlabGoal = nil
    if opts.pathlab then
        present("Pathlab")
        local lastID = 0
        PathlabAPI = {
            version = 3,
            SetGoal = function(map, x, y, title, options)
                record("pathlab.SetGoal", map, x, y, title, options)
                if map == 9999 then return false end
                lastID = lastID + 1
                client.pathlabGoal = lastID
                return true, lastID
            end,
            ClearGoal = function(id)
                record("pathlab.ClearGoal", id)
                if client.pathlabGoal ~= id then return false end
                client.pathlabGoal = nil
                return true
            end,
        }
        override(opts.pathlab, PathlabAPI)
    end

    -- Polestar: Polestar.Nav.API, version 1.1, the same calls as Shortest Path Forever's; its
    -- travel times from client.estimates too.
    Polestar = nil
    if opts.polestar then
        present("Polestar")
        local api = {
            version = 1,
            minor = 1,
            Navigate = function(owner, map, x, y, title)
                record("polestar.Navigate", owner, map, x, y, title)
                return true
            end,
            Cancel = function(owner)
                record("polestar.Cancel", owner)
                return true
            end,
            Estimate = function(fromMap, fromX, fromY, toMap, toX, toY)
                record("polestar.Estimate", fromMap, fromX, fromY, toMap, toX, toY)
                local seconds = client.estimates[toMap .. ":" .. toX .. ":" .. toY]
                if seconds then return seconds end
                return nil, "unknown"
            end,
        }
        override(opts.polestar, api)
        Polestar = { Nav = { API = api } }
    end

    -- MoveFast: the global with Router (nodes filled after login), Map, Tracker and Recorder, as
    -- its own code has them. Coordinates in percent. client.routeTimes: seconds per "map:x:y"
    -- target in percent, else no route. client.moveFastPlans counts the routes planned.
    MoveFast = nil
    client.routeTimes, client.moveFastPlans = {}, 0
    if opts.moveFast then
        present("MoveFast")
        MoveFast = {
            Router = {
                nodes = {},
                -- Plans to the fastest-reached of dest.points, as Move Fast does.
                Route = function(_, start, dest, routeOpts)
                    client.moveFastPlans = client.moveFastPlans + 1
                    local p = dest.points[1]
                    record("mf.Route", start, p.map, p.x, p.y, p.label, routeOpts and routeOpts.noTips)
                    local best
                    for _, point in ipairs(dest.points) do
                        local total = client.routeTimes[point.map .. ":" .. point.x .. ":" .. point.y]
                        if total and (not best or total < best.total) then
                            best = { total = total, dest = { name = point.label } }
                        end
                    end
                    if not best then return nil, "no way there" end
                    return best
                end,
            },
            Map = {
                -- A map MoveFast has no data for (9999) gives no point, as its own does.
                Point = function(_, map, x, y)
                    if map == 9999 then return nil end
                    return { map = map, x = x, y = y }
                end,
            },
            Tracker = {
                Start = function(_, route)
                    record("mf.Start", route.dest.name)
                end,
                Stop = function()
                    record("mf.Stop")
                end,
            },
            Recorder = {
                ScanKnown = function()
                    record("mf.ScanKnown")
                end,
            },
        }
        override(opts.moveFast, MoveFast)
    end

    -- TomTom: AddWaypoint gives a uid table, RemoveWaypoint takes it back.
    TomTom = nil
    if opts.tomTom then
        present("TomTom")
        TomTom = {
            AddWaypoint = function(_, map, x, y, wpOpts)
                record("tt.AddWaypoint", map, x, y, wpOpts.title, wpOpts.from)
                return { map, x, y, title = wpOpts.title }
            end,
            RemoveWaypoint = function(_, uid)
                record("tt.RemoveWaypoint", uid.title)
            end,
        }
        override(opts.tomTom, TomTom)
    end

    -- Waypoint UI: NewUserNavigation gives the navigation it tracks, ClearUserNavigation takes the
    -- tracked one away.
    WaypointUIAPI = nil
    if opts.waypointUI then
        present("WaypointUI")
        local tracked
        WaypointUIAPI = {
            Navigation = {
                NewUserNavigation = function(options)
                    record("wui.NewUserNavigation", options.mapID, options.x, options.y, options.name)
                    tracked = { mapID = options.mapID, x = options.x, y = options.y, name = options.name }
                    return tracked
                end,
                GetUserNavigation = function()
                    return tracked
                end,
                ClearUserNavigation = function()
                    record("wui.ClearUserNavigation", tracked and tracked.name)
                    tracked = nil
                end,
            },
        }
        client.waypointUI = WaypointUIAPI.Navigation
        override(opts.waypointUI, WaypointUIAPI.Navigation)
    end

    -- Carbonite: Nx:TTAddWaypoint gives the target's id, Nx:TTRemoveWaypoint takes it back.
    Nx = nil
    if opts.carbonite then
        present("Carbonite")
        local nextID = 0
        Nx = {
            TTAddWaypoint = function(_, map, x, y, wpOpts)
                record("nx.TTAddWaypoint", map, x, y, wpOpts.title)
                nextID = nextID + 1
                return nextID
            end,
            TTRemoveWaypoint = function(_, id)
                record("nx.TTRemoveWaypoint", id)
            end,
        }
        override(opts.carbonite, Nx)
    end

    -- Errors the library reports instead of raising (a provider that fails).
    client.errors = {}
    function geterrorhandler()
        return function(message)
            client.errors[#client.errors + 1] = message
        end
    end

    -- LibStub keeps its libraries in a global; a fresh client starts without one.
    LibStub = nil
    LoadToc()
    client.lib = LibStub("LibGoThere-1.0")

    ---Loads the library's files again, as a second addon embedding the same version would.
    function client:loadAgain()
        LoadToc()
        return LibStub("LibGoThere-1.0")
    end

    ---Fires an event at the frames registered for it.
    function client:fire(event)
        for _, frame in ipairs(self.frames) do
            if frame.events[event] then frame.scripts.OnEvent(frame, event) end
        end
    end

    ---Whether a printed line contains text.
    function client:printedContains(text)
        for _, line in ipairs(self.printed) do
            if line:find(text, 1, true) then return true end
        end
        return false
    end

    return client
end
