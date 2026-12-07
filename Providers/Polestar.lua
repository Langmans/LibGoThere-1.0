-- Polestar (WoW: Forever guides): its own route planner and arrow, and travel times. Through its
-- documented Nav API, Polestar.Nav.API (version 1), the same calls as Shortest Path Forever's:
-- Navigate(owner, map, x, y, title), Cancel(owner), Estimate(fromMap, fromX, fromY, toMap, toX,
-- toY). Coordinates 0 to 1. After SPF, since Polestar hands its own target to SPF when SPF is there.

local lib = LibStub("LibGoThere-1.0") --[[@as LibGoThere]]

---Polestar's Nav API, when it is loaded and has what this file uses.
---@return PolestarNavAPI?
local function API()
    local polestar = Polestar
    local nav = type(polestar) == "table" and polestar.Nav
    local api = type(nav) == "table" and nav.API
    if type(api) == "table" and (api.version or 0) >= 1 and type(api.Navigate) == "function" then return api end
    return nil
end

local provider = { id = "polestar", addon = "Polestar", order = 15 } --[[@as LibGoThereProvider]]

function provider:Usable()
    return API() ~= nil
end

---@param owner string
---@param map number
---@param x number
---@param y number
---@param label string?
---@return boolean
function provider:Navigate(owner, map, x, y, label)
    return (API() --[[@as PolestarNavAPI]]).Navigate(owner, map, x, y, label) == true
end

---@param owner string
---@return boolean
function provider:Cancel(owner)
    return (API() --[[@as PolestarNavAPI]]).Cancel(owner) == true
end

---@param fromMap number
---@param fromX number
---@param fromY number
---@param map number
---@param x number
---@param y number
---@return number?
function provider:TravelTime(fromMap, fromX, fromY, map, x, y)
    local seconds = (API() --[[@as PolestarNavAPI]]).Estimate(fromMap, fromX, fromY, map, x, y)
    return seconds
end

lib:RegisterProvider(provider)
