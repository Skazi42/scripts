local entityUtils = require("entityUtils")
local pathfinder = require("pathfinder_core")
local walker = require("pathwalker")
local smarrtieUtils = require("smarrtieUtils")
local aim = require("rotations_v3")

local STOP_DISTANCE = 3.5
local HOLD_DISTANCE = STOP_DISTANCE
local REENGAGE_DISTANCE = STOP_DISTANCE + 0.8
local REPATH_INTERVAL = 5

local MIN_ATTACK_DELAY_TICKS = 3
local MAX_ATTACK_DELAY_TICKS = 5

local lastRepathTick = 0
local attackPressedTick = nil
local nextAttackTick = 0
local targetEntity = nil
local targetKey = nil
local isCloseEnough = false

local function seedRandom()
    local seed = smarrtieUtils.tickCount()
    if os and os.time then
        seed = os.time()
    end
    math.randomseed(seed)
    math.random()
    math.random()
    math.random()
end

local function randomAttackDelayTicks()
    return math.random(MIN_ATTACK_DELAY_TICKS, MAX_ATTACK_DELAY_TICKS)
end

local function scheduleNextAttack(currentTick)
    nextAttackTick = currentTick + randomAttackDelayTicks()
end

local function stopCombatActions()
    player.input.setPressedAttack(false)
    player.input.setPressedSprinting(false)
    attackPressedTick = nil
    if walker.active then
        walker.cancel()
    end
end

local function isEntityAlive(entity)
    if not entity then return false end
    return entity.health and entity.health > 0
end

local function getClosestTargetEntity()
    return entityUtils.getClosestLivingEntity()
end

local function canAttackNow(currentTick)
    return currentTick >= nextAttackTick
end

local function tapAttack(currentTick)
    player.input.setPressedAttack(true)
    attackPressedTick = currentTick
    scheduleNextAttack(currentTick)
end

local function getEntityKey(entity)
    if not entity then return nil end
    return entity.uuid or entity.id or tostring(entity)
end

local function setTarget(newTarget)
    local newTargetKey = getEntityKey(newTarget)
    if newTargetKey ~= targetKey then
        stopCombatActions()
        isCloseEnough = false

        targetEntity = newTarget
        targetKey = newTargetKey
        lastRepathTick = smarrtieUtils.tickCount() - REPATH_INTERVAL

        local now = smarrtieUtils.tickCount()
        if newTargetKey == nil then
            nextAttackTick = now
        else
            nextAttackTick = now + 1
        end

        return true
    end

    targetEntity = newTarget
    targetKey = newTargetKey
    return false
end

-- Pathfinder Settings
pathfinder.smoothPath = true
pathfinder.jumpHeight = 1

local function onPathFound(path, err)
    if path then
        walker.followPath(path, { sprint = false })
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
            and targetEntity.distance_to_player > HOLD_DISTANCE + 0.2 then
            pathfinder.findPath(targetPos, onPathFound)
        end
    end
end

registerClientTick(function()
    local currentTick = smarrtieUtils.tickCount()

    if attackPressedTick ~= nil and currentTick > attackPressedTick then
        player.input.setPressedAttack(false)
        attackPressedTick = nil
    end

    local nextTarget = getClosestTargetEntity()
    if not isEntityAlive(nextTarget) then
        setTarget(nil)
        return
    end

    setTarget(nextTarget)

    local dist = targetEntity.distance_to_player
    local isInAttackRange = dist <= STOP_DISTANCE

    if isInAttackRange and canAttackNow(currentTick) then
        tapAttack(currentTick)
    end

    if dist >= REENGAGE_DISTANCE then
        isCloseEnough = false
    end

    if dist <= HOLD_DISTANCE then
        isCloseEnough = true
        if walker.active then
            walker.cancel()
        end
        return
    end

    player.input.setPressedSprinting(false)
    if not isCloseEnough then
        pathfindToTarget()
    end
end)

registerWorldRenderer(function(ctx)
    aim.setModifier(3)

    local closestLivingNow = getClosestTargetEntity()
    local closestLivingKey = getEntityKey(closestLivingNow)

    if isEntityAlive(targetEntity) and targetKey ~= nil and targetKey == closestLivingKey then
        if targetEntity.distance_to_player < STOP_DISTANCE + 15 then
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

seedRandom()
