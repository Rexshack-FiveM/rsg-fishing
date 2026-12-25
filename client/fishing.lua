-- With the rod in hand: casting, waiting, striking and the fight. What bites is decided by the server.
local notify = Sea.notify
local rodProp, fishPed = nil, nil
local line          -- the line in the water: { id, at, stage = 'cast'|'wait'|'bite'|'strike'|'fight'|'choose'|'end' }
local bait          -- the bait that goes on the hook
local place, hold, empty -- what the server said about the last cast
local ANIM, IDLE = 'amb@world_human_stand_fishing@idle_a', 'amb@world_human_stand_fishing@base'
local UNARMED = joaat('WEAPON_UNARMED')
local REEL, STOP, BAIT, YES, NO = 24, 73, 44, 47, 38 -- left mouse button, X, Q, G, E

local function count(name)
    local ok, n = pcall(function() return exports['rsg-inventory']:GetItemCount(name) end)
    return ok and tonumber(n) or 0
end

local function pickBait(from)
    local list = Config.Baits
    local start = 0
    for i, b in ipairs(list) do if b == bait then start = i end end
    if not from and bait and count(bait) > 0 then return end
    for step = 1, #list do
        local b = list[(start + step - 1) % #list + 1]
        if count(b) > 0 then bait = b return end
    end
    if count(bait or '') < 1 then bait = nil end
end

---------------------------------------------------------------- what can be seen
local function removeFish()
    if fishPed and DoesEntityExist(fishPed) then DeleteEntity(fishPed) end
    fishPed = nil
end

local function removeRod()
    if rodProp and DoesEntityExist(rodProp) then DeleteEntity(rodProp) end
    rodProp = nil
end

local function makeRod(ped)
    local model = joaat('prop_fishing_rod_01')
    if not Sea.loadModel(model) then return end
    local pos = GetEntityCoords(ped)
    local o = CreateObject(model, pos.x, pos.y, pos.z, true, true, false)
    SetModelAsNoLongerNeeded(model)
    if o == 0 then return end
    SetEntityCollision(o, false, false)
    AttachEntityToEntity(o, ped, GetPedBoneIndex(ped, 60309), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    rodProp = o
end

local function play(ped, dict, name)
    if IsEntityPlayingAnim(ped, dict, name, 3) then return end
    if Sea.loadDict(dict) then TaskPlayAnim(ped, dict, name, 4.0, -4.0, -1, 49, 0.0, false, false, false) end
end

local function tip(ped)
    if rodProp and DoesEntityExist(rodProp) then
        local _, top = GetModelDimensions(GetEntityModel(rodProp))
        return GetOffsetFromEntityInWorldCoords(rodProp, 0.0, 0.0, top.z)
    end
    return GetOffsetFromEntityInWorldCoords(ped, 0.0, 0.8, 1.0)
end

-- The fish on the line, for this player only.
local function makeFish(name, at)
    if not Config.ShowFish or not name then return end
    CreateThread(function()
        local model, mine = joaat(name), line
        if not Sea.loadModel(model) then return end
        if line ~= mine or line.stage ~= 'fight' then SetModelAsNoLongerNeeded(model) return end
        local ped = CreatePed(28, model, at.x, at.y, at.z - 0.8, 0.0, false, false)
        SetModelAsNoLongerNeeded(model)
        if ped == 0 then return end
        fishPed = ped
        SetEntityAsMissionEntity(ped, true, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetEntityInvincible(ped, true)
        SetEntityCollision(ped, false, false)
        FreezeEntityPosition(ped, true)
    end)
end

---------------------------------------------------------------- the water
-- The height of the water at a place, or nil when there is land, a pier or something in the way.
local function water(from, x, y)
    local ok, z = GetWaterHeight(x, y, from.z + 1.0)
    if not ok or z < -50.0 then -- rivers
        local res, height = TestVerticalProbeAgainstAllWater(x, y, from.z + 2.0, 1)
        if res ~= 1 and res ~= true or type(height) ~= 'number' then return end
        z = height
    end
    if z > from.z + 1.5 or from.z - z > 40.0 then return end
    local found, floor = GetGroundZFor_3dCoord(x, y, from.z + 3.0, false)
    if found and floor > z - 0.25 then return end
    return z
end

local function blocked(ped, from, to)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z + 0.3, 1 + 16, ped, 7)
    local _, hit = GetShapeTestResult(ray)
    return hit == 1 or hit == true
end

-- The boat under the player's feet, as a network id.
local function boatUnder(ped)
    if not IsPedOnVehicle(ped) then return end
    local pos, best, gap = GetEntityCoords(ped), nil, Config.BoatReach
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if GetVehicleClass(veh) == 14 then
            local d = #(pos - GetEntityCoords(veh))
            if d < gap then best, gap = veh, d end
        end
    end
    if best and NetworkGetEntityIsNetworked(best) then return NetworkGetNetworkIdFromEntity(best) end
end

---------------------------------------------------------------- the panel
local sent = 0
local function panel(extra)
    sent = GetGameTimer()
    local msg = { action = 'panel', position = Config.Panel, labels = Sea.labels(), stage = line and line.stage or 'ready', bait = bait, baits = bait and count(bait) or 0,
        rod = Sea.rod, place = place, hold = hold, empty = empty, licence = Sea.licensed() }
    for k, v in pairs(extra or {}) do msg[k] = v end
    SendNUIMessage(msg)
end

local function over(key, kind, ...)
    line = nil
    removeFish()
    ClearPedSecondaryTask(PlayerPedId())
    SendNUIMessage({ action = 'fight' })
    if key then notify(key, kind or 'error', ...) end
end

local function result(res)
    if type(res) ~= 'table' or not res.ok then return over(type(res) == 'table' and res.err or 'err_generic') end
    if res.junk then return over(res.item and 'junk_item' or 'junk', 'info') end
    if res.released then return over('released', 'success') end
    if res.hold then hold = res.hold end
    if res.choose then
        line.stage, line.till = 'choose', GetGameTimer() + res.choose * 1000
        removeFish()
        SendNUIMessage({ action = 'fight' })
        SendNUIMessage({ action = 'card', name = res.name, kg = res.kg, record = res.record, choose = res.choose })
        return
    end
    over()
    if res.back then return notify(res.back, 'warn') end
    SendNUIMessage({ action = 'card', name = res.name, kg = res.kg, record = res.record, protected = res.protected })
    PlaySoundFrontend(-1, 'PICK_UP', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
end

---------------------------------------------------------------- steps
local function cast(power)
    local ped = PlayerPedId()
    local from, dir = GetEntityCoords(ped), GetGameplayCamRot(2).z
    local reach = Config.Cast.min + (Config.Cast.max - Config.Cast.min) * power
    local a = math.rad(dir)
    local x, y = from.x - math.sin(a) * reach, from.y + math.cos(a) * reach
    local z = water(from, x, y)
    local head = vector3(from.x, from.y, from.z + 0.9)
    if not z or blocked(ped, head, vector3(x, y, z)) then return notify('err_water', 'warn') end
    pickBait()
    if not bait then return notify('err_bait', 'warn') end
    SetEntityHeading(ped, dir)
    local mine = { stage = 'cast', at = vector3(x, y, z) }
    line = mine
    CreateThread(function()
        local res = Callback.await('cast', Sea.rod, bait, x, y, z, boatUnder(ped))
        if line ~= mine then
            if res and res.ok then Callback.await('reelIn', res.id) end
            return
        end
        if not res or not res.ok then return over(res and res.err or 'err_generic') end
        mine.id, mine.stage = res.id, 'wait'
        place, hold, empty = res.where, res.hold, res.empty
        panel()
    end)
end

RegisterNetEvent('rsg-fishing:client:bite', function(id, power, model)
    if not line or line.id ~= id then return end
    line.stage, line.power, line.model, line.till = 'bite', power, model, GetGameTimer() + Config.Bite.window * 1000
    PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    panel()
end)

RegisterNetEvent('rsg-fishing:client:over', function(id, key)
    if line and line.id == id then over(key) end
end)

local function strike(mine)
    mine.stage = 'strike'
    CreateThread(function()
        local res = Callback.await('strike', mine.id)
        if line ~= mine then return end
        if not res or not res.ok then return over('got_away', 'warn') end
        mine.fight, mine.stage = Reel.new(mine.power, res.dist), 'fight'
        makeFish(mine.model, mine.at)
        panel()
    end)
end

local function finish(mine, how)
    mine.stage = 'end'
    CreateThread(function()
        local res = Callback.await('finish', mine.id, how)
        if line ~= mine then return end
        if how == 'snap' then return over('snapped') end
        if how == 'lost' then return over('got_away', 'warn') end
        result(res)
    end)
end

local function choose(mine, keeping)
    mine.stage = 'end'
    SendNUIMessage({ action = 'card' })
    CreateThread(function()
        local res = Callback.await('choose', mine.id, keeping)
        if line == mine then result(res) end
    end)
end

---------------------------------------------------------------- the loop
local lastFight = 0
local function fightFrame(ped, mine, dt)
    local s = mine.fight
    local how = Reel.step(s, dt, IsDisabledControlPressed(0, REEL))
    local now, pos = GetGameTimer(), GetEntityCoords(ped)
    local from = mine.at
    -- The fish comes from where it took the bait towards the player, and swings to the sides.
    local part = math.max(0.0, math.min(1.0, s.dist / s.start))
    local side = math.sin(now / 900.0) * (s.running and 1.6 or 0.6) * math.min(1.0, s.dist / 8.0)
    local dx, dy = from.x - pos.x, from.y - pos.y
    local len = math.max(0.1, math.sqrt(dx * dx + dy * dy))
    mine.float = vector3(pos.x + dx * part - dy / len * side, pos.y + dy * part + dx / len * side, from.z)
    if fishPed and DoesEntityExist(fishPed) then
        SetEntityCoordsNoOffset(fishPed, mine.float.x, mine.float.y, from.z - 0.7, false, false, false)
        SetEntityHeading(fishPed, GetHeadingFromVector_2d(dx, dy) + math.cos(now / 900.0) * 40.0)
    end
    if now - lastFight > 45 or how then
        lastFight = now
        SendNUIMessage({ action = 'fight', tension = s.tension, dist = math.max(0, math.floor(s.dist)), running = s.running })
    end
    if how then finish(mine, how) end
end

local function draw(ped, mine)
    local at = mine.float or mine.at
    local dip = mine.stage == 'bite' and -0.18 or math.sin(GetGameTimer() / 400.0) * 0.02
    local from = tip(ped)
    DrawLine(from.x, from.y, from.z, at.x, at.y, at.z + dip, 230, 230, 230, 160)
    DrawMarker(28, at.x, at.y, at.z + 0.03 + dip, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.07, 0.07, 0.09, 251, 146, 60, 230, false, false, 2, false, nil, nil, false)
end

-- Puts the rod away.
function Sea.stop()
    if not Sea.rod then return end
    Sea.rod = nil
    if line and line.id and line.stage ~= 'choose' and line.stage ~= 'end' then
        local id = line.id
        CreateThread(function() Callback.await('reelIn', id) end)
    end
    line = nil
    removeFish()
    removeRod()
    local ped = PlayerPedId()
    StopAnimTask(ped, ANIM, 'idle_c', 2.0)
    StopAnimTask(ped, IDLE, 'base', 2.0)
    SendNUIMessage({ action = 'hide' })
end

local function fit(ped)
    return not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, true) and not IsPedSwimming(ped) and not IsPedRagdoll(ped) and not IsPedFalling(ped)
end

local function start(name)
    local ped = PlayerPedId()
    if not fit(ped) then return notify('err_generic', 'error') end
    if GetSelectedPedWeapon(ped) ~= UNARMED then return notify('err_weapon', 'warn') end
    Sea.rod = name
    line, place, hold, empty = nil, nil, nil, nil
    pickBait()
    makeRod(ped)
    panel()
    CreateThread(function()
        local charge, last = nil, GetGameTimer()
        while Sea.rod == name do
            Wait(0)
            ped = PlayerPedId()
            local now = GetGameTimer()
            local dt = math.min(0.1, (now - last) / 1000)
            last = now
            if not fit(ped) or GetSelectedPedWeapon(ped) ~= UNARMED then break end
            for _, c in ipairs({ 24, 25, 44, 47, 38, 73, 140, 141, 142, 257, 263 }) do DisableControlAction(0, c, true) end
            local focus = Sea.pageOpen() or IsNuiFocused() or IsPauseMenuActive()
            local mine = line
            if mine then
                for _, c in ipairs({ 21, 22, 30, 31, 32, 33, 34, 35, 36 }) do DisableControlAction(0, c, true) end
                play(ped, ANIM, 'idle_c')
                if mine.stage ~= 'choose' and mine.stage ~= 'end' then draw(ped, mine) end
                if mine.stage == 'bite' then
                    if not focus and IsDisabledControlJustPressed(0, REEL) then strike(mine)
                    elseif now > mine.till then over('missed', 'warn') end
                elseif mine.stage == 'fight' then
                    fightFrame(ped, mine, dt)
                elseif mine.stage == 'choose' then
                    if now > mine.till or not focus and IsDisabledControlJustPressed(0, NO) then choose(mine, false)
                    elseif not focus and IsDisabledControlJustPressed(0, YES) then choose(mine, true) end
                elseif mine.stage == 'wait' and not focus and IsDisabledControlJustPressed(0, STOP) then
                    CreateThread(function() Callback.await('reelIn', mine.id) end)
                    over()
                end
            else
                play(ped, IDLE, 'base')
                if focus then charge = nil
                elseif IsDisabledControlJustPressed(0, STOP) then break
                elseif IsDisabledControlJustPressed(0, BAIT) then
                    pickBait(true)
                    panel()
                elseif IsDisabledControlPressed(0, REEL) then
                    charge = charge or now
                    SendNUIMessage({ action = 'charge', value = math.min(1.0, (now - charge) / 1000 / Config.Cast.charge) })
                elseif charge then
                    SendNUIMessage({ action = 'charge' })
                    cast(math.min(1.0, (now - charge) / 1000 / Config.Cast.charge))
                    charge = nil
                end
            end
            if now - sent > 1000 then
                if not mine then pickBait() end
                if count(name) < 1 then break end
                panel()
            end
        end
        if Sea.rod == name then Sea.stop() end
    end)
end

RegisterNetEvent('rsg-fishing:client:rod', function(name)
    if not Config.Rods[name] then return end
    if Sea.rod then
        local same = Sea.rod == name
        Sea.stop()
        if same then return end
        Wait(200)
    end
    start(name)
end)

exports('IsFishing', function() return Sea.rod ~= nil end)
