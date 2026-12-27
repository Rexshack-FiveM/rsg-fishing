-- The people at the docks, the page and the map. The server decides everything that matters.
Sea = { licence = 0 }
local page, pageAt, people = false, nil, {}
local labels = LocaleTable()

function Sea.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'info' }) end
local notify = Sea.notify

function Sea.loadModel(model)
    if not IsModelInCdimage(model) then return false end
    RequestModel(model)
    local till = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < till do Wait(20) end
    return HasModelLoaded(model)
end

function Sea.loadDict(dict)
    RequestAnimDict(dict)
    local till = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < till do Wait(20) end
    return HasAnimDictLoaded(dict)
end

function Sea.pageOpen() return page end
function Sea.labels() return labels end
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function help(key)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

local function blip(b, sprite, colour, scale, key)
    SetBlipSprite(b, sprite)
    SetBlipColour(b, colour)
    SetBlipScale(b, scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandSetBlipName(b)
end

---------------------------------------------------------------- the page
local function close()
    if not page then return end
    page = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function show(res, at)
    if type(res) ~= 'table' or not res.ok then return notify(type(res) == 'table' and res.err or 'err_generic', 'error') end
    if res.licence then Sea.setLicence(res.licence) end
    pageAt = at or pageAt
    SendNUIMessage({ action = 'page', data = res, labels = labels })
    if page then return end
    page = true
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true) -- keeps push-to-talk working; every other control is off meanwhile
    CreateThread(function()
        while page do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true)
            if IsEntityDead(PlayerPedId()) or #(GetEntityCoords(PlayerPedId()) - pageAt) > Config.Distance + 5.0 then close() end
            Wait(0)
        end
    end)
end

RegisterNUICallback('close', function(_, cb) cb({}) close() end)
for _, name in ipairs({ 'licence', 'buy', 'rent', 'giveBack', 'sell', 'sellFence' }) do
    RegisterNUICallback(name, function(data, cb)
        cb({})
        if page then CreateThread(function()
            local res = Callback.await(name, type(data) == 'table' and data.index or nil, type(data) == 'table' and data.count or nil)
            if page then show(res) end
            SendNUIMessage({ action = 'idle' })
        end) end
    end)
end

---------------------------------------------------------------- the licence
function Sea.setLicence(left) Sea.licence = GetGameTimer() + (tonumber(left) or 0) * 1000 end
function Sea.licensed() return Sea.licence > GetGameTimer() end
RegisterNetEvent('rsg-fishing:client:licence', Sea.setLicence)

CreateThread(function()
    while true do
        local res = exports['rsg-core']:GetPlayerData() and Callback.await('licenceLeft')
        if res and res.ok then Sea.setLicence(res.left) end
        Wait(res and 300000 or 5000)
    end
end)

---------------------------------------------------------------- the docks
for i, d in ipairs(Docks) do
    people[i] = { at = d.npc, model = d.model, scenario = 'WORLD_HUMAN_CLIPBOARD', label = 'target_dock', prompt = 'prompt_dock', icon = 'fa-solid fa-fish', callback = 'open', option = 'fishing_dock' }
end
people[#people + 1] = { at = Fence.npc, model = Fence.model, scenario = Fence.scenario, label = 'target_fence', prompt = 'prompt_fence', icon = 'fa-solid fa-sack-dollar', callback = 'openFence', option = 'fishing_fence' }
for _, p in ipairs(people) do p.pos = vector3(p.at.x, p.at.y, p.at.z) end

local function open(p) if not page then show(Callback.await(p.callback), p.pos) end end

local function options(p)
    return { { name = p.option, label = L(p.label), icon = p.icon, distance = Config.Distance, onSelect = function() CreateThread(function() open(p) end) end } }
end

local function ground(x, y, z)
    local ok, g = GetGroundZFor_3dCoord(x, y, z + 2.0, false)
    return ok and math.abs(g - z) < 3.0 and g or z
end

local function removePerson(p)
    if p.zone and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(p.zone) end
    if p.ped then
        if p.target and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeLocalEntity(p.ped, { p.option }) end
        if DoesEntityExist(p.ped) then DeleteEntity(p.ped) end
    end
    p.ped, p.zone, p.target = nil, nil, nil
end

local function makePerson(p)
    for _, name in ipairs({ p.model, Config.Npc.Fallback }) do
        local model = joaat(name)
        if Sea.loadModel(model) then
            local ped = CreatePed(26, model, p.at.x, p.at.y, ground(p.at.x, p.at.y, p.at.z), p.at.w, false, false)
            SetModelAsNoLongerNeeded(model)
            if ped ~= 0 then
                p.ped = ped
                SetEntityAsMissionEntity(ped, true, true)
                SetBlockingOfNonTemporaryEvents(ped, true)
                SetEntityInvincible(ped, true)
                SetPedCanRagdoll(ped, false)
                FreezeEntityPosition(ped, true)
                TaskStartScenarioInPlace(ped, p.scenario, 0, true)
                return
            end
        end
    end
end

CreateThread(function()
    if Config.Blip then
        for _, d in ipairs(Docks) do
            local b = AddBlipForCoord(d.npc.x, d.npc.y, d.npc.z)
            SetBlipAsShortRange(b, true)
            blip(b, Config.Blip.sprite, Config.Blip.colour, Config.Blip.scale, 'blip_dock')
        end
    end
    while true do
        local pos = GetEntityCoords(PlayerPedId())
        for _, p in ipairs(people) do
            local gap = #(pos - p.pos)
            if gap < Config.Npc.Range then
                if p.ped and not DoesEntityExist(p.ped) then p.ped, p.target = nil, nil end
                if not p.ped and not p.zone then makePerson(p) end
                if p.ped and not p.target and useTarget() then
                    p.target = true
                    exports['rsg-target']:addLocalEntity(p.ped, options(p))
                elseif not p.ped and not p.zone and useTarget() then
                    p.zone = exports['rsg-target']:addSphereZone({ coords = p.pos + vector3(0.0, 0.0, 1.0), radius = 1.3, name = 'rsg-fishing:' .. p.option .. p.at.x, options = options(p) })
                end
            elseif gap > Config.Npc.Range + 20.0 and (p.ped or p.zone) then
                removePerson(p)
            end
        end
        Wait(1000)
    end
end)

-- A restarted rsg-target has forgotten everything; the loop above adds it again.
AddEventHandler('onClientResourceStart', function(res)
    if res == 'rsg-target' then for _, p in ipairs(people) do p.zone, p.target = nil, nil end end
end)

CreateThread(function()
    while true do
        local wait = 1000
        if not useTarget() and not page then
            local pos = GetEntityCoords(PlayerPedId())
            for _, p in ipairs(people) do
                local gap = #(pos - p.pos)
                if gap < 15.0 then
                    wait = 0
                    if gap < Config.Distance and not IsPedInAnyVehicle(PlayerPedId(), false) then
                        help(p.prompt)
                        if IsControlJustPressed(0, 38) then open(p) end
                    end
                end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the map
local groundBlips = {}
local function showGrounds(on)
    if on and #groundBlips == 0 then
        for _, g in ipairs(Grounds) do
            local b = AddBlipForRadius(g.x, g.y, 0.0, Grounds.radius)
            SetBlipColour(b, Config.GroundBlip.colour)
            SetBlipAlpha(b, Config.GroundBlip.alpha)
            groundBlips[#groundBlips + 1] = b
        end
    elseif not on then
        for _, b in ipairs(groundBlips) do RemoveBlip(b) end
        groundBlips = {}
    end
end

local function carriesRod()
    if GetResourceState('rsg-inventory') ~= 'started' then return false end
    for name in pairs(Config.Rods) do
        local ok, n = pcall(function() return exports['rsg-inventory']:GetItemCount(name) end)
        if ok and (tonumber(n) or 0) > 0 then return true end
    end
    return false
end

CreateThread(function()
    while Config.GroundBlip do
        local veh = GetVehiclePedIsIn(PlayerPedId(), false)
        showGrounds((Sea.rod ~= nil or veh ~= 0 and GetVehicleClass(veh) == 14) and carriesRod())
        Wait(2000)
    end
end)

-- For the police.
RegisterNetEvent('rsg-fishing:client:report', function(pos)
    if not Config.Police then return end
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    blip(b, 161, 47, 1.0, 'blip_report')
    SetTimeout(Config.Police.blipSeconds * 1000, function() if DoesBlipExist(b) then RemoveBlip(b) end end)
end)

-- Whoever keeps a protected fish hears about the man who buys them.
local fenceBlip
RegisterNetEvent('rsg-fishing:client:fence', function()
    if fenceBlip and DoesBlipExist(fenceBlip) then return end
    notify('fence_tip', 'info')
    local b = AddBlipForCoord(Fence.npc.x, Fence.npc.y, Fence.npc.z)
    fenceBlip = b
    blip(b, 500, 47, 0.8, 'blip_fence')
    SetTimeout(1800000, function() if DoesBlipExist(b) then RemoveBlip(b) end if fenceBlip == b then fenceBlip = nil end end)
end)

---------------------------------------------------------------- rented boats
-- The server makes the boat, and the game does not always start its engine by itself. An empty or wrecked one stays off.
CreateThread(function()
    local tries = 0
    while true do
        local wait, ped = 700, PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 and GetVehicleClass(veh) == 14 and GetPedInVehicleSeat(veh, -1) == ped and Entity(veh).state.rsg_fishing_boat then
            wait = 200
            if GetIsVehicleEngineRunning(veh) then tries = 15
            elseif tries < 15 or IsControlPressed(0, 71) then
                tries = tries + 1
                local fuel = tonumber(Entity(veh).state.fuel)
                if (not fuel or fuel > 0) and GetVehicleEngineHealth(veh) > 0 then
                    SetVehicleNeedsToBeHotwired(veh, false)
                    SetVehicleUndriveable(veh, false)
                    SetVehicleEngineOn(veh, true, false, false)
                end
            end
        else
            tries = 0
        end
        Wait(wait)
    end
end)

AddEventHandler('rsg-core:client:dataChanged', function(data)
    if data then return end
    Sea.licence = 0
    close()
    if Sea.stop then Sea.stop() end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    close()
    if Sea.stop then Sea.stop() end
    showGrounds(false)
    for _, p in ipairs(people) do removePerson(p) end
end)
