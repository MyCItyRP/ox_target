--[[ Players resting on a seat or a bed (state bag `resting`, set by MyCity_Seats
     and MyCity_Ambulance).

     MyCity_Seats turns their collision off, so no raycast can hit them: the eye
     went through the body and found the bed. They are looked for here by the
     position of their bones along the camera's line instead. ]]

local GetPedBoneCoords = GetPedBoneCoords
local GetEntityCoords = GetEntityCoords

-- head, chest, pelvis, knees, feet
local BONES = { 31086, 24818, 11816, 63931, 36864, 14201, 52301 }
-- what must be in sight of the player: head, chest, pelvis
local SIGHT_BONES = 3
local SIGHT_LIFT = vec3(0.0, 0.0, 0.3) -- above the mattress

local RADIUS = 0.3        -- m between the camera's line and a bone
local KEEP_RADIUS = 0.45  -- the same for the one already targeted: breathing must not close a menu
local RANGE = 8.0         -- m from the player, just past ox_target's longest default distance
local COVER = 0.6         -- m the bed's collision may stand in front of the body

local function cameraLine()
    local rot = GetFinalRenderedCamRot(2)
    local x, z = math.rad(rot.x), math.rad(rot.z)
    local flat = math.abs(math.cos(x))
    return GetFinalRenderedCamCoord(), vec3(-math.sin(z) * flat, math.cos(z) * flat, math.sin(x))
end

--- No wall between the player and the body (map only: beds and chairs are objects).
local function inSight(ped)
    local from = GetPedBoneCoords(cache.ped, BONES[1], 0.0, 0.0, 0.0)

    for i = 1, SIGHT_BONES do
        local to = GetPedBoneCoords(ped, BONES[i], 0.0, 0.0, 0.0) + SIGHT_LIFT
        local handle = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, cache.ped, 4)
        local _, hit = GetShapeTestResult(handle)
        if not hit or hit == 0 then return true end
    end

    return false
end

---@param playerCoords vector3
---@param blockedAt? vector3 where the raycast stopped, nil if it hit nothing
---@param current? number entity targeted until now
---@return number? ped
---@return vector3? coords the point of the body aimed at
return function(playerCoords, blockedAt, current)
    local from, direction
    local found, foundCoords, limit

    for _, player in ipairs(GetActivePlayers()) do
        if player ~= cache.playerId then
            local ped = GetPlayerPed(player)

            if ped ~= 0 and #(GetEntityCoords(ped) - playerCoords) <= RANGE
                and Player(GetPlayerServerId(player)).state.resting and IsEntityVisible(ped) then
                if not from then
                    from, direction = cameraLine()
                    limit = blockedAt and #(blockedAt - from) + COVER or 20.0
                end

                local radius = ped == current and KEEP_RADIUS or RADIUS
                local nearest, nearestCoords

                for i = 1, #BONES do
                    local bone = GetPedBoneCoords(ped, BONES[i], 0.0, 0.0, 0.0)
                    local offset = bone - from
                    local along = offset.x * direction.x + offset.y * direction.y + offset.z * direction.z

                    if along > 0.0 and along < (nearest or limit) and #(offset - direction * along) <= radius then
                        nearest, nearestCoords = along, bone
                    end
                end

                if nearest and inSight(ped) then
                    found, foundCoords, limit = ped, nearestCoords, nearest
                end
            end
        end
    end

    return found, foundCoords
end
