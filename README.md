<p align="center"><img src="https://raw.githubusercontent.com/severd8/gatherpathforever/main/art/logo.png" width="160" alt="GatherPath Forever logo"></p>

# GatherPath Forever

**Gathering routes for World of Warcraft: Forever.**

GatherPath Forever takes the herb and ore nodes GatherMate2 has recorded, works out the shortest loop through them, and draws it on your world map and minimap. Pick Peacebloom and Silverleaf in Elwynn Forest, or every vein in a zone, and follow the line.

Needs **GatherMate2** (on CurseForge), which records where you find nodes. **TomTom** is optional: install it to have its arrow lead you from stop to stop.

Recommended: **[GatherMate2 Data (Wowhead Classic)](https://www.curseforge.com/wow/addons/gathermate2-data-wowhead-classic)**. It lets you import Wowhead's herb and ore nodes into GatherMate2, so you can make a full route through a zone before you've gathered it yourself. After installing it, open GatherMate2's options, go to **Import Data** and import the nodes you want.

---

## Features

- **Routes from your GatherMate2 nodes.** Pick a zone and the kinds of node you gather (herbs, ore, fishing pools, treasure), and GatherPath finds the shortest loop through all of them.
- **On the world map**, on the zone's map and thinner on the continent's, and **on the minimap**, round you, turning with it if your minimap turns.
- **As many routes as you like**, several per zone, each with its own color. Show or hide each one, rename it, edit it, or delete it.
- **Timed runs**: short on time? Pick a **Lap time** (5 to 60 minutes) on New route, and the route goes round the busiest part of the zone with as many of your nodes as fit in that time at your mount's speed, instead of a loop through the whole zone.
- **Skip list** for nodes you never want, like Poor Copper Ore or Wilted Peacebloom: right-click one on the New route tab and no route uses it, in any zone.
- **Taboo areas**: draw an area on the world map, like the mountains in Eastern Plaguelands, and your routes stay out of it. Nodes inside it are left out, and the line goes round it instead of over it.
- **Routes go round the land**: GatherPath comes with maps of the land of Eastern Kingdoms, Kalimdor and Zephras Isle, made from the game's own terrain, so a route goes round mountains, cliffs and lakes instead of straight over them. Switch it off on the Trails tab, or with `/gpf terrain off`.
- **Recorded trails**: where a route still goes a way you wouldn't, walk or ride the way you'd really go once while recording, and your routes in that zone follow your trails, only stepping off them for nodes close by.
- **Routes that grow.** When GatherMate2 records a node you just found, it joins the routes in that zone that have its kind, where it adds the least walking. **Rebuild** reads every node again and finds the loop again.
- **Route passes within** a distance of each node instead of right up to it (185 yards to start, up to 200): with Find Herbs or Find Minerals on you see nodes on the minimap from there, so the route cuts corners and is shorter, and nodes close together become one stop.
- **Direction arrows** along the lines on both maps show which way round to ride each loop. Reverse them or turn them off on the Following tab.
- **Line to the route** on the minimap: when you are off your route, a dashed line points from you to its nearest point, so you know where to join it.
- **TomTom waypoint** (optional, needs **TomTom**): TomTom's arrow points to the nearest stop of your route, and when you get close (20 yards to start; set **Next stop at** from 15 to 150 yards) it moves on to the next stop round the loop, so you can follow the arrow instead of the line. Switch it on with **TomTom waypoint** on the Following tab, or `/gpf tomtom`.
- **Skip picked stops**: when every node at the next stop was just picked, by you or your party or guild, the waypoint passes over it to the stop after.
- **Lap times**: each time you ride round a route, chat says how long the lap took and your best, and the Routes tab keeps your best lap.
- **Bags nearly full**: while you're on a route, a warning in chat and on the HUD when your bags are down to 2 free slots (you pick how many), and again when they're full. Turn on **With a sound** to hear it too.
- **Share routes**: **Share** on a route copies it as one line of text, or sends it straight to your party or a player who has GatherPath (they're asked first). **Import** adds one. It's all on the **Sharing** tab too. You're only ever asked about routes from your party, guild and friends. It comes exactly as it was made, in the same order.
- **Skill colours**: on New route, herbs and ore are coloured by your Herbalism or Mining skill, like the game does (red: can't gather yet, orange, yellow, green, grey). **Only what I can gather** hides the rest.
- **Find Herbs / Find Minerals switch**: middle-click the minimap button, set a key for it in Key Bindings (AddOns), or type `/gpf track`.
- **HUD in the middle of the screen** (off to start): a see-through round map round your character with your route, its arrows and your herb and ore nodes as dots. It turns with you, so the line ahead of you is the way to go, and you can keep your eyes on the game instead of the minimap. Set its size, zoom, opacity and height on the HUD tab, type `/gpf hud` (or `/gpf hud on` / `/gpf hud off` in a macro), or set a key for it in Key Bindings (AddOns). Nodes you or your party and guild have just picked show as empty rings until they could have grown back, and with Spot nodes near me, a node the game's soft targeting spots in front of you (up to 30 yards) gets a white ring: it's up right now. It stays up in combat (or switch off Show in combat) and hides on flights. With no route showing in your zone, it shows every herb and ore node GatherMate2 knows there (switch off **Without a route** to hide it instead), and with **Only my professions** just the kind you can gather: ore for a miner, herbs for a herbalist, both if you have both.
- **Time for a lap**: each route shows about how long one lap takes at your mount's speed (remembered from the last time you rode).
- **Run stats**: every node you gather on a route counts. Each route shows this session's nodes and nodes an hour, and keeps your **best run** (most nodes an hour over 5 minutes or more). `/gpf stats` lists them.
- **Gold an hour**: with a price addon (auxForever, Auctionator or TradeSkillMaster), run stats also show what your herbs, ore and gems are worth an hour. Without one, the stats just leave gold out.
- **Only your professions' routes**: each character only sees the routes it can gather, herb routes with Herbalism and ore routes with Mining, without touching each route's own Show switch. A character with neither sees them all. Switch it off at the top of the **Routes** tab.
- **Favourite route per zone**: mark one route as a zone's **Favourite**, and coming into that zone shows it and hides the zone's other routes. Leave them all off and nothing changes on its own.
- **Reverse** a route to ride its loop the other way round; the arrows and the TomTom waypoint follow, and Rebuild keeps it.
- **Smart start**: when you come near a route, it starts at the stop you'll reach first and goes the way you're facing. `/gpf start` does it again from where you are.
- **Range circle** on the minimap (off to start): a ring round you, 100 yards to start, as far as Find Herbs and Find Minerals show nodes. Pick its color, opacity and size.
- **Your look**: line width (in half steps), opacity, color and style (solid, dashed or dotted), set apart for the world map and the minimap. Lines use each route's own color, or one color you pick for every route.
- **Best here**: with two or more routes in a zone, the one with your best run is marked on the Routes tab.
- The same look as TauntMaster Forever, ToppedOff Forever, BattleText Forever, AuctionHouse Forever, Outfitter Forever and ARS Forever.

## Installation

1. Download the latest release.
2. Unzip it into your WoW: Forever `Interface\AddOns` folder so you end up with an `AddOns\GatherPathForever\` folder.
3. Install **GatherMate2** too.
4. Restart the game, or type `/reload` if it's already running.

## Using it

1. **Open GatherPath**: type `/gpf`, or left-click the minimap button.
2. **New route**: click **New route** on the **Routes** tab to start in the zone you're in, or pick the zone (or click **My zone**). Switch on the nodes you want, or click **Select all** beside a kind (herbs, ore, treasure). The number beside each is how many GatherMate2 knows there.
3. The name starts with the zone ("The Barrens - "). Type the rest, or leave it to have it made from what you picked. Click **Make route**.
4. The route shows on the **Routes** tab and on your maps. Follow the line.

- **Edit** a route to change its zone, nodes, name or pass distance; it finds the loop again when you save.
- **Skip a node everywhere**: right-click it on the **New route** tab (Poor Copper Ore, Wilted Peacebloom...). It stays off, **Select all** leaves it out, new ones don't join your routes, and routes that had it drop it when you **Rebuild** them. Right-click it again (or click it) to stop skipping it. `/gpf skipped` lists them.
- **Keep routes out of an area**: on the **Taboo areas** tab, pick the zone and click **Draw a taboo area**. The world map opens on that zone: left-click for each corner, right-click to take the last one back (scroll to zoom, drag to move the map), then click **Finish** at the top of the map. The routes in that zone are worked out again to go round it. Delete an area from the same tab.
- **Make routes follow the roads**: on the **Trails** tab click **Record a trail** (or type `/gpf trail`, or set a key for it in Key Bindings, AddOns), then walk or ride the way you want your routes to go: roads, paths, the way round the hills. Click **Stop recording** (or `/gpf trail` again) when you're done. The routes in that zone are worked out again to follow it. Record as many trails as you like; where they cross they join up. A portal, a flight or another zone starts a new trail. Delete one from the same tab.
- **A shorter run**: set **Lap time** on the **New route** tab (or Edit a route) to how long you want one lap to take, like 10 minutes. The route goes round the busiest part of the zone and takes in as many nodes as fit. **Whole zone** (all the way left) uses every node. Lap times are riding time at your mount's speed, not counting stops to gather.
- **Rebuild** a route after gathering more of a zone, so it takes in every node GatherMate2 knows now.
- **Same route every time you come to a zone**: switch on **Favourite** on that route on the **Routes** tab. **Reverse** turns its loop round.
- **See how a run went**: the third line of each route on the **Routes** tab shows this session's nodes, laps, nodes an hour, your best run and best lap. `/gpf stats` puts them in chat.
- **Share a route**: click **Share** on it on the **Routes** tab. Press Ctrl+C to copy its text and paste it to a friend, or click **Send to party** (or type a name and click **Send to player**). To add one, click **Import** on the **Routes** tab and paste the text. The **Sharing** tab does the same in one place. To get no offers at all, turn off **Ask me about them** there.
- **Follow a route without watching the minimap**: switch on **Show the HUD** on the **HUD** tab (or type `/gpf hud`). Up on it is the way you face.
- **Hide every line for a while**: right-click the minimap button, or type `/gpf hide` (and `/gpf show`).

### Window

| Tab | What's there |
|---|---|
| **Routes** | Every route, sorted by name: color, name (click to rename), Edit, Rebuild, Reverse, Share, Delete, zone, nodes, length in yards, time for a lap, run stats, best here, show, favourite; Only my professions, Import and New route at the top |
| **New route** | Zone, Only what I can gather, the nodes GatherMate2 knows there coloured by your skill (with Select all for each kind; right-click one to skip it), name, route passes within, lap time, Make route. Starts blank each time; Edit fills it in from a route |
| **Taboo areas** | Zone, Draw a taboo area, show them on the world map (red, hatched), and each area in the zone with its size, Show and Delete |
| **Trails** | Zone, Record a trail / Stop recording, show them on the world map (orange), Go round mountains, cliffs and lakes, and each trail in the zone with its length, Show and Delete |
| **Display** | Lines on the world map and the minimap: width, opacity, each route's own color or one you pick, and style, for each map; the range circle (on or off, color, radius, opacity); add new nodes to routes, minimap button; Restore defaults puts this tab, Following and HUD back; Combine duplicate nodes (GatherMate2 nodes saved twice in one place) |
| **Following** | Direction arrows (on or off, reversed), line to the route, TomTom waypoint, smart start, skip picked stops, next stop at; lap times in chat; bags nearly full (sound, how many free slots) |
| **Sharing** | Pick a route to copy or send to your party or a player; paste one to add it; whether you're asked about routes others send you |
| **HUD** | The HUD in the middle of the screen: on or off, turn with you or north up, show nodes, show in combat, size, zoom, opacity, height, picked nodes, share picks, spot nodes near me, without a route, only my professions |

### Commands

| Command | Does |
|---|---|
| `/gpf` | Open or close the window |
| `/gpf new` | Open the New route tab |
| `/gpf hide`, `/gpf show` | Hide or show every line |
| `/gpf skipped` | List the nodes on your skip list |
| `/gpf tomtom` | Turn the TomTom waypoint on or off |
| `/gpf trail` | Start or stop recording a trail for your routes to follow (`/gpf trail start` and `/gpf trail stop` also work) |
| `/gpf terrain` | Says whether your zone has a map of the land and whether you can walk where you stand (`/gpf terrain on` and `/gpf terrain off` switch going round mountains) |
| `/gpf hud` | Turn the HUD in the middle of the screen on or off (`/gpf hud on` and `/gpf hud off` set it; all work in a macro) |
| `/gpf start` | Start the route you're on from the stop ahead of you, the way you're facing |
| `/gpf stats` | Nodes (and gold, with a price addon) gathered on the routes in your zone: this session and your best run |
| `/gpf track` | Switch between Find Herbs and Find Minerals |
| `/gpf whatsnew` | Show what's new in this version again |
| `/gpf combine` | Combine GatherMate2 nodes saved more than once in the same place |
| `/gpf scantest` | Test whether GatherPath can read the herb and ore dots on your minimap |

## Good to know

- A route goes where your nodes are. The more of a zone you've gathered (or imported into GatherMate2), the better the route.
- The loop is as short as GatherPath can find quickly. A big route (hundreds of nodes) takes a few seconds to work out; the game keeps running meanwhile.
- Lengths are in yards, round the whole loop.

## All addons by me

- **TauntMaster Forever**: one-click taunts off your healers and DPS, for tanks.
- **ToppedOff Forever**: reminds you when buffs, food, reagents, ammo or gear need topping off.
- **Outfitter Forever**: save your gear as outfits and switch between them with one click, or let them change by themselves.
- **BattleText Forever**: scrolling combat text for your hits, heals and the damage you take.
- **AuctionHouse Forever**: a bigger Auction House window, so long item names stop getting cut off.
- **GatherPath Forever**: the shortest gathering route through your GatherMate2 herb and ore nodes, on the world map and minimap.
- **ARS Forever** (Azeroth Revenue Service): see how much gold a player has made and the most they've ever held, for you and anyone you inspect.

## Feedback

Found a bug or have an idea? [Open an issue](https://github.com/severd8/gatherpathforever/issues/new/choose).

## Support

GatherPath Forever is free and always will be. If it saves you time, you can leave a tip on [Ko-fi](https://ko-fi.com/severd8).

## License

MIT. See [LICENSE](LICENSE).
