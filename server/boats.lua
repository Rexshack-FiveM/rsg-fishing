-- Boats for rent, and the holds.
local core, people, holds = Sea.core, Sea.people, Sea.holds
local fail, notify, flat = Sea.fail, Sea.notify, Sea.flat
local rentals = {} -- [citizenid] = { ent, till, warned, seen, i }

local function online(cid)
    for src, p in pairs(people) do if p.cid == cid then return src end end
end

local function anyoneNear(pos, range)
    for _, id in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(id)
        if ped and ped ~= 0 and flat(GetEntityCoords(ped), pos) <= range then return true end
    end
    return false
end

local function alive(r) return DoesEntityExist(r.ent) and NetworkGetNetworkIdFromEntity(r.ent) == r.net end
local function finish(cid)
    local r = rentals[cid]
    rentals[cid] = nil
    if r and alive(r) then
        holds[r.ent] = nil
        DeleteEntity(r.ent)
    end
end

function Sea.boatPrice(i) return math.floor(Economy.Price('service', Config.Boats[i].price)) end
-- What the player has rented: the model and the seconds left, or nil.
function Sea.rental(src)
    local r = rentals[people[src].cid]
    if r and alive(r) then return { model = Config.Boats[r.i].model, left = math.max(0, r.till - os.time()) } end
end

local function freeBay(dock)
    for _, bay in ipairs(Docks[dock].bays) do
        local free = true
        for _, veh in ipairs(GetAllVehicles()) do
            if #(GetEntityCoords(veh) - vector3(bay.x, bay.y, bay.z)) < 7.0 then free = false break end
        end
        if free then return bay end
    end
end

local function makeBoat(model, at)
    local veh = CreateVehicleServerSetter(joaat(model), 'boat', at.x, at.y, at.z, at.w)
    local tries = 0
    while (not veh or veh == 0 or not DoesEntityExist(veh)) and tries < 40 do Wait(50) tries = tries + 1 end
    if veh and veh ~= 0 and DoesEntityExist(veh) then return veh end
end

Sea.guarded('rent', function(src, i)
    i = math.tointeger(i)
    local b, dock = Config.Boats[i or 0], Sea.dock(src)
    if not b or not dock then return fail('err_far') end
    local cid = people[src].cid
    local old = rentals[cid]
    if old and alive(old) then return fail('err_rented') end
    finish(cid)
    local bay = freeBay(dock)
    if not bay then return fail('err_bay') end
    local price = Sea.boatPrice(i)
    if not core:RemoveMoney(src, 'cash', price, 'service:boat_rental') then return fail('err_money') end
    local ent = makeBoat(b.model, bay)
    if not ent then
        core:PayCharacter(cid, 'cash', price, 'refund:boat_rental') -- making it took time, they may have left
        return fail('err_generic')
    end
    Economy.Collect(price, 'service:boat_rental')
    SetVehicleNumberPlateText(ent, ('%s%04d'):format(Config.Rent.plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(ent, 1)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(ent, 100) else Entity(ent).state:set('fuel', 100, true) end
    Entity(ent).state:set('rsg_fishing_boat', true, true)
    local now = os.time()
    rentals[cid] = { ent = ent, net = NetworkGetNetworkIdFromEntity(ent), till = now + Config.Rent.minutes * 60, seen = now, warned = {}, i = i }
    notify(src, 'rented', 'success', nil, Config.Rent.minutes)
    Sea.log(Config.LogRent, 'rental', src, 'Boat rented', 'info', { { name = 'Boat', value = b.model }, { name = 'Paid', value = '$' .. price } })
    return Sea.view(src)
end)

Sea.guarded('giveBack', function(src)
    local dock, cid = Sea.dock(src), people[src].cid
    local r = rentals[cid]
    if not dock then return fail('err_far') end
    if not r or not alive(r) then rentals[cid] = nil return fail('err_no_rental') end
    local at = GetEntityCoords(r.ent)
    if flat(at, Docks[dock].npc) > Config.SellRange then return fail('err_boat_far') end
    local h = Sea.holdOf(r.ent)
    if h and #h.list > 0 then return fail('err_hold_fish') end
    for seat = -1, 6 do
        if (GetPedInVehicleSeat(r.ent, seat) or 0) ~= 0 then return fail('err_aboard') end
    end
    if r.till - os.time() > (Config.Rent.minutes * 60) - 5 then return fail('err_generic') end
    finish(cid)
    notify(src, 'boat_back', 'success')
    return Sea.view(src)
end)

CreateThread(function()
    while true do
        Wait(15000)
        local now, gone = os.time(), {}
        for cid, r in pairs(rentals) do
            if not alive(r) then gone[#gone + 1] = cid
            else
                local src, left = online(cid), r.till - now
                for _, m in ipairs(Config.Rent.warn) do
                    if src and left > 0 and left <= m * 60 and not r.warned[m] then
                        r.warned[m] = true
                        notify(src, 'rent_ending', 'warn', nil, math.max(1, math.ceil(left / 60)))
                    end
                end
                local pos = GetEntityCoords(r.ent)
                if anyoneNear(pos, 200.0) then r.seen = now end
                if now - r.seen > Config.Rent.abandoned * 60 or left <= -Config.Rent.grace * 60 or left <= 0 and not anyoneNear(pos, 60.0) then
                    gone[#gone + 1] = cid
                    if src then notify(src, 'rent_over', 'info') end
                elseif left <= 0 and not r.warned.over then
                    r.warned.over = true
                    if src then notify(src, 'rent_grace', 'warn', nil, Config.Rent.grace) end
                end
            end
        end
        for _, cid in ipairs(gone) do finish(cid) end
        for ent, h in pairs(holds) do
            if not DoesEntityExist(ent) or NetworkGetNetworkIdFromEntity(ent) ~= h.net then holds[ent] = nil end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, r in pairs(rentals) do if alive(r) then DeleteEntity(r.ent) end end
end)
