# rsg-fishing

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Fishing for everybody: from the shore, at the lakes and rivers, or from a boat on the deep sea. No job is needed. 18 kinds of fish, a reeling game, a hold for boats, server records, and protected fish that you have to let go, or sell to the wrong man.

## How to fish
1. Go to a **tackle shop** (boat on the map: the marina in Vespucci, Paleto Bay and the Alamo Sea). Buy a licence ($300 for 7 days), a fishing rod ($120) and bait.
2. Use the rod from your inventory at any beach, pier, lake or river. **Hold and release the left mouse button** to cast; the longer you hold, the further it goes. Q changes the bait, X puts the rod away.
3. When the float goes under, **click** within about 2 seconds.
4. **Hold the button to reel in.** The line gets tight. When the fish runs, let go. Too tight and the line breaks, too loose and the fish gets away.
5. Sell the catch at a tackle shop. It pays by weight.

## Boat fishing
- Rent a dinghy ($150), Suntrap ($200) or Tropic ($275) for 90 minutes, or use any other boat.
- The blue circles on the map are the **deep-sea grounds** with tuna, swordfish, marlin and sharks. Take the deep-sea rod ($450): the normal rod breaks its line on big fish more easily.
- Stop, drop the anchor (J with rsg-hud), get up from the wheel and stand on deck. Friends can fish from the same boat.
- Fish caught on a boat goes into its **hold** (500 kg). Bring the boat to a tackle shop, and everybody sells their own fish. The fish is lost when the boat is.

## What bites
Place, bait, time of day and weather decide. Dawn, dusk and rain bring more bites. The Records tab at a tackle shop shows every fish, its favourite bait and who holds the record. A place that is fished a lot gets empty for a while, so move around.

## The law
- **Protected fish** (white sturgeon, giant sea bass, tiger and hammerhead sharks) should go back; you have 20 seconds to choose. Whoever keeps one gets a tip about a buyer. He asks nothing, but the police may hear of it.
- **Without a licence** the tackle shop does not buy your fish, and people may call the police.

## Limits
A character can sell $6000 of fish in a real day (`Config.DailyLimit`).

## Install
1. Requires rsg-core (2.19.4 for the Discord channel), rsg-inventory and oxmysql. Add `ensure rsg-fishing` to server.cfg after them.
2. The tables and the items are made by themselves. For the pictures in the inventory use rsg-inventory 2.16.0.

To try it as staff: `/fishtest tuna 40` decides your next bite. Fish names are those in `shared/fish.lua`, with or without `fish_`.

Settings: `shared/config.lua`, `shared/fish.lua` (the fish and their prices), `shared/places.lua` (docks, lakes, fishing grounds). Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `fishing`. Set `set rsg_webhook_fishing "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: licences (`Config.LogLicence`), purchases and sales (`Config.LogSales`), boat rentals (`Config.LogRent`), records (`Config.LogRecords`), and protected fish and police reports (`Config.LogPoaching`).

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

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
