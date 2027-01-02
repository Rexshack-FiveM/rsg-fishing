# rsg-fishing documentation

> **For FiveM for GTA V Enhanced only.** Nothing here has been tested in game.

## Overview
The server decides what bites, when, how heavy it is and what it is worth. A player's game finds the water, plays the reeling game and says how it ended. The game's own scripts have no fishing game, so casting, bites and reeling are made for this resource; only the fishing pose and the animal models come from the game.

## Requirements
rsg-core, rsg-inventory, oxmysql. Optional: rsg-target (without it a prompt and the E key), rsg-economy, rsg-reputation, rsg-weather (time and weather; without it always noon and clear), rsg-fuel, rsg-hud (the anchor key), rsg-anticheat, rsg-police (the message goes to everybody working the job `police`).

## The fish
| Item | Fish | Where | Weight | $ per kg | Best bait | Best hours |
|---|---|---|---|---|---|---|
| `fish_bass` | Largemouth bass | fresh | 0.5 to 4.5 kg | 11 | `bait_shrimp` | 17 to 22 |
| `fish_carp` | Common carp | fresh | 1.5 to 11 kg | 4.5 | `bait_worm` | - |
| `fish_catfish` | Channel catfish | fresh | 1 to 13 kg | 5.5 | `bait_shrimp` | 20 to 5 |
| `fish_giantbass` | Giant sea bass (protected) | deep, sea | 10 to 28 kg | 6.5 | `bait_squid` | - |
| `fish_halibut` | California halibut | deep, sea | 2 to 14 kg | 5.5 | `bait_squid` | - |
| `fish_mackerel` | Pacific mackerel | deep, sea | 0.3 to 1.8 kg | 19 | `bait_shrimp` | - |
| `fish_mahi` | Mahi-mahi | deep | 4 to 16 kg | 4 | `bait_shrimp` | 6 to 18 |
| `fish_marlin` | Blue marlin | deep (boat only) | 40 to 220 kg | 1 | `bait_squid` | 6 to 18 |
| `fish_perch` | Surfperch | sea | 0.3 to 2 kg | 17 | `bait_worm` | 5 to 10 |
| `fish_seabass` | Kelp bass | deep, sea | 0.6 to 5 kg | 10 | `bait_squid` | 18 to 5 |
| `fish_stingray` | Stingray | sea | 3 to 14 kg | 4 | `bait_shrimp` | - |
| `fish_sturgeon` | White sturgeon (protected) | fresh | 9 to 28 kg | 6.5 | `bait_worm` | 20 to 5 |
| `fish_swordfish` | Swordfish | deep (boat only) | 25 to 120 kg | 1.3 | `bait_squid` | 20 to 5 |
| `fish_trout` | Rainbow trout | fresh | 0.4 to 3 kg | 14 | `bait_worm` | 5 to 10 |
| `fish_tuna` | Yellowfin tuna | deep (boat only) | 8 to 60 kg | 2 | `bait_squid` | - |
| `fish_yellowtail` | Yellowtail | deep | 4 to 18 kg | 3.8 | `bait_squid` | - |
| `shark_hammer` | Hammerhead shark (protected) | deep (boat only) | 50 to 220 kg | 1.3 | `bait_squid` | - |
| `shark_tiger` | Tiger shark (protected) | deep (boat only) | 60 to 260 kg | 1.1 | `bait_squid` | 20 to 5 |

- The chance of a fish is its weight in `where`, times 1.8 with its favourite bait (0.7 with another), times its best hours and rain. `skew` makes big ones rare.
- `sea` is the coast, `deep` the fishing grounds (from a boat only), `fresh` the lakes and rivers in `FreshWater`.
- Fish marked "boat only" are too big for pockets. They exist only in a hold and are not items.

## Bites
12 to 36 seconds, shorter in rain, thunder, fog and cloud and at 5 to 8 and 18 to 21 o'clock, 1.3 times longer on the deep-sea grounds. One bait is used for each bite. 6% is an old boot, sometimes with a piece of scrap.

Every square of 150 m has its own stock (`Config.Stock`), shared by everybody: each fish taken makes the next wait 6% longer and the fish 3% smaller. One fish comes back every 4 minutes.

## The reeling game (`shared/reel.lua`)
Holding the button brings the fish closer and tightens the line, much faster while the fish runs. 0.45 seconds at full tension breaks the line; 2.2 seconds with a loose line, or 45 m more line than at the start, and the fish is gone. The strength is the fish's `power` divided by the rod's `strength`, so a marlin on the normal rod is very hard. A fight takes about 10 to 30 seconds with the right rod.

The result comes from the player's game, so a cheater could win every fight. The server checks that the fight took at least as long as the line needs, that the player is still there, and limits what can be sold in a day. A fight that ends too fast is refused and reported to rsg-anticheat (`fishing`).

## Boats
- Rented boats are made by the server and belong to one character at a time. The renter is told 10 and 2 minutes before the end. After the end the boat goes as soon as nobody is within 60 m, and after 10 minutes in any case. A boat with nobody within 200 m for 20 minutes is taken back early.
- Fishing needs a boat that moves slower than 2 m/s, and the player on foot on deck. Any boat works, not only rented ones.
- The hold is kept in memory: it is empty after a restart of the resource, or when the boat is gone. Each fish belongs to whoever caught it. It can be sold when the boat is within 90 m of the buyer.
- The framework has no shop that sells boats yet, so players rent.

## Money
Estimated from the settings, not measured: about $800 to $1,000 an hour for a practised player, on the shore and at sea, after bait, rent and the way back. Keeping protected fish brings more.

| What | rsg-economy | Reason |
|---|---|---|
| Selling fish | `fare` | `job:fishing` |
| Selling protected fish | `fare` | `crime:fishing` |
| Tackle shop | `shop` and tax | `shop:fishing` |
| Licence | `service` and tax | `service:fishing_licence` |
| Boat rental | `service` and tax | `service:boat_rental` |

One character can sell $6000 of fish in a real day (UTC), both buyers together. The last fish sold may go a little over it.

## Protected fish and poaching
- Letting a protected fish go gives 1 Citizen point (with a licence). Keeping it costs 2 Citizen points and gives 1 Street point. If nobody chooses within 20 seconds it goes back.
- The buyer (`Fence` in `shared/places.lua`) stands on the pier at Catfish View. He is on the map for 30 minutes for whoever keeps a protected fish. A sale is reported to the police with a chance of 35%.
- Every fish kept without a licence is reported with a chance of 15%. The police get the place, not the name, at most every 2 minutes for one player.

## Records
The heaviest of each kind, for fish landed with a licence, protected ones that go back included. When a character is deleted, the record stays without a name.

## Items
Added to rsg-inventory when they are missing (`Config.Items`), or with `rsg-inventory/sql/add-fishing.sql`.
| Item | Weight |
|---|---|
| `fishing_rod`, `deepsea_rod` | 600, 1800 g |
| `bait_worm`, `bait_shrimp`, `bait_squid` | 5, 15, 40 g |
| fish | what the fish weighs, from its metadata (`weight`, `grams`) |

A rod loses 0.4% (0.3% for the deep-sea rod) with every cast and 2% (1.5%) when the line breaks. At 0 it is gone.

## Reputation
`Config.Reputation`: 1 Citizen point for every 4th fish with a licence and for every protected fish let go (`job_fishing`). Keeping a protected fish: `crime_poaching`.

## Exports
- Server: `HasLicence(src)`, `GetRecords()` (`{ [item] = { name, grams, at } }`).
- Client: `IsFishing()` is true while the rod is out.

## Database
- `rsg_fishing`: `citizenid`, `licence_until` (unix time), `caught`, `released`, `earned`, `sold_day`, `sold`. The row goes with a deleted character.
- `rsg_fishing_records`: `species`, `citizenid`, `name`, `grams`, `caught_at`.

## Commands
`/fishtest [fish] [kg]` (`rsg.admin`): your next bite is this fish, 3 seconds after the cast. `Config.TestCommand = false` removes it.

## Discord log
Channel `fishing`: `set rsg_webhook_fishing "<url>"`. Events: `licence`, `purchase`, `sale`, `rental`, `record`, `protected`, `report`. Switches: `Config.LogLicence`, `Config.LogSales`, `Config.LogRent`, `Config.LogRecords`, `Config.LogPoaching`.

## To check in game
The people at the three docks and at Catfish View, where rented boats appear, how the rod sits in the hand and where the line starts, whether casts reach the water from piers and boat decks, whether rivers count as water, and whether you can stand on each boat while it is anchored.

## 1.0.1: fixes
A player who is cuffed or in jail (rsg-police) can no longer fish, buy, sell or rent a boat.

## 1.0.2: clean-up
Unused code is gone. Nothing works differently.

## 1.0.3: fix
The fishing panel no longer shows the word "null" where it has no place, warning or boat hold to show.

## 1.1.0: several packs at once
Bait has a − and + in the tackle shop, so several packs can be bought in one go. The line shows the number of pieces and the total price. `Config.MaxPacks` (20) is the most packs in one purchase. Rods are still bought one at a time.

## 1.1.1: fixes
- The price of a boat is paid back to the right character when the boat could not be made and the player left meanwhile. Needs rsg-core 2.24.0.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
