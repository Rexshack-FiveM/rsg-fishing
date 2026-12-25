-- Casting, bites, the fight and what happens with the fish. A player's game only plays the fight; when, what and how big is decided here.
local core, inv, people, holds = Sea.core, Sea.inv, Sea.people, Sea.holds
local fail, notify, flat = Sea.fail, Sea.notify, Sea.flat
local lines = {}   -- [src] = the line in the water: { id, stage = 'wait'|'bite'|'fight'|'choose', at, from, where, rod, bait, boat, fish }
local tests = {}   -- [src] = { name, grams } for the staff command
local cells = {}   -- how much was taken from each part of the water
local nextId = 0

---------------------------------------------------------------- the water
local function cellOf(at)
    local C = Config.Stock
    local key = ('%d:%d'):format(math.floor(at.x / C.cell), math.floor(at.y / C.cell))
    local c, now = cells[key], os.time()
    if c then
        c.n = math.max(0, c.n - (now - c.at) / (C.minutes * 60))
        c.at = now
        if c.n == 0 then cells[key] = nil end
    end
    return cells[key], key
end
local function taken(at) local c = cellOf(at) return c and c.n or 0 end
local function take(at)
    local c, key = cellOf(at)
    if not c then c = { n = 0, at = os.time() } cells[key] = c end
    c.n = math.min(Config.Stock.max, c.n + 1)
end

local function world()
    if GetResourceState('rsg-weather') ~= 'started' then return 12, 'CLEAR' end
    local ok, hour = pcall(function() return (exports['rsg-weather']:GetTime()) end)
    local ok2, weather = pcall(function() return exports['rsg-weather']:GetWeather() end)
    return ok and tonumber(hour) or 12, ok2 and weather or 'CLEAR'
end

local function within(hour, from, to)
    if from <= to then return hour >= from and hour < to end
    return hour >= from or hour < to
end

local function pickFish(line)
    local hour, weather = world()
    local wet = weather == 'RAIN' or weather == 'THUNDER'
    local list, sum = {}, 0
    for _, name in ipairs(FishNames) do
        local f = Fish[name]
        local w = f.where[line.where] or 0
        if w > 0 and (not f.boat or line.boat) then
            w = w * (f.bait == line.bait and 1.8 or 0.7)
            if f.hours and within(hour, f.hours[1], f.hours[2]) then w = w * f.hours[3] end
            if wet and f.rain then w = w * f.rain end
            sum = sum + w
            list[#list + 1] = { name, w }
        end
    end
    local r = math.random() * sum
    local name
    for _, e in ipairs(list) do
        name = e[1]
        r = r - e[2]
        if r < 0 then break end
    end
    local f = Fish[name]
    local size = math.random() ^ f.skew * math.max(0.3, 1.0 - taken(line.at) * Config.Stock.size)
    return name, math.floor((f.kg[1] + (f.kg[2] - f.kg[1]) * size) * 1000)
end

---------------------------------------------------------------- the boat
-- The boat behind a network id, when the player is on it. Otherwise nil.
local function boatOf(src, net, pos)
    net = math.tointeger(net)
    if not net or net <= 0 then return end
    local ent = NetworkGetEntityFromNetworkId(net)
    if not ent or ent == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 or GetVehicleType(ent) ~= 'boat' then return end
    if flat(GetEntityCoords(ent), pos) > Config.BoatReach then return end
    return ent
end

-- The hold of a boat. An entity number can be used again by the game, so the network id is kept too.
function Sea.holdOf(boat, make)
    local h, net = holds[boat], NetworkGetNetworkIdFromEntity(boat)
    if h and h.net ~= net then holds[boat] = nil h = nil end
    if not h and make then h = { net = net, grams = 0, list = {} } holds[boat] = h end
    return h
end

local function holdFor(src, boat)
    local h = Sea.holdOf(boat)
    return { kg = h and Sea.kg(h.grams) or '0.0', max = math.floor(Config.Hold / 1000) }
end

---------------------------------------------------------------- casting
-- The rod with the least left in it, so one is finished before the next.
local function rodSlot(src, name)
    local best, left
    for _, s in ipairs(inv:Search(src, 'slots', name) or {}) do
        local d = s.metadata and tonumber(s.metadata.durability) or 100
        if not left or d < left then best, left = s.slot, d end
    end
    return best, left
end

local function wear(src, name, amount)
    local slot, left = rodSlot(src, name)
    if not slot then return end
    left = left - amount
    if left > 0 then inv:SetDurability(src, slot, left) return end
    if inv:RemoveItem(src, name, 1, nil, slot) then notify(src, 'rod_broke', 'error') end
end

local function drop(src) lines[src] = nil end

local function bite(src, line)
    if lines[src] ~= line or line.stage ~= 'wait' then return end
    local pos = Sea.pos(src)
    if not pos or flat(pos, line.at) > 60.0 or not line.boat and flat(pos, line.from) > 12.0
        or line.boat and (not DoesEntityExist(line.boat) or flat(GetEntityCoords(line.boat), pos) > Config.BoatReach) then
        drop(src)
        return TriggerClientEvent('rsg-fishing:client:over', src, line.id, 'err_moved')
    end
    if not inv:RemoveItem(src, line.bait, 1) then
        drop(src)
        return TriggerClientEvent('rsg-fishing:client:over', src, line.id, 'err_bait')
    end
    local test = tests[src]
    tests[src] = nil
    line.stage = 'bite'
    if not test and math.random() < Config.Bite.junk then
        line.fish = { junk = true }
        TriggerClientEvent('rsg-fishing:client:bite', src, line.id, 0.25)
    else
        local name, grams
        if test then name, grams = test.name, test.grams else name, grams = pickFish(line) end
        local f = Fish[name]
        line.fish = { name = name, grams = grams }
        local size = math.max(0, math.min(1, (grams / 1000 - f.kg[1]) / (f.kg[2] - f.kg[1])))
        TriggerClientEvent('rsg-fishing:client:bite', src, line.id, f.power * (0.65 + 0.35 * size) / Config.Rods[line.rod].strength, f.model or grams < 15000 and 'a_c_fish' or nil)
    end
    SetTimeout(math.floor(Config.Bite.window * 1000) + 2500, function()
        if lines[src] == line and line.stage == 'bite' then drop(src) end
    end)
end

Sea.guarded('cast', function(src, rod, bait, x, y, z, net)
    if not Config.Rods[rod or ''] then return fail('err_generic') end
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if not x or not y or not z or x ~= x or y ~= y or z ~= z then return fail('err_generic') end
    if lines[src] and lines[src].stage == 'choose' then Sea.release(src, lines[src]) end
    drop(src)
    local pos = Sea.pos(src)
    if not pos then return fail('err_generic') end
    local at = vector3(x, y, z)
    if flat(pos, at) > Config.Cast.max + 6.0 or math.abs(pos.z - z) > 45.0 then return fail('err_water') end
    local boat = boatOf(src, net, pos)
    if boat and #GetEntityVelocity(boat) > Config.BoatSpeed then return fail('err_anchor') end
    local where = WaterAt(x, y, z, boat ~= nil)
    if not where then return fail('err_water') end
    if not rodSlot(src, rod) then return fail('err_rod') end
    local known = false
    for _, b in ipairs(Config.Baits) do if b == bait then known = true end end
    if not known or (inv:GetItemCount(src, bait) or 0) < 1 then return fail('err_bait') end
    wear(src, rod, Config.Rods[rod].wear)
    nextId = nextId + 1
    local line = { id = nextId, stage = 'wait', at = at, from = pos, where = where, rod = rod, bait = bait, boat = boat }
    lines[src] = line
    local B = Config.Bite
    local hour, weather = world()
    local wait = B.wait[1] + math.random() * (B.wait[2] - B.wait[1])
    wait = wait * (B.weather[weather] or 1.0) * (1.0 + taken(at) * Config.Stock.wait)
    if within(hour, 5, 8) or within(hour, 18, 21) then wait = wait * B.dawn end
    if where == 'deep' then wait = wait * B.deep end
    if tests[src] then wait = 3 end
    SetTimeout(math.floor(wait * 1000), function()
        local ok, err = pcall(bite, src, line)
        if not ok then
            print(('^1[rsg-fishing] bite failed: %s^0'):format(err))
            if lines[src] == line then drop(src) TriggerClientEvent('rsg-fishing:client:over', src, line.id, 'err_generic') end
        end
    end)
    return { ok = true, id = line.id, where = where, empty = taken(at) >= Config.Stock.max * 0.4, hold = boat and holdFor(src, boat) or nil }
end)

Sea.guarded('reelIn', function(src, id)
    local line = lines[src]
    if line and line.id == id and line.stage ~= 'choose' then drop(src) end
    return { ok = true }
end)

Sea.guarded('strike', function(src, id)
    local line = lines[src]
    local pos = Sea.pos(src)
    if not line or line.id ~= id or line.stage ~= 'bite' or not pos then return fail('err_generic') end
    line.stage, line.hookedAt = 'fight', GetGameTimer()
    line.dist = math.max(4.0, #(pos - line.at))
    return { ok = true, dist = line.dist }
end)

---------------------------------------------------------------- the fish
local function countCatch(src)
    local p, R = people[src], Config.Reputation
    p.caught = p.caught + 1
    Sea.save(src)
    if R and Sea.licensed(src) and p.caught % R.every == 0 then Sea.reputation(src, 'citizen', R.catch, 'job_fishing') end
end

function Sea.fishData(name, grams)
    return { grams = grams, weight = grams, label = ('%s (%s kg)'):format(L('item_' .. name), Sea.kg(grams)) }
end

-- Puts the fish in the hold of the boat or in the player's pockets. Returns the answer for the player's game.
local function keep(src, line)
    local name, grams = line.fish.name, line.fish.grams
    local out = { ok = true, name = name, kg = Sea.kg(grams), record = line.fish.record }
    drop(src)
    if line.boat then
        if not DoesEntityExist(line.boat) then return fail('err_moved') end
        local h = Sea.holdOf(line.boat, true)
        if h.grams + grams > Config.Hold then
            out.back = 'err_hold_full'
            return out
        end
        h.grams = h.grams + grams
        h.list[#h.list + 1] = { name = name, grams = grams, cid = people[src].cid }
        out.hold = holdFor(src, line.boat)
    elseif not inv:AddItem(src, name, 1, Sea.fishData(name, grams)) then
        out.back = 'err_space'
        return out
    end
    take(line.at)
    countCatch(src)
    if Fish[name].protected then
        out.protected = true
        local R = Config.Reputation
        if R then
            Sea.reputation(src, 'citizen', R.poachCitizen, 'crime_poaching')
            Sea.reputation(src, 'street', R.poachStreet, 'crime_poaching')
        end
        TriggerClientEvent('rsg-fishing:client:fence', src)
        Sea.log(Config.LogPoaching, 'protected', src, 'Protected fish kept', 'warn', { { name = 'Fish', value = name }, { name = 'Weight', value = Sea.kg(grams) .. ' kg' } })
    end
    if not Sea.licensed(src) and math.random() < Config.Poaching.chance then Sea.report(src, 'alert_poaching', line.from) end
    return out
end

function Sea.release(src, line)
    drop(src)
    local p = people[src]
    if not p then return end
    take(line.at)
    p.released = p.released + 1
    Sea.save(src)
    if Config.Reputation and Sea.licensed(src) then Sea.reputation(src, 'citizen', Config.Reputation.release, 'job_fishing') end
end

Sea.guarded('finish', function(src, id, result)
    local line = lines[src]
    if not line or line.id ~= id or line.stage ~= 'fight' then return fail('err_generic') end
    if result ~= 'landed' then
        drop(src)
        if result == 'snap' then wear(src, line.rod, Config.Rods[line.rod].snap) end
        return { ok = true }
    end
    local took, pos = (GetGameTimer() - line.hookedAt) / 1000, Sea.pos(src)
    if not pos or took > 420 or flat(pos, line.at) > 70.0 then drop(src) return fail('err_moved') end
    -- Nobody can reel this fast: the fight was not played.
    if took < Reel.least(line.dist) * 0.85 - 0.5 then
        drop(src)
        if GetResourceState('rsg-anticheat') == 'started' then
            exports['rsg-anticheat']:Flag(src, 'fishing', ('%.0f m of line in %.1f s'):format(line.dist, took), 3)
        end
        return fail('err_generic')
    end
    if line.fish.junk then
        drop(src)
        local J = Config.JunkItem
        local got = J and math.random() < J.chance and inv:AddItem(src, J.name, 1) or false
        return { ok = true, junk = true, item = got }
    end
    line.fish.record = Sea.record(src, line.fish.name, line.fish.grams)
    if not Fish[line.fish.name].protected then return keep(src, line) end
    line.stage = 'choose'
    SetTimeout(Config.Protected.decide * 1000 + 1500, function()
        if lines[src] == line and line.stage == 'choose' then Sea.release(src, line) end
    end)
    return { ok = true, choose = Config.Protected.decide, name = line.fish.name, kg = Sea.kg(line.fish.grams), record = line.fish.record }
end)

Sea.guarded('choose', function(src, id, keeping)
    local line = lines[src]
    if not line or line.id ~= id or line.stage ~= 'choose' then return fail('err_generic') end
    if keeping == true then return keep(src, line) end
    Sea.release(src, line)
    return { ok = true, released = true }
end)

function Sea.forget(src) lines[src], tests[src] = nil, nil end

---------------------------------------------------------------- staff
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 or not IsPlayerAceAllowed(src, 'rsg.admin') or not people[src] then return end
        local name = args[1] or 'fish_bass'
        if not Fish[name] then name = Fish['fish_' .. name] and 'fish_' .. name or Fish['shark_' .. name] and 'shark_' .. name or nil end
        if not name then return notify(src, 'test_unknown', 'error', nil, table.concat(FishNames, ', ')) end
        local f, kg = Fish[name], tonumber(args[2])
        kg = kg and math.max(f.kg[1], math.min(f.kg[2], kg)) or (f.kg[1] + f.kg[2]) / 2
        tests[src] = { name = name, grams = math.floor(kg * 1000) }
        notify(src, 'test_set', 'info', nil, L('item_' .. name), Sea.kg(tests[src].grams))
    end, false)
end
