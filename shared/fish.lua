-- The fish. where: weight of the chance in 'fresh' (lakes and rivers), 'sea' (the coast) and 'deep' (the fishing grounds, from a boat).
-- kg: smallest and biggest. skew: the higher, the rarer a big one. price: dollars per kilogram. power: how hard it fights at full size.
-- bait: what it likes. hours: { from, to, factor } on the game clock. rain: factor in rain and thunder.
-- protected: must go back. model: what is seen on the line. boat = true: too big for your pockets, only from a boat.
Fish = {
    -- lakes and rivers
    fish_trout    = { label = 'Rainbow trout',    where = { fresh = 30 }, kg = { 0.4, 3.0 },  skew = 1.8, price = 14.0, power = 0.50, bait = 'bait_worm', hours = { 5, 10, 1.6 } },
    fish_bass     = { label = 'Largemouth bass',  where = { fresh = 30 }, kg = { 0.5, 4.5 },  skew = 1.8, price = 11.0, power = 0.55, bait = 'bait_shrimp', hours = { 17, 22, 1.5 } },
    fish_carp     = { label = 'Common carp',      where = { fresh = 22 }, kg = { 1.5, 11.0 }, skew = 2.2, price = 4.5,  power = 0.70, bait = 'bait_worm' },
    fish_catfish  = { label = 'Channel catfish',  where = { fresh = 18 }, kg = { 1.0, 13.0 }, skew = 2.2, price = 5.5,  power = 0.75, bait = 'bait_shrimp', hours = { 20, 5, 2.0 }, rain = 1.5 },
    fish_sturgeon = { label = 'White sturgeon',   where = { fresh = 3 },  kg = { 9.0, 28.0 }, skew = 2.0, price = 6.5, power = 1.05, bait = 'bait_worm', hours = { 20, 5, 1.5 }, protected = true },
    -- the coast
    fish_mackerel = { label = 'Pacific mackerel', where = { sea = 30, deep = 8 }, kg = { 0.3, 1.8 }, skew = 1.6, price = 19.0, power = 0.40, bait = 'bait_shrimp' },
    fish_perch    = { label = 'Surfperch',        where = { sea = 26 }, kg = { 0.3, 2.0 },  skew = 1.6, price = 17.0, power = 0.40, bait = 'bait_worm', hours = { 5, 10, 1.5 } },
    fish_seabass  = { label = 'Kelp bass',        where = { sea = 24, deep = 5 }, kg = { 0.6, 5.0 }, skew = 1.9, price = 10.0, power = 0.55, bait = 'bait_squid', hours = { 18, 5, 1.5 } },
    fish_halibut  = { label = 'California halibut', where = { sea = 12, deep = 8 }, kg = { 2.0, 14.0 }, skew = 2.3, price = 5.5, power = 0.75, bait = 'bait_squid' },
    fish_stingray = { label = 'Stingray',         where = { sea = 7 },  kg = { 3.0, 14.0 }, skew = 2.0, price = 4.0,  power = 0.80, bait = 'bait_shrimp', model = 'a_c_stingray' },
    fish_giantbass = { label = 'Giant sea bass',  where = { sea = 2.5, deep = 4 }, kg = { 10.0, 28.0 }, skew = 2.0, price = 6.5, power = 1.10, bait = 'bait_squid', protected = true },
    -- the fishing grounds
    fish_yellowtail = { label = 'Yellowtail',     where = { deep = 26 }, kg = { 4.0, 18.0 }, skew = 2.0, price = 3.8, power = 1.20, bait = 'bait_squid' },
    fish_mahi     = { label = 'Mahi-mahi',        where = { deep = 22 }, kg = { 4.0, 16.0 }, skew = 2.0, price = 4.0, power = 1.25, bait = 'bait_shrimp', hours = { 6, 18, 1.4 } },
    fish_tuna     = { label = 'Yellowfin tuna',   where = { deep = 18 }, kg = { 8.0, 60.0 }, skew = 2.4, price = 2.0, power = 1.70, bait = 'bait_squid', boat = true },
    fish_swordfish = { label = 'Swordfish',       where = { deep = 8 },  kg = { 25.0, 120.0 }, skew = 2.4, price = 1.3, power = 2.00, bait = 'bait_squid', hours = { 20, 5, 2.0 }, boat = true },
    fish_marlin   = { label = 'Blue marlin',      where = { deep = 5 },  kg = { 40.0, 220.0 }, skew = 2.4, price = 1.0, power = 2.25, bait = 'bait_squid', hours = { 6, 18, 1.4 }, boat = true },
    shark_tiger   = { label = 'Tiger shark',      where = { deep = 3.5 }, kg = { 60.0, 260.0 }, skew = 2.2, price = 1.1, power = 2.30, bait = 'bait_squid', hours = { 20, 5, 1.8 }, protected = true, boat = true, model = 'a_c_sharktiger' },
    shark_hammer  = { label = 'Hammerhead shark', where = { deep = 3.5 }, kg = { 50.0, 220.0 }, skew = 2.2, price = 1.3, power = 2.20, bait = 'bait_squid', protected = true, boat = true, model = 'a_c_sharkhammer' },
}

FishNames = {}
for name, f in pairs(Fish) do
    FishNames[#FishNames + 1] = name
    -- Every fish that fits in your pockets is an item.
    if not f.boat then Config.Items[name] = { label = f.label, weight = math.floor(f.kg[1] * 1000), stack = 10 } end
end
table.sort(FishNames)
