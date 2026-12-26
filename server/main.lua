-- Players, licences and what every part needs. The server decides what bites, what it weighs and what it is worth.
Sea = { core = exports['rsg-core'], inv = exports['rsg-inventory'], people = {}, holds = {}, records = {} }
-- people[src] = { cid, name, licence, caught, released, earned, day, sold }
-- holds[boat entity] = { kg, list = { { name, grams, cid } } }
-- records[species] = { cid, name, grams, at }
local core, inv, people = Sea.core, Sea.inv, Sea.people
local busy, reportedAt = {}, {}
Sea.ready = false

function Sea.fail(err) return { ok = false, err = err } end
local fail = Sea.fail
function Sea.notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'info' }) end
function Sea.log(on, event, src, title, level, fields)
    if on then core:Log('fishing', event, { src = src, title = title, level = level, fields = fields }) end
end
function Sea.kg(grams) return ('%.1f'):format(grams / 1000) end
function Sea.today() return math.floor(os.time() / 86400) end
function Sea.flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end

-- Cuffed or in jail (rsg-police).
local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end

-- Where the player is, when they are on their feet in the normal world and not held by the police. Otherwise nil.
function Sea.pos(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(ped, false) ~= 0 or held(src) then return end
    return GetEntityCoords(ped), ped
end

local function near(pos, npc) return Sea.flat(pos, npc) <= Config.Distance + 2.0 and math.abs(pos.z - npc.z) < 6.0 end
-- The number of the dock the player stands at, or nil.
function Sea.dock(src)
    local pos = Sea.pos(src)
    if not pos then return end
    for i, d in ipairs(Docks) do if near(pos, d.npc) then return i end end
end
function Sea.atFence(src)
    local pos = Sea.pos(src)
    return pos ~= nil and near(pos, Fence.npc)
end

function Sea.licensed(src)
    local p = people[src]
    return p ~= nil and p.licence > os.time()
end

-- Never throws.
function Sea.reputation(src, track, points, reason)
    if not Config.Reputation or (points or 0) == 0 or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        local ok, err = pcall(function() exports['rsg-reputation']:Add(src, track, points, reason) end)
        if not ok then print(('^1[rsg-fishing] reputation failed: %s^0'):format(err)) end
    end)
end

-- Somebody calls the police. They get the place, not the name.
function Sea.report(src, key, pos)
    local cfg, now = Config.Police, os.time()
    if not cfg or now - (reportedAt[src] or 0) < cfg.cooldown then return end
    reportedAt[src] = now
    Sea.notify(src, 'report_warn', 'warn')
    core:NotifyJob(cfg.job, { description = L(key), type = 'warn', icon = 'shield' })
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        local job = core:GetJob(id)
        if job and job.name == cfg.job then TriggerClientEvent('rsg-fishing:client:report', id, pos) end
    end
    Sea.log(Config.LogPoaching, 'report', src, key == 'alert_sale' and 'Protected fish sold: police told' or 'Fishing without a licence', 'warn',
        { { name = 'Place', value = ('%.0f, %.0f'):format(pos.x, pos.y) } })
end

-- One request at a time for each player, and an error never leaves the player stuck.
function Sea.guarded(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] or not people[src] then return fail('err_generic') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if not ok then print(('^1[rsg-fishing] %s failed: %s^0'):format(name, res)) return fail('err_generic') end
        return res
    end)
end

---------------------------------------------------------------- players
local function load(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    MySQL.insert.await('INSERT IGNORE INTO rsg_fishing (citizenid) VALUES (?)', { cid })
    local row = MySQL.single.await('SELECT licence_until, caught, released, earned, sold_day, sold FROM rsg_fishing WHERE citizenid = ?', { cid }) or {}
    if core:GetCitizenId(src) ~= cid then return end -- left or changed character meanwhile
    local data = core:GetPlayerData(src)
    local info = data and data.charinfo or {}
    local n = function(k) return tonumber(row[k]) or 0 end
    people[src] = { cid = cid, name = ('%s %s'):format(info.firstname or '?', info.lastname or ''):sub(1, 60), licence = n('licence_until'),
        caught = n('caught'), released = n('released'), earned = n('earned'), day = n('sold_day'), sold = n('sold') }
    TriggerClientEvent('rsg-fishing:client:licence', src, math.max(0, people[src].licence - os.time()))
end

function Sea.save(src)
    local p = people[src]
    if p then
        MySQL.update('UPDATE rsg_fishing SET licence_until = ?, caught = ?, released = ?, earned = ?, sold_day = ?, sold = ? WHERE citizenid = ?',
            { p.licence, p.caught, p.released, p.earned, p.day, p.sold, p.cid })
    end
end

Callback.register('licenceLeft', function(src)
    if not Sea.ready or not people[src] then return false end
    return { ok = true, left = math.max(0, people[src].licence - os.time()) }
end)

---------------------------------------------------------------- the records
-- Returns true when this is the biggest one of its kind so far.
function Sea.record(src, name, grams)
    local old, p = Sea.records[name], people[src]
    if not Sea.licensed(src) or old and grams <= old.grams then return false end
    local now = os.time()
    Sea.records[name] = { cid = p.cid, name = p.name, grams = grams, at = now }
    MySQL.update('INSERT INTO rsg_fishing_records (species, citizenid, name, grams, caught_at) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE citizenid = VALUES(citizenid), name = VALUES(name), grams = VALUES(grams), caught_at = VALUES(caught_at)',
        { name, p.cid, p.name, grams, now })
    Sea.log(Config.LogRecords, 'record', src, 'New fishing record', 'success', { { name = 'Fish', value = name }, { name = 'Weight', value = Sea.kg(grams) .. ' kg' } })
    return true
end

---------------------------------------------------------------- start and stop
local function items()
    for _ = 1, 60 do
        if GetResourceState('rsg-inventory') == 'started' then
            local ok, have = pcall(function() return inv:Items() end)
            if ok and type(have) == 'table' and next(have) then
                for name, def in pairs(Config.Items) do
                    if not have[name] then
                        local added, err = inv:AddItemDefinition(name, def)
                        if not added then print(('^1[rsg-fishing] item %s was not added: %s^0'):format(name, tostring(err))) end
                    end
                end
                for name in pairs(Config.Rods) do
                    inv:CreateUsableItem(name, function(src) if people[src] then TriggerClientEvent('rsg-fishing:client:rod', src, name) end end)
                end
                return
            end
        end
        Wait(1000)
    end
    print('^1[rsg-fishing] rsg-inventory did not start: the fishing items were not added^0')
end

MySQL.ready(function()
    if Config.AutoDatabase then
        MySQL.query.await([[CREATE TABLE IF NOT EXISTS rsg_fishing (citizenid VARCHAR(20) NOT NULL PRIMARY KEY, licence_until INT UNSIGNED NOT NULL DEFAULT 0,
            caught INT UNSIGNED NOT NULL DEFAULT 0, released INT UNSIGNED NOT NULL DEFAULT 0, earned INT UNSIGNED NOT NULL DEFAULT 0,
            sold_day INT UNSIGNED NOT NULL DEFAULT 0, sold INT UNSIGNED NOT NULL DEFAULT 0)]])
        MySQL.query.await([[CREATE TABLE IF NOT EXISTS rsg_fishing_records (species VARCHAR(40) NOT NULL PRIMARY KEY, citizenid VARCHAR(20) NOT NULL DEFAULT '',
            name VARCHAR(80) NOT NULL DEFAULT '', grams INT UNSIGNED NOT NULL DEFAULT 0, caught_at INT UNSIGNED NOT NULL DEFAULT 0)]])
    end
    for _, r in ipairs(MySQL.query.await('SELECT species, citizenid, name, grams, caught_at FROM rsg_fishing_records') or {}) do
        Sea.records[r.species] = { cid = r.citizenid, name = r.name, grams = tonumber(r.grams) or 0, at = tonumber(r.caught_at) or 0 }
    end
    Sea.ready = true
    for _, id in ipairs(GetPlayers()) do load(tonumber(id)) end
    items()
end)
-- A restarted rsg-inventory has forgotten the usable items.
AddEventHandler('onResourceStart', function(res)
    if res == 'rsg-inventory' and Sea.ready then CreateThread(items) end
end)

AddEventHandler('rsg-core:server:playerLoaded', function(src) if Sea.ready then load(src) end end)
local function gone(src)
    Sea.forget(src)
    people[src], busy[src], reportedAt[src] = nil, nil, nil
end
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)
-- The record itself stays on the board, without its owner.
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    if type(cid) ~= 'string' then return end
    MySQL.update('DELETE FROM rsg_fishing WHERE citizenid = ?', { cid })
    MySQL.update("UPDATE rsg_fishing_records SET citizenid = '', name = '' WHERE citizenid = ?", { cid })
    for _, r in pairs(Sea.records) do if r.cid == cid then r.cid, r.name = '', '' end end
end)

exports('HasLicence', function(src) return Sea.licensed(tonumber(src)) end)
exports('GetRecords', function()
    local out = {}
    for name, r in pairs(Sea.records) do out[name] = { name = r.name, grams = r.grams, at = r.at } end
    return out
end)
