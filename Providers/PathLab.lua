-- PathLab (WoW: Forever): a route over its own 3D model of the world, by foot, flight path, boat,
-- zeppelin and lift. Through its documented API, PathlabAPI (version 3): SetGoal(uiMapID, x, y,
-- title, { owner }) gives true and the goal's id, false while PathLab is off or has no data for
-- the map; ClearGoal(id). Coordinates 0 to 1. No travel times: PathLab has them only for the goal
-- it is routing to. After SPF, which has them for any spot.

local lib = LibStub("LibGoThere-1.0") --[[@as LibGoThere]]

---PathLab's API, when it is loaded and has what this file uses.
---@return PathlabPublicAPI?
local function API()
    local api = PathlabAPI
    if type(api) == "table" and (api.version or 0) >= 3 and type(api.SetGoal) == "function" then return api end
    return nil
end

local provider = { id = "pathlab", addon = "Pathlab", order = 12 } --[[@as LibGoThereProvider]]

function provider:Usable()
    return API() ~= nil
end

---@param owner string
---@param map number
---@param x number
---@param y number
---@param label string?
---@return number|false|nil goalID
function provider:Navigate(owner, map, x, y, label)
    local ok, id = (API() --[[@as PathlabPublicAPI]]).SetGoal(map, x, y, label, { owner = owner })
    return ok and id
end

---Clears the goal only while it is still PathLab's: one set since has another id.
---@param _ string
---@param id LibGoThereResult
---@return boolean
function provider:Cancel(_, id)
    return (API() --[[@as PathlabPublicAPI]]).ClearGoal(id --[[@as number]]) == true
end

lib:RegisterProvider(provider)
