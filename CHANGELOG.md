# Changelog

## 1.25.0

- **Only my professions for routes.** Routes are shared by all your characters, so a herb route used to show on your miner too, and you had to switch routes on and off every time you swapped character. Now each character only sees the routes it can gather: herb routes hide on a character without Herbalism, ore routes on one without Mining, on the world map, the minimap, the HUD and for guidance. A route with both herbs and ore shows if you know either, and a character with neither profession still sees every route. Your own **Show** switches stay just as you set them, so the herb route is back the moment you log in on your herbalist. A hidden route says so on the **Routes** tab. It's on to start: switch it off with **Only my professions** at the top of the Routes tab. Thanks to godofjesters for the idea.
- A zone's **Favourite** route only switches the routes this character can see, and another profession's favourite leaves your routes alone.

## 1.24.0

A batch of ideas from dpyron325. Thanks!

- **Share routes.** Each route on the **Routes** tab has a **Share** button. It shows the route as one line of text to copy (Ctrl+C) and paste to a friend, and can **Send to party** or **Send to player** straight away to anyone with GatherPath, who's asked whether to add it. **Import** at the top of the Routes tab adds a route from its text. The new **Sharing** tab does it all in one place. A shared route comes exactly as it was, in the same order, so their smart start, Reverse and bends round hills come too. **Rebuild** it to fit your own GatherMate2 nodes. You're only asked about routes from your party, guild and friends: anyone else's are turned down quietly. Turn off **Ask me about them** (Sharing tab) to turn them all down.
- **Skill colours on New route**: herbs and ore are coloured by your Herbalism or Mining skill, as the game colours them: red you can't gather yet, orange always a skill-up, yellow usually, green rarely, grey never. Each kind's heading shows your skill. **Only what I can gather** (beside My zone) hides the ones you can't gather, including the other profession's.
- **Lap times**: each time you ride round a route, from its first stop back to it, chat says how long the lap took and whether it beat your best. The Routes tab shows your laps this session and your best lap. A lap only counts if you follow the stops: going off somewhere else on the route starts it again.
- **Next stop at**: how close you get to a stop before the TomTom waypoint moves on, from 15 to 150 yards (20 as before to start). Bigger suits routes that pass within a long way of their nodes.
- **Skip picked stops**: when every node at the next stop was just picked, by you or your party or guild, the waypoint passes over it to the stop after. Bends round hills never get skipped.
- **Bags nearly full**: while you're on a route, chat warns you when you're down to 2 free bag slots, and again when your bags are full. The HUD shows the free slots in red until you make room. Pick how many slots, turn on a sound, or turn the warning off (Following tab).
- **Dashed and dotted lines**: pick **Solid**, **Dashed** or **Dotted** for the world map and the minimap (the HUD follows the minimap). Line widths now go in half steps, from 0.5.
- **Best here**: in a zone with two or more routes, the one with your best run says **Best here** on the Routes tab.
- **Find Herbs / Find Minerals switch**: middle-click the minimap button, set a key for it in Key Bindings, AddOns, GatherPath Forever, or type **/gpf track**.
- **What's new** window once after an update like this one. Tick **Don't show these again** in it to stop them for good. **/gpf whatsnew** shows it again.
- New **Following** tab: the direction arrows, line to the route, TomTom waypoint and smart start moved there from the Display tab, with the new guidance, lap and bag settings. The Display tab keeps the look of the lines (now with their style), the range circle and the rest.

## 1.23.2

- **No more "blocked from an action only available to the Blizzard UI" with a controller.** With the game's controller (gamepad) interface on, opening a dropdown in the GatherPath window, like the zone on New route, made the game block its own controller code until you typed /reload. With the controller interface on, dropdowns now open GatherPath's own list instead of the game's menu: pick with a click, scroll with the bar or the wheel, and click anywhere else (or press Escape) to close it. With mouse and keyboard nothing changes. Thanks to the player who reported it.

## 1.23.1

- **Route lines show up again after making a route.** Since 1.23.0, working out a route round the land could take minutes in a busy zone like Tanaris, and the lines stayed hidden until it was done, so it looked like they had vanished. Routes now work out several times faster (a few seconds for most zones) and come out the same length or shorter. Thanks to Shadowz325 for the report.

## 1.23.0

- **Routes go round mountains, cliffs and lakes.** GatherPath now comes with maps of the land of **Eastern Kingdoms**, **Kalimdor** and **Zephras Isle**, made from the game's own terrain. A route between two nodes follows the ground you can really walk or ride, round a mountain, along the foot of a cliff, or round a lake instead of swimming across it, and the line on the map bends to match. The route order counts the real distance too, so nodes on the far side of a ridge no longer look closer than they are. Every route is worked out again the first time you rebuild it.
- It's on to start. Switch it off with **Go round mountains, cliffs and lakes** on the **Trails** tab, or type **/gpf terrain off**, to get straight lines again. **/gpf terrain** tells you whether your zone has a map of the land and whether it thinks you can walk where you stand.
- Recorded trails and taboo areas still work on top of it, for anywhere the map of the land gets wrong.
- Routes take a little longer to work out, and have more bends on the map. Thanks to Enel300 for the idea.

## 1.22.0

- **Recorded trails**: routes can now follow the way you really walk instead of a straight line over hills, through trees or up a cliff. The game doesn't tell addons where the ground is passable, so you show it once: open the new **Trails** tab and click **Record a trail** (or type **/gpf trail**, or set a key for it in Key Bindings, AddOns), then walk or ride your loop along the roads and paths. Click **Stop recording** when you're done. Every route in that zone is worked out again to follow your trails, and only steps off them for nodes close by. Record as many as you like; where trails cross or come close they join up. Your trails show in orange on the world map, and the one you're recording draws as you go. A portal, a flight or another zone starts a new trail, and logging out while recording keeps what you walked. Thanks to Enel300 for the report.
- With a trail, a route takes a little longer to work out, and has more bends on the map (one where the trail turns).

## 1.21.1

- **Only my professions** is surer to find your gathering profession when you log in. If the game hadn't loaded your professions yet, the HUD could keep showing both herbs and ore; now it looks again a few seconds later.

## 1.21.0

- **Only my professions** on the HUD: with no route showing, the HUD now shows only the nodes your character can gather. A miner sees ore, a herbalist sees herbs, and someone with both (or neither) still sees both. It notices straight away when you learn or drop Herbalism or Mining. It's on to start; switch it off with **Only my professions** on the **HUD** tab to see every herb and ore node again. Routes you made still show their own nodes. Thanks to riklaunim78 for the idea.

## 1.20.0

- **Smart start**: when you come near a route, it now starts at the stop you'll reach first and goes round the way you're already facing, so you never have to turn round to follow it. If you're facing across the route, it heads for the closer stop. The arrows and the TomTom waypoint follow. It happens once each time you come into the zone, show the route, or make or rebuild it. Type **/gpf start** to do it again from where you are. Switch it off with **Smart start** in the **More** card on the **Display** tab.
- **Gold an hour** in run stats: if you use a price addon (**auxForever**, **Auctionator** or **TradeSkillMaster**), the herbs, ore and gems you loot from nodes on a route are priced with it. Each route's stats line then shows this session's gold and how much an hour you're making, and your best run keeps its gold an hour too. **/gpf stats** says which price addon it used. No price addon: nothing changes, gold just isn't shown.
- The **Display** tab's note about hiding lines from the minimap button made room for the new switch; right-click the minimap button still hides every line.

## 1.19.0

- The **Routes** tab no longer has a Zone dropdown. It lists **every route** in one list, **sorted by name**, and each route's info line now starts with its zone. **New route** there starts in the zone you're in.
- **HUD in a macro**: **/gpf hud on** and **/gpf hud off** turn the HUD on or off, and **/gpf hud** still switches it. Put any of them in a macro. Each prints one short line in chat.

## 1.18.0

- The **Routes** tab now lists **every route you've made**, not just one zone's. The Zone dropdown starts on **All zones**, with each zone's name over its routes, and a scroll bar shows up when there are more than fit. Pick a zone in the dropdown to see only that zone's routes again.
- With All zones picked, **New route** starts on the zone you're in.
- **Run stats** on every route. Each node you gather on a route that's showing counts for it, and the route's third line on the **Routes** tab shows how many you've picked this session, for how long, and how many an hour you're getting right now. A run ends after 10 minutes with nothing gathered on the route, or when you leave the zone.
  - Each route keeps your **best run**: the most nodes an hour over a run of at least 5 minutes and 5 nodes. Beat it and chat tells you.
  - **/gpf stats** lists the routes in your zone with this session's numbers and their best runs.
- **Favourite route per zone**: switch on **Favourite** on a route on the **Routes** tab, and every time you come into that zone, that route shows and the zone's other routes hide. One favourite per zone. Going into a mine or a building and out again doesn't change what you switched yourself. Leave every Favourite off and nothing changes on its own.
- **Reverse** button on each route: rides the loop the other way round. The arrows and the TomTom waypoint follow it, and **Rebuild** keeps the new way round.
- **HUD without a route**: when no route is showing in your zone, the HUD now shows every herb and ore node GatherMate2 knows there, as dots round you, instead of hiding. Switch off **Without a route** on the **HUD** tab to hide it as before. Thanks to riklaunim78 for the idea.

## 1.17.0

The game no longer lets addons read the herb and ore dots on the minimap (since a WoW: Forever update on November 7, which hit other addons too), so the HUD can't show every node that's up. These two get as close as the game allows. Thanks to RawG for the idea.

- **Spot nodes near me** (HUD tab, off to start): uses the game's soft targeting, the same thing the interact key uses, to spot the herb or vein in front of you up to **30 yards** away. A node it spots is up right now and gets a **white ring** round its dot on the HUD for 5 minutes, or until it's picked. Switching it on turns on soft targeting for objects at 30 yards; switching it off puts your own settings back.
- **Share picks** (HUD tab, on to start): when you pick a node, party, raid and guild members who have GatherPath see it as an empty ring on their HUD, and you see theirs. So a node someone else just took doesn't look worth riding to.
- A node that's spotted up stops showing as picked, since it has grown back.

## 1.16.1

- New **/gpf scantest**: a quick test of whether the game lets GatherPath read the herb and ore dots on your minimap. If it can, a later version can show on the HUD which nodes are really up right now, not just the ones you picked. Thanks to RawG for the idea.
  - To try it: stand near some herbs or ore with **Find Herbs** or **Find Minerals** on, keep the mouse off the minimap, and type **/gpf scantest** (not in combat). Chat lists what's on your minimap. Names in green are nodes GatherMate2 knows. If nothing shows up, the game isn't letting addons read the minimap right now.

## 1.16.0

- The HUD now **stays up in combat**. If you'd rather it hid while you fight, switch off **Show in combat** on the **HUD** tab. Thanks to RawG for the idea.
- **Key binding for the HUD**: set a key in **Key Bindings**, under **AddOns**, **GatherPath Forever**, **Show or hide the HUD**. Thanks to RawG.
- **Picked nodes** on the HUD: a node you've just gathered turns into an **empty ring**, so the solid dots are the ones worth riding to. It turns back into a dot after **10 minutes**, about when it could have grown back. Thanks to RawG for the idea.
  - The game doesn't let addons see which herbs and veins are really up right now (the yellow tracking dots on the minimap are hidden from addons), so this goes by what **you** picked. A node someone else took still shows as a dot.
  - On the **HUD** tab: **Mark picked nodes** (on), **Hide picked nodes** (leave them off instead of a ring) and **Picked for** (1 to 30 minutes).
- **Combine duplicate nodes**: GatherMate2 sometimes saves the same herb or vein more than once in one place, so its icons stack up on the map (hover one and you see "Silverleaf" three times). The new **Combine duplicate nodes** button at the bottom of the **Display** tab (or **/gpf combine**) runs GatherMate2's own cleanup, which keeps one of each. Your routes keep their stops; click **Rebuild** on a route to take out any it had twice.
- The HUD shows one dot for a node saved more than once, even before you combine them.

## 1.15.0

- New **timed runs**, for when you don't have time for a whole zone. On the **New route** tab, set **Lap time** to how long one lap should take (5 to 60 minutes). GatherPath finds the busiest part of the zone and makes a loop through as many of your nodes as fit in that time, instead of one big loop that takes 50 minutes. Thanks to RawG for the idea.
- The time is riding time at your mount's speed (on foot until you've ridden one), not counting stops to gather. Chat tells you how many of the zone's nodes the run takes in, and the Routes tab shows "(10 min run)" beside its lap time.
- **Edit** a route to change its lap time, or slide it all the way left (**Whole zone**) to go back to every node. **Rebuild** keeps the time.
- Nodes GatherMate2 finds later don't stretch a timed run past its time: they join it the next time you **Rebuild** it, if they fit.

## 1.14.0

- New **HUD** in the middle of the screen: a see-through round map round your character with your route's line, its direction arrows, the line to the route and your herb and ore nodes as colored dots (green herbs, orange ore). It turns with you, so straight up on the HUD is straight ahead, and you can follow a route without looking down at the minimap. Thanks to RawG for the idea.
- It's off to start. Switch it on with **Show the HUD** on the new **HUD** tab, or type **/gpf hud**. On the same tab: **Turn with me** (off keeps north up), **Show nodes**, and its **size**, **zoom**, **opacity** and **height** on the screen.
- It takes the minimap's line width, colors and opacity, hides in combat and on flights, and only shows when a route is showing in your zone.
- **Restore defaults** on the Display tab puts the HUD settings back too.

## 1.13.0

- New **TomTom waypoint**, if you have the **TomTom** addon: TomTom's arrow points to the nearest stop of the route showing in your zone. When you get within 20 yards of it, the waypoint moves on to the next stop round the loop, the same way the direction arrows go (the other way if you've turned them round). Thanks to cidolfus27 for the idea.
- If you ride off somewhere else on the route, the waypoint starts again from the stop nearest you. It goes away when you leave the zone or hide the route.
- It's off to start. Switch it on with **TomTom waypoint** in the **Following a route** card on the **Display** tab, or type **/gpf tomtom**. Without TomTom the switch is greyed out and GatherPath works as before.

## 1.12.1

- **Route passes within** now goes up to **200 yards** (it stopped at 150), and moves in steps of 5.
- New routes start at **185 yards**, about as far as Find Herbs and Find Minerals show nodes on the minimap, so routes cut more corners and come out shorter. Thanks to Raz87 for the suggestion.
- Routes you already made keep their own distance. Click **Edit** on one and **Save changes** at a new distance to rework it.

## 1.12.0

- New **taboo areas**: parts of a zone your routes stay out of, like the mountains in Eastern Plaguelands. Nodes inside a taboo area are left out, and a route's line goes **round** the area instead of straight over it.
- Draw them from the new **Taboo areas** tab: pick the zone, click **Draw a taboo area**, then left-click the world map for each corner (right-click takes the last one back) and click **Finish** at the top of the map. You can still zoom and drag the map while drawing.
- When you add or delete an area, the routes in that zone are worked out again by themselves. Chat says how many nodes were left out.
- Taboo areas show on the world map in red, hatched. Turn that off with **Show on the world map** on the same tab.
- Nodes GatherMate2 finds inside a taboo area don't join your routes, and ones found elsewhere join them going round the areas.

## 1.11.0

- New **skip list** for nodes you never want in a route, like Poor Copper Ore or Wilted Peacebloom. On the **New route** tab, **right-click** a node to skip it: it's greyed out and marked "skipped", **Select all** leaves it out, and it's skipped in every zone and every route.
- New nodes of a skipped kind don't join your routes, and routes that already had it drop it the next time you **Rebuild** or **Edit** them.
- Right-click it again, or just click it, to stop skipping it. Type **/gpf skipped** to see the list.

## 1.10.0

- New **Restore defaults** button at the bottom of the **Display** tab. It puts every setting on that tab back as it was when you first installed GatherPath: line width, opacity and color on both maps, direction arrows, the line to the route, the range circle, adding new nodes and the minimap button. It asks first, and your routes are kept.
- If you'd hidden the lines from the minimap button, they come back too.
- The cards on the Display tab sit a little closer together to make room for the button.

## 1.9.0

- New **line to the route** on the minimap: when you're away from your route, a dashed line in the route's color points from you to the nearest point of it, so you know where to join the loop. If the route is off the minimap, the line runs to the edge toward it. It goes away once you're within 20 yards of the route. Turn it off with **Line to the route** on the **Display** tab.
- Each route on the **Routes** tab now shows **about how long one lap takes**. GatherPath remembers your speed the last time you rode a mount and uses it; until you've ridden one, it says "on foot".
- The Display tab's **Direction arrows** card is now called **Following a route** and holds the new switch too.

## 1.8.0

- New **direction arrows** along your route lines, on the world map and the minimap, so you can see which way round to ride the loop and never double back by mistake. They take the line's color, opacity and width, and stay the same size as you zoom.
- On the **Display** tab, the new **Direction arrows** card has **Show arrows** (on to start) to turn them off, and **Reverse direction** to ride every loop the other way.
- A route with only two stops (there and back) gets no arrows.

## 1.7.1

- The **Select all** buttons on **New route** are no longer cut off at the top.
- The window is taller, so the list of herbs, ore and treasure on **New route** shows about five more rows before you need to scroll, and the **Routes** tab shows more routes.

## 1.7.0

- **Routes are worked out faster**, so you wait much less on "Working out the shortest loop...": up to six times faster on big routes (hundreds of nodes), about twice as fast with **Route passes within** on. The game still keeps running smoothly meanwhile. Routes also come out a little shorter, usually 2 to 5%.
- New **Range circle** on the **Display** tab: a ring round you on the minimap, 100 yards to start, the furthest Find Herbs and Find Minerals show nodes. Switch it on, then pick its **color**, **opacity** and **radius** (20 to 200 yards). It's off to start, and it stays even when you hide the route lines.
- Routes you already made keep their line until you **Rebuild** or **Edit** them.

## 1.6.0

- **Select all** beside each kind of node on **New route** (Herbs, Ore, Treasure and so on) switches on every node of that kind. Click it again (it then reads **Clear all**) to switch them all off.
- The **Name** box on New route now starts with the zone, for example "The Barrens - ". Type the rest, or leave it and the rest is made from the nodes you picked, shown in grey until you do. Change the zone and the name follows, unless you've typed your own.

## 1.5.0

- New on the **Display** tab: the world map and the minimap each get their own **opacity** slider (they used to share one), so you can keep a bold line on the world map and a faint one on the minimap, or the other way round. Your old opacity is kept for both.
- New **line color** for each map. **Each route's own color** is on to start, so nothing changes until you want it to. Turn it off and click the **Line color** square to draw every route on that map in one color you pick, for example white on the minimap so lines stand out against the terrain.

## 1.4.0

- **New route** on the **Routes** tab now opens New route in the zone you were looking at, so you only have to pick the nodes. Everything else still starts blank. The **New route** tab on the left still starts with no zone.

## 1.3.0

- **Combine nodes within** is gone: **Route passes within** now does its job. Nodes close together become one stop on their own, and the route still comes within your distance of every node.
- Routes with **Route passes within** on are much shorter: about a third shorter at the default 100 yards, whether nodes grow in patches or are spread out. They are also worked out several times faster.
- Routes you already made keep their line until you **Rebuild** or **Edit** them. Do that to get the shorter route.

## 1.2.1

- Fixed: with a route already made, the window stopped filling in. On **New route** the **Zone** list was empty and the two sliders showed no values; on **Routes** the **Rebuild** button didn't grey out. Everything works again with routes in the list.
- The **Routes** tab is tidier: **Edit**, **Rebuild** and **Delete** sit in a row beside the name (they no longer overlap), and the route's details get two lines under it, so nothing is cut off.
- Clearer names on **New route**: **Merge nodes closer than** is now **Combine nodes within**, and **Pass within** is now **Route passes within**. They work the same as before.

## 1.2.0

- **New route** now opens blank every time: no zone, no nodes picked, no name, and **Merge** and **Pass within** at their defaults (off and 100 yards). Pick a zone from the list or click **My zone**.
- New **Edit** button on each route in the **Routes** tab: it opens the route's zone, nodes, name, merge and pass within so you can change them, then **Save changes** finds the loop again. The route keeps its color and stays where it is in the list. **Cancel** leaves it as it was.
- An edited route still needs a name of its own in its zone. If the nodes you pick aren't in GatherMate2, the route is left as it was.

## 1.1.1

- **Pass within** now starts at 100 yards instead of 50. Find Herbs and Find Minerals show nodes anywhere on the minimap (about 67 to 233 yards depending on zoom), so 100 still lets you see every node at any zoom and makes routes shorter. If you had it at 50 from 1.1.0, it moves to 100; set it back on the New route tab if you prefer. Routes you already made are unchanged.

## 1.1.0

- New **Pass within** setting for new routes (50 yards to start, 0 to 150): with Find Herbs or Find Minerals on you can see a node on the minimap before you reach it, so the route only comes that close to each node instead of right up to it. It cuts corners and is shorter.
- Routes list how many nodes they take you past, and how close they pass.
- Existing routes are unchanged.

## 1.0.2

- Fixed: making a route with the same name as one already in that zone made a hidden copy that sat under the first one on the map. Now each route in a zone needs its own name: GatherPath says so in chat and keeps what you picked, so you can change the name (or Rebuild the route you already have). Renaming a route to another route's name in the same zone is turned down the same way.

## 1.0.1

- The description now recommends GatherMate2 Data (Wowhead Classic): import its herb and ore nodes into GatherMate2 to make full routes through a zone before you've gathered it yourself.

## 1.0.0

- First release.
- Make routes from GatherMate2's herb, ore, fishing and treasure nodes: pick a zone and the nodes, and GatherPath finds the shortest loop through them.
- Routes are drawn on the world map (the zone's map, and thinner on the continent's) and on the minimap, turning with it.
- Several routes per zone, each with its own color; show, hide, rename, rebuild or delete each one.
- Nodes GatherMate2 records later join the routes they belong to.
- Merge nodes closer than a distance you choose into one stop.
- Line widths, opacity, a minimap button, and `/gpf`.
