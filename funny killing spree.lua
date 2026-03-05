local entityUtils = require("entityUtils")
local pathfinder = require("pathfinder_core")
local walker = require("pathwalker")
local smarrtieUtils = require("smarrtieUtils")
local aim = require("rotations_v3")
-- Config
local STOP_DISTANCE = 3.5
local REPATH_INTERVAL = 20 -- Check/Update path every 20 ticks (1 second)
local lastRepathTick = 0
local targetEntity = nil
local isCloseEnough = false


-- Pathfinder Settings
pathfinder.smoothPath = true
pathfinder.jumpHeight = 1

local function onPathFound(path, err)
    if path then
        walker.cancel()
        walker.followPath(path, { sprint = true})
    else
        walker.cancel()
    end
end

local function pathfindToTarget()
    local currentTick = smarrtieUtils.tickCount()
    if currentTick - lastRepathTick >= REPATH_INTERVAL then
        walker.lookAtPath = true
        lastRepathTick = currentTick

        local targetPos = {
            x = targetEntity.x,
            y = targetEntity.y,
            z = targetEntity.z
        }
        if not pathfinder.isSearching()
            and targetEntity.distance_to_player > STOP_DISTANCE+4 then
            pathfinder.findPath(targetPos, onPathFound)
        end
    end
end
registerClientTick(function()
    targetEntity = entityUtils.getClosestLivingEntity()
    if not targetEntity then
        if walker.active then walker.cancel() end
        return
    end
    if player.raycast(STOP_DISTANCE).type == "entity" then
        player.input.setPressedAttack(true)
        player.input.setPressedAttack(false)
    end
    local dist = targetEntity.distance_to_player
    if dist > STOP_DISTANCE -2 then isCloseEnough = false end
    if dist <= STOP_DISTANCE - 2 then
        if walker.active then
            isCloseEnough = true
            walker.lookAtPath = false
            walker.walkToBlock(targetEntity.x, targetEntity.y, targetEntity.z)
            walker.cancel()
        end
        return
    end
    if dist >= STOP_DISTANCE and not isCloseEnough then
        pathfindToTarget()
    end
end)

registerWorldRenderer(function(ctx)
    aim.setModifier(3)
    if targetEntity then
        if targetEntity.distance_to_player < STOP_DISTANCE + 15 then
            -- walker.cancel()
            walker.walkToBlock(targetEntity.x, targetEntity.y, targetEntity.z, {sprint="true"})
            walker.lookAtPath = false
            aim.update()
            local point = entityUtils.getClosestHitbox(targetEntity)
            if point ~= nil then
                aim.rotateToCoordinates(point.x, point.y, point.z)
            end
        end
        ctx.renderOutline({
            x = targetEntity.x,
            y = targetEntity.y,
            z = targetEntity.z,
            red = 255,
            green = 50,
            blue = 50,
            alpha = 255,
            through_walls = true
        })
    end
end)