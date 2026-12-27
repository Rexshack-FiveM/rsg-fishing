-- The tackle shops, the licence and both buyers.
local core, inv, people, holds = Sea.core, Sea.inv, Sea.people, Sea.holds
local fail, notify, flat = Sea.fail, Sea.notify, Sea.flat

local function pay(sum) return sum > 0 and math.max(1, math.floor(Economy.Price('fare', math.floor(sum)))) or 0 end
local function licencePrice() return math.floor(Economy.Price('service', Config.Licence.price)) end
local function shopPrice(s) return math.floor(Economy.Price('shop', s.price, s.item)) end
local function maxPacks(s) return (s.count or 1) > 1 and Config.MaxPacks or 1 end

-- What this character can still sell today, in dollars before rsg-economy.
local function room(p)
    if Config.DailyLimit <= 0 then return math.huge end
    if p.day ~= Sea.today() then p.day, p.sold = Sea.today(), 0 end
    return math.max(0, Config.DailyLimit - p.sold)
end

local pocket = {}
for _, name in ipairs(FishNames) do if not Fish[name].boat then pocket[#pocket + 1] = name end end

-- The player's fish: in their pockets, and in the hold of boats near this buyer. protected: which kind.
local function catch(src, npc, protected)
    local list, cid = {}, people[src].cid
    local found = inv:Search(src, 'slots', pocket) or {}
    for _, name in ipairs(pocket) do
        local f = Fish[name]
        if (f.protected == true) == protected then
            for _, s in ipairs(found[name] or {}) do
                local grams = s.metadata and tonumber(s.metadata.grams) or f.kg[1] * 1000
                grams = math.max(100, math.min(f.kg[2] * 1000, grams))
                list[#list + 1] = { name = name, slot = s.slot, count = s.count, grams = grams, worth = f.price * grams / 1000 * s.count }
            end
        end
    end
    for ent in pairs(holds) do
        local h = DoesEntityExist(ent) and Sea.holdOf(ent)
        if h and flat(GetEntityCoords(ent), npc) <= Config.SellRange then
            for _, e in ipairs(h.list) do
                local f = Fish[e.name]
                if e.cid == cid and (f.protected == true) == protected then
                    list[#list + 1] = { name = e.name, hold = h, entry = e, count = 1, grams = e.grams, worth = f.price * e.grams / 1000 }
                end
            end
        end
    end
    return list
end

-- What the page shows: one line for each kind of fish.
local function summary(list)
    local by, out, sum = {}, {}, 0
    for _, c in ipairs(list) do
        local key = c.name .. (c.hold and ':b' or '')
        local e = by[key]
        if not e then e = { name = c.name, boat = c.hold ~= nil, count = 0, grams = 0, worth = 0 } by[key] = e out[#out + 1] = e end
        e.count, e.grams, e.worth = e.count + c.count, e.grams + c.grams * c.count, e.worth + c.worth
        sum = sum + c.worth
    end
    table.sort(out, function(a, b) return a.worth > b.worth end)
    for _, e in ipairs(out) do e.kg, e.worth, e.grams = Sea.kg(e.grams), pay(e.worth), nil end
    return out, pay(sum)
end

local function board()
    local out = {}
    for _, name in ipairs(FishNames) do
        local r, f = Sea.records[name], Fish[name]
        out[#out + 1] = { name = name, protected = f.protected == true, kg = r and Sea.kg(r.grams) or nil, by = r and r.name ~= '' and r.name or nil,
            where = f.where.fresh and 'fresh' or f.where.sea and 'sea' or 'deep', bait = f.bait }
    end
    return out
end

function Sea.view(src)
    local dock, p = Sea.dock(src), people[src]
    if not dock then return fail('err_far') end
    local shop, boats = {}, {}
    for i, s in ipairs(Config.Shop) do shop[i] = { item = s.item, count = s.count or 1, price = shopPrice(s), max = maxPacks(s) } end
    for i, b in ipairs(Config.Boats) do boats[i] = { model = b.model, price = Sea.boatPrice(i) } end
    local list, total = summary(catch(src, Docks[dock].npc, false))
    local left = room(p)
    return { ok = true, dock = Docks[dock].name, cash = core:GetMoney(src, 'cash') or 0, licence = math.max(0, p.licence - os.time()), licencePrice = licencePrice(),
        days = Config.Licence.days, shop = shop, boats = boats, rental = Sea.rental(src), minutes = Config.Rent.minutes, catch = list, total = total,
        left = left ~= math.huge and pay(left) or nil, records = board(), caught = p.caught, released = p.released, earned = p.earned }
end

local function fenceView(src)
    if not Sea.atFence(src) then return fail('err_far') end
    local list, total = summary(catch(src, Fence.npc, true))
    local left = room(people[src])
    return { ok = true, fence = true, cash = core:GetMoney(src, 'cash') or 0, catch = list, total = total, left = left ~= math.huge and pay(left) or nil }
end

Sea.guarded('open', function(src) return Sea.view(src) end)
Sea.guarded('openFence', fenceView)

Sea.guarded('licence', function(src)
    if not Sea.dock(src) then return fail('err_far') end
    local p, now, price = people[src], os.time(), licencePrice()
    local till = math.max(p.licence, now) + Config.Licence.days * 86400
    if till > now + Config.Licence.maxDays * 86400 then return fail('err_licence_max') end
    if not core:RemoveMoney(src, 'cash', price, 'service:fishing_licence') then return fail('err_money') end
    Economy.Collect(price, 'service:fishing_licence')
    p.licence = till
    Sea.save(src)
    local days = math.ceil((till - now) / 86400)
    TriggerClientEvent('rsg-fishing:client:licence', src, till - now)
    notify(src, 'licence_bought', 'success', nil, days)
    Sea.log(Config.LogLicence, 'licence', src, 'Fishing licence bought', 'info', { { name = 'Paid', value = '$' .. price }, { name = 'Days', value = tostring(days) } })
    return Sea.view(src)
end)

Sea.guarded('buy', function(src, i, packs)
    local s = Config.Shop[math.tointeger(i) or 0]
    if not s or not Sea.dock(src) then return fail('err_far') end
    packs = packs == nil and 1 or math.tointeger(packs)
    if not packs or packs < 1 or packs > maxPacks(s) then return fail('err_generic') end
    local count, price = (s.count or 1) * packs, shopPrice(s) * packs
    if not inv:CanCarryItem(src, s.item, count) then return fail('err_carry') end
    if not core:RemoveMoney(src, 'cash', price, 'shop:fishing') then return fail('err_money') end
    if not inv:AddItem(src, s.item, count) then
        core:AddMoney(src, 'cash', price, 'refund:fishing')
        return fail('err_carry')
    end
    Economy.Collect(price, 'shop:fishing')
    Economy.Demand(s.item, count)
    notify(src, 'bought', 'success', 'money', L('item_' .. s.item) .. (count > 1 and ' ×' .. count or ''), price)
    Sea.log(Config.LogSales, 'purchase', src, 'Bought at the tackle shop', 'info', { { name = 'Item', value = ('%dx %s'):format(count, s.item) }, { name = 'Paid', value = '$' .. price } })
    return Sea.view(src)
end)

-- Takes the fish one stack at a time, as long as there is room under the daily limit. Only what really left is paid for.
local function unload(src, list)
    local p, sum, sold, more = people[src], 0, 0, false
    for _, c in ipairs(list) do
        if room(p) <= 0 then more = true break end
        local out = false
        if c.hold then
            for i, e in ipairs(c.hold.list) do
                if e == c.entry then
                    table.remove(c.hold.list, i)
                    c.hold.grams = math.max(0, c.hold.grams - e.grams)
                    out = true
                    break
                end
            end
        else
            out = inv:RemoveItem(src, c.name, c.count, nil, c.slot)
        end
        if out then
            sum, sold = sum + c.worth, sold + c.count
            p.sold = p.sold + math.ceil(c.worth)
        end
    end
    return sum, sold, more
end

local function sell(src, npc, protected, reason)
    local p = people[src]
    if room(p) <= 0 then return nil, 'err_limit' end
    local sum, sold, more = unload(src, catch(src, npc, protected))
    if sold == 0 then return nil, 'err_nothing' end
    local total = pay(sum)
    if not core:AddMoney(src, Config.PayTo, total, reason) then
        print(('^1[rsg-fishing] could not pay $%d to %s for %d fish^0'):format(total, p.cid, sold))
        return nil, 'err_generic'
    end
    p.earned = p.earned + total
    Sea.save(src)
    notify(src, 'sold', 'success', 'money', sold, total)
    if more then notify(src, 'limit_reached', 'warn') end
    Sea.log(Config.LogSales, 'sale', src, protected and 'Protected fish sold' or 'Catch sold', protected and 'warn' or 'success',
        { { name = 'Fish', value = tostring(sold) }, { name = 'Paid', value = '$' .. total } })
    return total
end

Sea.guarded('sell', function(src)
    local dock = Sea.dock(src)
    if not dock then return fail('err_far') end
    if not Sea.licensed(src) then return fail('err_licence') end
    local total, err = sell(src, Docks[dock].npc, false, 'job:fishing')
    return total and Sea.view(src) or fail(err)
end)

Sea.guarded('sellFence', function(src)
    if not Sea.atFence(src) then return fail('err_far') end
    local total, err = sell(src, Fence.npc, true, 'crime:fishing')
    if not total then return fail(err) end
    if math.random() < Config.Protected.alert then Sea.report(src, 'alert_sale', vector3(Fence.npc.x, Fence.npc.y, Fence.npc.z)) end
    return fenceView(src)
end)
