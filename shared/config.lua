Config = {}

Config.AutoDatabase = true   -- create the tables on start (sql/rsg-fishing.sql stays available for a manual import)
Config.UseTarget = true      -- rsg-target for the people at the docks; without it the E key is used
Config.Distance = 3.0        -- metres from somebody at a dock
Config.Npc = { Fallback = 'a_m_m_hillbilly_01', Range = 60.0 }
Config.Blip = { sprite = 410, colour = 3, scale = 0.8 }      -- the tackle shops (false for none)
Config.GroundBlip = { colour = 3, alpha = 70 }               -- the deep-sea fishing grounds, drawn in a boat or with a rod out while carrying a rod (false for none)

-- The licence. Days are real days. Renewing early adds to what is left.
Config.Licence = { price = 300, days = 7, maxDays = 28 }

-- The tackle shop. The licence is not needed to buy.
Config.MaxPacks = 20 -- things sold in packs (count above 1): how many packs a player can buy at once
Config.Shop = {
    { item = 'fishing_rod', price = 120 },
    { item = 'deepsea_rod', price = 450 },
    { item = 'bait_worm', price = 15, count = 10 },
    { item = 'bait_shrimp', price = 25, count = 10 },
    { item = 'bait_squid', price = 40, count = 10 },
}

-- strength: how well the rod holds a strong fish. wear: percent of the rod for each cast, snap: for a broken line. At 0 the rod breaks.
Config.Rods = {
    fishing_rod = { strength = 1.0, wear = 0.4, snap = 2.0 },
    deepsea_rod = { strength = 1.8, wear = 0.3, snap = 1.5 },
}
Config.Baits = { 'bait_worm', 'bait_shrimp', 'bait_squid' } -- one is used for every bite

-- Boats for rent. price is for Config.Rent.minutes. Any other boat works for fishing too.
Config.Boats = {
    { model = 'dinghy', price = 150 },
    { model = 'suntrap', price = 200 },
    { model = 'tropic', price = 275 },
}
Config.Rent = {
    minutes = 90,
    warn = { 10, 2 },        -- minutes before the end the renter is told
    grace = 10,              -- minutes after the end until the boat goes even with people close to it
    abandoned = 20,          -- minutes with nobody within 200 m: the boat is taken back early
    plate = 'FISH',          -- up to 4 letters, a number is added
}
Config.Hold = 500000         -- grams of fish that fit in the hold of a boat. Fish caught on a boat go there, not in your pockets
Config.BoatReach = 18.0      -- metres from the middle of the boat that still count as on board
Config.BoatSpeed = 2.0       -- metres per second: faster than this and nobody can fish from it. Drop the anchor
Config.SellRange = 90.0      -- a boat this close to the buyer can be unloaded

-- Casting and bites. Seconds.
Config.Cast = { min = 7.0, max = 32.0, charge = 1.4 }         -- metres; seconds of holding the button for the longest cast
Config.Bite = {
    wait = { 12, 36 },
    window = 2.2,            -- to strike when the float goes under
    weather = { RAIN = 0.75, THUNDER = 0.7, CLEARING = 0.85, OVERCAST = 0.85, FOGGY = 0.85, EXTRASUNNY = 1.15 }, -- times the wait
    dawn = 0.8,              -- times the wait from 5 to 8 and from 18 to 21 o'clock
    deep = 1.3,              -- times the wait on the deep-sea grounds
    junk = 0.06,             -- chance of an old boot instead of a fish
}
Config.JunkItem = { name = 'scrap', chance = 0.3 }            -- sometimes there is something in it (false for never)

-- A place that is fished a lot gets empty: longer waits and smaller fish. It fills up again by itself. Everybody shares it.
Config.Stock = { cell = 150.0, wait = 0.06, size = 0.03, minutes = 4, max = 30 } -- metres; per fish taken; minutes for one fish to come back

-- Selling. The price of a fish is its weight times the price per kilogram in shared/fish.lua. rsg-economy's fare multiplier is applied on top.
Config.PayTo = 'cash'        -- 'cash' or 'bank'
Config.DailyLimit = 6000     -- dollars of fish one character can sell in a real day, both buyers together (0: no limit)

-- Protected fish. They have to go back, or can be sold to somebody who does not ask.
Config.Protected = { decide = 20, alert = 0.35 }              -- seconds to choose (then it goes back); chance the police hear of a sale
-- Fishing without a licence: the buyer at the dock does not deal with you, and people report it.
Config.Poaching = { chance = 0.15 }                           -- for each fish kept
Config.Police = { job = 'police', cooldown = 120, blipSeconds = 120 } -- seconds between two reports about the same player. false: nobody is told

-- Reputation (needs rsg-reputation; its daily limits apply). false for none.
Config.Reputation = { every = 4, catch = 1, release = 1, poachCitizen = -2, poachStreet = 1 } -- catch: points for every 4th fish with a licence

Config.Panel = 'right'       -- 'right' or 'left'
Config.ShowFish = true       -- the fish on the line can be seen in the water

Config.TestCommand = 'fishtest' -- staff (rsg.admin): /fishtest [species] [kg] decides your next bite, which comes after 3 seconds (false for none)

-- Discord log (rsg-core webhook channel "fishing").
Config.LogLicence = true
Config.LogSales = true
Config.LogRent = true
Config.LogRecords = true
Config.LogPoaching = true

-- Item definitions, added to rsg-inventory when they are missing. Weights in grams. A fish weighs what it weighs: the weight here is
-- only used for one made by staff.
Config.Items = {
    fishing_rod = { label = 'Fishing rod', weight = 600, stack = 1, description = 'For the shore, lakes and smaller fish. Use it to start fishing.', close = true },
    deepsea_rod = { label = 'Deep-sea rod', weight = 1800, stack = 1, description = 'Strong enough for tuna and marlin. Use it to start fishing.', close = true },
    bait_worm = { label = 'Worm', weight = 5, stack = 100, description = 'Bait. Loved by freshwater fish.' },
    bait_shrimp = { label = 'Bait shrimp', weight = 15, stack = 100, description = 'Bait. Good along the coast.' },
    bait_squid = { label = 'Bait squid', weight = 40, stack = 100, description = 'Bait for big fish in deep water.' },
}
