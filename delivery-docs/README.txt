HEARTHSIEGE 0.19.1 - A TALE OF VAEL - a Dungeon Siege-style action RPG
==========================================================================
Windows 10/11, 64-bit. Unzip everything and run Hearthsiege.exe (the game
data is in Hearthsiege.pck next to it). Needs a Vulkan-capable GPU (any gaming PC
from the last ~8 years). If it runs slowly, open Settings and pick Low.
Saves and settings go to %APPDATA%\Godot\app_userdata\Hearthsiege\

UNZIP ONCE, THEN THE GAME UPDATES ITSELF
- Unzip this into ONE folder you keep (for example Documents\Games\Hearthsiege)
  and run Hearthsiege.exe. Keep Hearthsiege.exe and Hearthsiege.pck together.
- When a new version is out, the main menu shows "Update to vX.Y.Z". Click it,
  read what's new and press Update now: the game downloads it, closes, swaps
  its files and starts again. No new folders needed.
- The version it replaced is kept in old_versions\vX.Y.Z inside the game
  folder (the newest 5); run the Hearthsiege.exe in there to go back.
- Your saves live in %APPDATA%\Godot\app_userdata\Hearthsiege (paste that into
  the Explorer address bar), NOT in the game folder, so updates never touch
  them. They are also backed up to its "backups" folder before every update,
  on the first start of a new version and before a restore (newest 10 kept).
  Main menu > Backups lists them and can restore one.

NEW IN 0.19.1 - THE DEEP PLACES
- The Greyholm Catacombs are vast now: a west ossuary wing and an east crypt
  hall. In the west, open stairs go down to the Deep Ossuary, and from
  there down again to the Vault of the Ninth, where the Ossuary King waits.
- Fort Varn Keep is twice the size: barracks, a chapel, kitchens and an
  upper court guarded by an ogre. Stairs in the kitchens lead down to the
  Cellars of Fort Varn and Brisk the Gaoler.
- A crack at the back of Mossback Cave drops into the Glowing Deep, home of
  Old Coil, the Viper Queen.
- Puzzles open the best treasure rooms. Pull levers in the right order,
  light every brazier before the first one burns out, or turn the right
  carved stone. Read the plaques, slates and scratchings nearby (press F):
  they tell you how.
- More secret walls: some levels have two now.
- Bosses of the deep levels stay dead once beaten.

NEW IN 0.19.0 - INTO THE MARSH (ACT II, PART ONE)
- Act II begins once Act I is done: Lady Vey sends you east toward
  Greyhaven. Find Warden Corwin's abandoned camp on the marsh road, break
  the Green Hags' coven, defeat Mother Grisel the Hag Mother, free Corwin
  and bring word back to Lady Vey. A green beacon marks the way.
- Mirefen Marsh is dangerous now: Green Hags throw poisoning hex bolts,
  giant marsh vipers and bog wasps are venomous, and green slimes heal
  themselves unless you burn them (any fire damage, e.g. Fireball).
- Giant bats flap through the caves, catacombs and the spider lair.
- Rocks from a rockfall trap stay where they land (the ones at the sides
  block the way; the middle stays open).
- Gloves and boots drop a little less often.
- Still to come in 0.19.x: repeatable quests and the road over the Hollow
  Peaks to Greyhaven.

NEW IN 0.18.0 - TRAPS AND GEAR
- Dungeons hide traps: tripwires across passages bring the ceiling down,
  pressure plates fire poisoned darts, and some chests have a poison needle.
- New skill, Perception & Thievery: walk near a hidden trap and you may spot
  it (better with skill). Spotted traps glow red; press F to disarm (the odds
  show in the prompt; a slip can set it off). Some chests are locked - press
  F to pick the lock. All of it raises the skill.
- Poison: you lose health each second and the health orb turns green. An
  Antidote cures it (trader, or brew herb + berries + mushroom).
- Gloves and Boots slots. Gloves: Melee, Ranged, Mining, Thievery,
  lockpicking, poison resistance. Boots: speed, higher jumps, steeper slopes,
  no slowdown in webs or water. Found as loot, sold, or crafted.
- Caves have a dim rock ceiling now instead of pure black overhead.

NEW IN 0.17.0 - INTERIORS AND CAMERA
- Caves are natural now: rock walls bulge in and out, so passages vary in
  width, lean in overhead and have ragged tops. Cave floors are uneven.
  Crypts, keeps and houses lose their square corners.
- Inside caves, crypts and buildings the camera eases down to an
  over-the-shoulder view behind your hero. It swings behind you as you walk,
  Q/E or middle-drag still turn it (drag up/down tilts it), the wheel zooms,
  and it pulls in rather than going through walls. Mouse aim works the same.
  Outside it's the usual overhead view.
- Sharper indoors: the nearest torches cast real shadows, ambient occlusion
  is stronger, textures are crisper and edges smoother. A soft lantern glow
  follows your hero underground.
- The party frames (top left) show you and every follower, up to six.

NEW IN 0.16.0 - FIXES AND HOME DEFENSE
- Followers no longer bump into you or each other (they still collide with
  walls, rocks and enemies).
- Fixed: the lost child you escort home no longer vanishes if you get far
  ahead. A child who falls far behind or gets stuck catches up with you.
- Caves and dungeons: rocks and furniture now block exactly what they look
  like, sit on the floor, and narrow passages are kept clear. Secret doors and
  hidden passages are unchanged.
- Home garrison:
  - Party window > "Guard home" sends a follower home to defend it.
  - Captain Hale hires Hearthvale guards (80 gold each plus 8 gold a day).
    They man your towers with crossbows, then ballistas, then the yard.
  - New Ballista (Build > Defense, Homestead): heavy bolts at raiders up to
    40 m away while a guard or follower works it.
  - Two new followers for hire in Hearthvale: Kestra Vane (sword and shield,
    150 gold) and Wynn of the Green (thorn bolts and healing, 200 gold).
  - Raids on a garrisoned home happen even when you're away and can be won
    without you. You get a message ("Your garrison repelled the raid..." or
    "Losses: ..."); the workbench shows the last raid report.
- Towers no longer get free guards: hire them from Captain Hale.

NEW IN 0.15.0 - BUILDING AND SIEGE
- Build > Defense: put a Field Workbench down anywhere in the wilds. You can
  build outdoor pieces and defences within about 20 m of any workbench.
- Home tiers (Camp, Homestead, Holdfast, Keep): upgrade at a workbench. Higher
  tiers make recipes cheaper and crafted gear better, unlock stronger
  defences, and from a Homestead benches craft from chests within 20 m.
- Defences have health: palisades, gates, watchtowers and stone towers (with
  crossbow guards), stone ramparts, spike traps and bear traps. Press F on a
  damaged one to repair it, or use "Repair defences" at a workbench.
- Once you have 3 or more defences, raiders come for your home every couple
  of days. The bands get bigger with your home tier and bring gate-breaker
  ogres and goblin sappers that tear down walls.

NEW IN 0.14.0 - INVENTORY
- Drag and drop between the pack, equipment, tool belt and chests (it stacks,
  swaps or equips).
- Tool belt: 4 hooks for pickaxes, hatchets, shovels and lights. They work
  from the belt.
- Hotbar: drag potions, food, lights or abilities onto 1-8, or hover an item
  and press a number. Right-click a hotbar slot to clear it.
- Right-click uses an item; Ctrl+right-click drops it. Shift-click sends an
  item to the open chest, shop or party member, or to and from the belt.
- Sort buttons; chests have Take all and Stack matching.
- Bigger backpacks (48/56/64 slots), crafted at the workbench. Right-click
  one to use it.

NEW IN 0.13.1 - DISTINCT ENEMIES
- Each enemy family has its own sounds and tactics: beasts circle and lunge,
  goblins dart in and run when hurt, trolls charge, the dead chase further.
- Bandits, cultists and pirates shout tactics and taunts over their heads.
- Every creature varies a little in size and colour.
- About 1 in 20 wild creatures is a named elite (golden halo): tougher,
  bigger and with better loot.
- Wild boars near the deer meadows; corrupted boars in Act I; the dead
  courier now lies naturally.

NEW IN 0.13.0 - A TALE OF VAEL
- The story now takes place in the Western Reach of the Kingdom of Vael, in
  the year 1328. The new intro tells the founding of Vael, the Seck War, Eira
  Vey, the Fracture and the failing seals.
- Lady Ilse Vey (formerly Elder Maren) gives the main quest, Act I - The
  Fraying Seals, in 7 steps: missing sheep, Seck-tainted beasts, a dead
  courier, Seck thralls in Greyholm Catacombs, the binding shard, Malyth in
  the Underhalls, and the ending at her hall. Act II is coming later. A
  violet light shows where to go next.
- Saltmere is now Stoneford, a Meister port. Castle Varn is now Fort Varn, a
  ruined Legion outpost. The dark elves are now Seck thralls.
- Two new companions you can recruit: Garran Tull (a retired Legion scout,
  by the north gate) and Snikket (a goblin trader, by Tobin's stall).
- 15 lore books to read. They collect in the Codex at the top of the
  Journal (J).
- Older saves get Act I too, with the steps you have already done ticked off.

NEW IN 0.12.0
- The self-updater, save backups and the Backups screen described above.

NEW IN 0.11.0 (co-op, 2-4 players)
- Main menu > Co-op (Host / Join). Type your name, then:
  * Host my saved game / Host a new world: play as normal; up to 3 friends
    can join. The host's PC runs the world, creatures, loot, quests and save.
  * Join: type the host's IP address and port (default 7777).
- Everyone brings their own hero. A joining player's skills, pack, gear and
  gold are saved on their own PC (character.json in the saves folder) and
  come along to any host's world.
- Synced: players see each other move, fight and fall; the same creatures,
  their wounds and deaths; drops go to whoever picks them up first; kill XP
  is shared within 40 m; the host's companions fight with the group; the
  host's home updates for everyone as they build. Press Enter to chat.
- Host-only for now: going inside crypts/caves/houses, sailing to Skerrow
  Isle, building (friends see the host's building live) and the quest log
  (friends' kills still count toward the host's quests). Each player sees
  their own villagers and opens their own copy of a chest.

HOW TO PLAY CO-OP OVER THE INTERNET (no port forwarding): TAILSCALE
1. Everyone installs Tailscale (free, https://tailscale.com) and signs in.
   The host invites the friends to their tailnet (Tailscale admin console >
   Users > Invite, or "Share" the host's machine with each friend).
2. The host clicks the Tailscale tray icon and copies their 100.x.y.z address.
3. Host: Co-op > Host. Friends: Co-op > Join, type that 100.x.y.z address
   and port 7777.
On the same home network, join the "Your address: 192.168..." the host sees
after hosting. Allow Hearthsiege through the Windows firewall when asked.
Or forward UDP port 7777 on the host's router and use the host's public IP.
Everyone must run the same version.

NEW IN 0.10.1 (fixes)
- Skerrow Isle: green trees, the minimap shows the isle, Blackwake's health
  bar hides when he gives up, and the Gull waits at the isle's jetty.

NEW IN 0.10.0 (the coast and the Grey Sea)
- The vale now ends in a beach and the sea to the east, and the Saltrun river
  runs down to it, with bridges where roads cross it.
- Stoneford, a port town on the coast. Corwin the ferryman rows you between
  Stoneford, Reedford Landing and Wreckers' Cove (Esc skips the ride).
- Pirates hold Wreckers' Cove. The Drowned Ones walk the shore at night.
- Captain Marrow (at the end of the pier) sails you to Skerrow Isle for 40
  gold. On the first crossing a giant squid attacks the ship: fight it from
  the deck, gather its spoils, then take the helm (F) to sail on.
- On Skerrow Isle: Captain Blackwake's camp and hoard, a haunted wreck and
  Stoneford's stolen strongbox. Board the Gull at the isle's jetty to go home.
- New quests from Ysolde, Nella and Marrow.

NEW IN 0.9.0 (monster visuals)
- Goblins, trolls, werewolves and skeletons (and the Bone Warden) are now
  detailed models that walk, swing, flinch and fall with full animations and
  carry their weapons and shields.
- Wolves are realistic wolves that trot, gallop and bite.
- Emberwing the dragon is a detailed red dragon that beats its wings, rears
  back to strike and flies while it moves.
- Spiders wear bristly chitin with glowing markings.

NEW IN 0.8.1 (hidden depths)
- Return Hessa's locket, then go back to Greyholm Catacombs: the stairway in
  the hidden room (behind the cracked wall) now leads down to the Underhalls.
  Dark elves with strong magic live there, led by Malyth the Shadow-Weaver.
- In the Underhalls, three carved stones stand in one room. Turn the right one
  and a hidden passage opens. (Hunter Wren knows which one.)
- Behind it is the Lair of the Broodmother: giant spiders, sticky webs that
  slow you, and the Broodmother herself. Spider silk makes a Spidersilk Mantle.
- Each new area has its own quest, loot and a legendary boss drop.

NEW IN 0.8.0 (economy and loop)
- Quest items are handed back: talk to Old Hessa with her locket, or to Tobin
  with his ledger, and pick "Give ...". The rewards include rare materials
  (silver/steel ingots, gems). Hessa hints at the deep catacombs (next update)
  and Tobin opens his back room (ingots, gems, better gear).
- Looted chests, urns, crates and barrels refill after a few in-game days, each
  on its own clock.
- Dismantling Bench (Build menu > Outdoors, next to the forge): breaks crafted
  gear back down into about half of its materials (always at least 1 of the main one).
- Traders pay less for loot. Spend gold on Tobin's ingots and supplies, or on
  lessons: Captain Hale (swordplay, marksmanship) and Hessa (magic), one lesson
  per skill per day.

NEW IN 0.7.1 (fine-tuning)
- The gate guards (Aldric, Captain Hale) really fight raiders now.
- Hits jolt the camera and knock enemies back; red screen edges when you're hurt.
- More skill XP when companions land the killing blow.
- Target frame shows level, health and Easy / Tough / Deadly.
- Sword-carriers idle in a sword stance; ogre knees no longer clip.

NEW IN 0.7.0 (a proper start, creatures that fight)
- New Game > "Play the story intro and tutorial": a short narrated flyover of the
  vale (Space/Esc skips), a calm arrival where Captain Hale greets you, then a
  guided first day: talk, move, equip, a safe first fight, loot, gather, build a
  floor/doorway/door, cook, recruit Bryn, take a bounty, report back.
- Objective tracker, a golden waypoint beacon with an off-screen arrow, and
  one-time tips (turn them off in Settings). Skip the tutorial from the pause menu.
- A gentle first day: no raids or war bands, big creatures near the village leave
  you alone unless attacked.
- Every hostile creature audited: archers shoot, casters cast, brutes swing
  two-handed, the bear lunges, raiders push into the square, creatures no longer
  give up the chase on a detour. Deer flee properly. Camera a touch closer.

NEW IN 0.6.0 (models)
- Real-proportioned, textured people (hero, companions, villagers, wanderers, bandits,
  cultists, the giant) replace the chibi models; free CC0 Quaternius characters,
  outfits and animations (see CREDITS.txt).
- Orcs, ogres, lizardfolk and the giant each have their own look now.
- A helmet shows as a hood and body armour as pauldron and bracers on the hero.
- Matte, muted materials on the remaining low-poly creatures.

NEW IN 0.5.0 (the world)
- Landmarks with their own interiors (entered through a fade): Fort Varn Keep,
  Greyholm Catacombs under the cemetery, Mossback Cave, an abandoned farmhouse
  and the Widow's Cottage. Each has monsters, chests and a secret room behind a
  cracked wall (search it). A hidden grove with a shrine waits to be found.
- Quests: rescue Tamsin (Mossback Cave), the Widow's Locket and Tobin's Ledger
  (lost items), the Bandit Lord (Fort Varn) and Hold the Line (village raids).
- Raids: goblins, skeletons, orcs or lizardmen march on Hearthvale every few days.
- Wandering encounters on the roads: merchant, healer, lost child, pilgrim -
  or bandits, cultists, an ogre warband, a giant and, rarely, a dragon.
- New villagers: Marta, Old Hessa, Captain Hale, Farmer Oswin, Brother Aldo, Pip.
- Party window (P): followers' gear, a 4-slot pack (they drink their potions),
  stance (Aggressive / Defensive / Follow / Hold) and style (Melee / Ranged).

NEW IN 0.4.0 (crafting and building)
- Ore veins: copper, tin, coal, iron, silver and gems. Iron needs a bronze pickaxe,
  silver and gems an iron one. Worked-out veins regrow.
- Smelter and Forge & Anvil (Build > Outdoors): ingots (copper, bronze, iron, steel,
  silver), metal weapons, armour, shields, jewellery and tools.
- Iron Shovel: stake a Homesite (Build > Outdoors) anywhere in the wilds - it clears
  trees and rocks and levels a 20 x 20 m plot for a new home (up to 4).
- Outdoor pieces can go anywhere within 24 m of a home. New torch post.
- Carry a Torch, Lantern or Everglow Orb for light: click it in the pack, or press L.
- New meals and potions (Stoneskin, Might, Quicksilver, Troll-blood).

NEW IN 0.3.1 (fixes)
- Loot always lands on walkable ground and can be picked up from further away.
- Creatures can no longer climb onto the bear-cave hill or rocks.
- The quest board opens a proper, readable window.
- Map labels no longer overlap.
- Big night fights get a "battle light" so you can see what you're fighting.

NEW IN 0.3.0
- The crypt is lit, and walls between the camera and your party fade away.
- Nights are brighter and fights readable; the hero carries a faint lantern glow.
- Quest board by the well in Hearthvale: six repeatable bounties for gold and XP.
- Compass at the top of the screen; map and minimap icons for every key place.
- More to build: single bed (sets respawn), couch, stool, tables, shelves, oval rug,
  wall torches and candles (click to light/snuff), painting, books, keg, crates.
  New Decor and Outdoors tabs in the build bar.
- v0.1 saves load: your house moves onto the new plot.

NEW IN 0.2.0
- Random world from a seed (pick it on the New Game screen), about 800 m across.
- The village is safe: goblins live in their walled village, wolves in the woods.
- Bears, trolls (use fire to stop them regenerating), werewolves at night. Monsters
  respawn after a while.
- Crypt has stairs both ways, an exit portal after the boss, and lots of urns,
  sarcophagi and bone piles to search. Pause menu -> Unstuck if you ever get stuck.
- Space jumps. You step up onto foundations; outside doors get wooden steps.
- Woodcutting and Mining skills give more wood and stone as they level.
- Hunt deer, stags and birds for meat, leather, bone and feathers.
- Forage herbs, berries, mushrooms, vegetables and apples; plant a Garden Bed.
- Cook at the fireplace or a campfire for health/mana buffs; brew potions in the
  Alchemy tab of the crafting bench.

GETTING STARTED
- New Game -> pick a seed (or keep the random one) -> talk to Lady Ilse Vey (the dark-haired woman with the "!" by the big hall)
- She gives you two quests: clear the goblin camp, and build a home on your plot
  (the gold-outlined field east of the village square). Beat the goblins and a
  third quest sends you into Hollowmere Crypt to face the Bone Warden.
- Your party: Bryn (axe and shield tank) and Elara (mage: she heals and throws fireballs).

CONTROLS
Movement & combat
  Left-click ground ........ move (hold the button to keep walking)
  W A S D .................. move
  Space .................... jump
  Left-click enemy ......... attack
  Left-click NPC/loot/door/chest/tree/rock ... interact (talk, pick up, open, chop, mine)
  Right-click .............. cast the selected spell (Fireball or Healing Light) at the cursor
  1 Power Strike  2 Volley (needs a crossbow)  3 Fireball  4 Healing Light
  5 health potion  6 mana potion
  F ........................ interact with the nearest thing
  Alt ...................... show all loot names
Camera
  Q / E or middle-mouse drag ... orbit       Mouse wheel ... zoom
Party
  G ........ cycle formation (Wedge / Line / Column)
  T ........ cycle stance (Aggressive / Defensive / Passive / Hold)
  P ........ party window: follower gear, pack, stance and fighting style
Windows
  I or Tab inventory | K character & skills | J quest log | M map | Esc pause (Unstuck)
  Click a fireplace or campfire to cook (Shift-click lights it / puts it out)
  F5 quick save | F9 quick load (autosave every 3 min and whenever you sleep)
Home building (on your plot)
  B ............ build mode on/off
  Left-click ... place the piece (green ghost = valid, red = invalid; the reason is shown)
  Right-click or X ... remove the piece under the cursor (full refund)
  R ............ rotate     PgUp / PgDn ... build on the upper / ground floor
  1-8 .......... pick a piece from the current tab (Structure / Furniture)
  Wood: click trees.  Stone: click big rocks.  Or buy both from Tobin the Trader.
  Furniture: Bed (sleep until morning + sets your respawn point), Storage Chest
  (24 slots, really keeps items), Fireplace, Crafting Bench (potions and gear),
  table, chair, bookshelf, cabinet, armchair, rug, lamp, barrel, banner.
  Decor tab: rugs, lamp, wall torch, candles, painting, books, banner, barrel, keg, crates.
  Outdoors tab: Garden Bed (plant seeds or vegetables) and Campfire (cooking).

SKILLS
No classes. Melee, Ranged, Combat Magic, Nature Magic, Woodcutting and Mining each
level up when you use them. Better gear needs higher skill.
