# Hearthsiege - A Tale of Vael

*Defend the Reach. Build a home. Mind the seals.*

**Version 0.19.2**

A Dungeon Siege-style action RPG with a home-building system, made in **Godot 4.7.2** (GDScript, Forward+ renderer, Jolt physics).
Lead a small party across a randomly generated vale: a walled goblin village, wolf dens in the woods, a bear cave, trolls, werewolves by night, and a crypt. Hunt, forage, cook, brew, loot gear, level skills by using them, and build and furnish your own house in the village of Hearthvale.

## What's new in 0.19.2 (depth, part three: radiant contracts and the Hollow Peaks)
- **Radiant contracts** (`Game.RADIANT_POOLS`, `radiant_offer`, `quest_objectives`, `quest_reward`):
  `r_contract` on the Hearthvale board and `r_patrol` (opens once Corwin is free) roll a quarry
  group, count, place and purse each time. A fresh offer is posted after each one is done, and the
  same quarry never comes up twice in a row. Kills count by `Game.radiant_group(enemy_type)`.
- **Act II, part two** (`scripts/act2b.gd`): Legion milestones from the marsh to a waystation, then
  Stonemaw (troll boss, regenerates unless burned) and bats in the Hollow Pass on the highest hill
  ground. Corwin's seal wakes the Seck seal stone, and Corwin waits at the gate of Greyhaven.
- **Size pass:** marsh vipers 0.62 → 0.44 (their reared pose read as a green column), Viper Queen
  1.25 → 0.95, green slimes 0.55 → 0.75.

## What's new in 0.19.1 (depth, part two: deep levels, secrets and puzzles)
- **Bigger levels:** Greyholm Catacombs (15 rooms, ~164 cells) and Fort Varn Keep (16 rooms) roughly
  doubled; the cave gained a grotto. Interiors may now span 24 cells out (nav rebuild rect ±100 m).
- **Multi-level chains** (`up`/`stairs`): catacombs → Deep Ossuary → Vault of the Ninth (boss: the
  Ossuary King); keep → Cellars of Fort Varn (Brisk the Gaoler); cave → the Glowing Deep (Old Coil,
  the Viper Queen). Boss types are in `Landmarks.BOSS_TYPES` (no respawn).
- **Secrets and puzzles** (`scripts/landmarks.gd`): plans take `secrets` (extra secret walls keyed
  `<iid>#n`), `puzzles` (`levers` with a code order, `braziers` that must all burn at once, `stones`
  with an answer) and `inscriptions` (readable clue plaques). Traps and clutter keep off them.

## What's new in 0.19.0 (depth, part one: the marsh and Act II)
- **Act II, part one** (`scripts/act2.gd`): starts after Act I. Warden Corwin's camp on the marsh
  causeway, the Green Hag coven (3 hags), Mother Grisel (boss, regenerates unless burned),
  freeing Corwin (Warden's Seal), report to Lady Vey. Beacon-guided, auto-added to old saves.
- **Swamp monsters** (Quaternius CC0): Green Hags (hex bolts that poison), giant marsh vipers and
  bog wasps (venomous), green slimes (regenerate unless burned). `Layout.marsh_spots` places ten
  marsh spawners deterministically.
- **Giant bats** fly (hover height with a bob) in caves, catacombs and the spider lair.
- **Rockfall rocks are solid** (side rocks get colliders, the centre line stays passable);
  **gloves/boots** drop ~35% less often.
- Next 0.19.x part: radiant quests, the Hollow Peaks toward Greyhaven, monster size pass.

## What's new in 0.18.0 (traps and gear)
- **Traps:** tripwire rockfalls across narrow passages, pressure plates with poisoned darts, and
  poison needles in chest locks, placed deterministically per interior (`scripts/trap.gd`).
- **Perception & Thievery:** passive trap spotting (red highlight + label), F to disarm with a
  shown chance, lockpicking on locked chests; all give skill XP.
- **Poison:** damage over time with green numbers and a green health orb; antidotes cure it,
  poison resistance gear weakens it; giant spiders and the Broodmother are venomous.
- **Gloves and Boots:** two new slots with their own affixes (melee/ranged/mining/thievery/
  lockpicking/poison resistance; speed/jump/slopes/web-walk/water-walk), loot, shop, 8 recipes.
- **Cave ceiling:** a dim, downward-facing rock roof (invisible from the overhead camera).

## What's new in 0.17.0 (interiors and camera)
- **Natural caves:** cave walls are a noise-shaped rock skin over the room grid. They bulge in and
  out (passages vary in width), lean in towards the top and have ragged crowns, and the floors are
  lumpy. Collision follows the rock, and openings between cells always stay passable. Built rooms
  (crypts, keeps, houses) get chamfered corners instead of square boxes. Secret walls are unchanged.
- **Over-the-shoulder camera indoors:** inside any instance the camera eases down to a low view
  behind the hero's right shoulder. It swings behind you as you walk (unless you just turned it),
  Q/E and middle-drag still turn it, drag tilts it, the wheel zooms 3-10 m, and a swept sphere
  keeps it out of the walls. Mouse aim is unchanged. It eases back to the overhead view outside.
- **Sharper indoor graphics:** the nearest torches cast shadows (3 on Medium, 6 on High),
  stronger SSAO and SSIL, 16x anisotropic filtering with a sharper mip bias, 4x MSAA, and a soft
  lantern glow on the hero underground.
- **Party frames for everyone:** you plus up to six followers; followers on Guard home say so.

## What's new in 0.16.0 (fixes and home defense)
- **No more shoving matches:** followers don't collide with you or each other (they still collide
  with the world and enemies).
- **Lost child escort fixed:** the child no longer vanishes once you're ~170 m from where you found
  them; a child far behind or stuck catches up with you.
- **Instance props:** cave and dungeon clutter now has colliders matching what you see, sits on the
  floor, and corridors only get small clutter, so nothing looks like it blocks a passage. Secret
  doors and hidden passages are unchanged.
- **Home garrison:**
  - **Guard home** in the Party window stations a follower at home.
  - **Captain Hale hires Hearthvale guards** (80 gold plus 8 a day; 2 + 2 per home tier). Guards
    man the tower platforms with crossbows, then ballistas, then the yard. If you can't pay, some
    of them leave.
  - **Ballista** (Defense, Homestead): fires heavy bolts up to 40 m while a guard or follower
    works it.
  - **Two new followers for hire:** Kestra Vane (shield-sergeant, 150 gold) and Wynn of the Green
    (hedge-druid healer, 200 gold).
  - **Raids while you're away:** a garrisoned home is raided even when you're far off or
    underground, and the fight is resolved from guards, followers, manned ballistas and walls.
    You get "Your garrison repelled the raid..." or a "Losses: ..." report, and the workbench
    shows the last one.

## What's new in 0.15.0 (building and siege)
- **Build anywhere near a workbench.** Put down a **Field Workbench** anywhere in the wilds (Build >
  Defense). You can build outdoor pieces and defences anywhere within about 20 m of any workbench,
  and craft at it. Houses still go on your plot or a homesite.
- **Home tiers: Camp, Homestead, Holdfast, Keep.** Upgrade at any workbench (the crafting window
  shows what the next tier costs and gives). Each tier:
  - makes recipes cheaper (10/20/30% fewer materials) and crafted gear better (a higher item level,
    and a grade more rarity from a Holdfast);
  - from a Homestead, lets benches **craft straight from chests within 20 m**;
  - unlocks stronger defences, and the bench shows a grindstone, an anvil and a banner as it grows.
- **Defences with health.** Palisade (400 HP), Palisade Gate (500), Watchtower (700, a crossbow
  guard; two from a Holdfast), Stone Rampart (1200), Iron-bound Gate (1600), Stone Tower (1800, two
  guards), plus Spike Traps and Bear Traps that hurt and slow raiders and wear out as they do.
  Gates open and close with F. A damaged piece shows a health bar. F repairs it for a share of
  its wood or stone, and **Repair defences** at a workbench mends everything nearby.
- **Raids on your home.** Once you've built 3 or more defences, a war band of bandits, goblins,
  orcs or skeletons comes for your home every couple of days. Raids grow with your home tier:
  4 raiders at a Camp, 7 with a **gate-breaker ogre** at a Homestead, 11 with torch-carrying
  **goblin sappers** at a Holdfast, and 13 with a troll at a Keep. They hack through walls and
  gates in their way. Hold them off for gold. Village raiders also attack your walls when they
  run into them.

## What's new in 0.14.0 (inventory)
- **Drag and drop** items between the pack, the equipment slots, the tool belt and storage chests.
  Dropping an item on the same kind stacks it, on another item swaps them, and on a gear slot
  equips it.
- **Tool belt.** Four belt hooks hold pickaxes, hatchets, shovels and lights. New tools hook
  on by themselves and work from the belt, which keeps the pack free.
- **Hotbar you set up.** Drag potions, food, lights or abilities onto slots 1-8, or hover an
  item and press a number. Right-click a slot to clear it, drag slots to swap them, and use
  **Reset hotbar** to go back to the defaults. Your layout is saved.
- **Right-click uses** (drink, eat, equip, light a lantern, hang a tool, open a backpack).
  **Ctrl+right-click** drops an item.
- **Shift-click transfer** sends an item to the open chest, shop or party member, or between the
  pack and the belt.
- **Sort** buttons for the pack and chests: gear by slot, then tools, potions, then materials,
  with stacks merged. Chests also get **Take all** and **Stack matching**.
- **Upgradable backpacks.** Craft them at the workbench: Leather Backpack (48 slots), Reinforced
  Backpack (56) and Silk-lined Rucksack (64). Tobin also sells the leather one.

## What's new in 0.13.1 (distinct enemies)
- **Every enemy family sounds and fights differently.** Beasts snarl, circle and lunge; goblins
  cackle, dart in and bolt when hurt; the dead rattle and chase further; trolls and ogres roar and
  charge; spiders lunge; lizardmen hiss; the Seck whisper.
- **Bandits, cultists and pirates shout.** They call out tactics ("Flank them!", "Keep shooting!",
  "Fall back!"), taunt you when you're hurt and spread out to flank. Shouts float above their heads.
- **No two are the same.** Each creature gets a slightly different size and colour.
- **Named elites.** About 1 wild creature in 20 is a named elite, for example *Old Scar*, *Red Jenna*
  or *Sir Rattlebones*. An elite is bigger, has about twice the health and hits harder. It has a
  golden halo and ring and drops better loot and gold.
- **Boars.** Wild boars root near the deer meadows, and Act I's Seck-tainted pack now has corrupted
  boars (CC0 model, see CREDITS.txt). The dead Circle courier now lies in a natural death pose.

## What's new in 0.13.0 (A Tale of Vael)
The game now follows Killian's setting, the Kingdom of Vael (see [docs/LORE.md](docs/LORE.md)).
Nothing was removed: places and people were renamed and given a place in the story.
- **The Western Reach, 1328.** Hearthvale is a Vey holding on the border of the Kingdom of Vael.
  The skippable intro now tells the founding of Vael, the Seck War and Eira Vey, the Fracture and
  the failing seals. The title reads *Hearthsiege - A Tale of Vael*.
- **Lady Ilse Vey** (formerly Elder Maren) heads the Vey family and gives the main quest.
  Captain Hale is a Ninth Legion veteran, **Stoneford** (formerly Saltmere) is a Meister port with
  Factor Ysolde, **Fort Varn** is a ruined Legion outpost, and the dark elves are **Seck thralls and
  spell-weavers** under **Malyth the Seck-Touched**.
- **Act I - The Fraying Seals**, a 7-step main quest. You'll find sheep gone missing, Seck-tainted
  wolves and a bear with a violet glow, a dead Circle courier and his letter, Seck thralls in
  Greyholm Catacombs, a binding shard that opens the Underhalls, and Malyth. It ends at Lady Vey's
  hall with the hook for Act II (the shard must go to Greyhaven). The tracker shows the current
  step, and a violet light marks where to go.
- **Four companions:** Bryn (a farmer's son) and Elara Thorne (an expelled Circle apprentice) as
  before, plus **Garran Tull** (a retired Legion scout with a crossbow, by the north gate) and
  **Snikket** (a treaty-goblin trader with daggers, by Tobin's stall). Talk to them to recruit them.
  Companions now chat now and then when nothing is attacking you.
- **15 lore books, letters and inscriptions** around the Reach, at Fort Varn, Stoneford, the goblin
  village, the cemetery, the crypt and the troll hills. Each one you read goes into the
  **Codex** at the top of the Journal (J). Signposts at the gates point to Ironhold, Greyhaven and
  the Hollow Peaks, Envoy Sera Ashdown of the Circle waits in the village, and sleeping at night
  brings dreams of a cold voice under the mountain.
- **Older saves** get Act I automatically. Steps you've already done (for example if you've
  cleared Greyholm or killed Malyth) are ticked off.

## What's new in 0.12.0 (the game updates itself)
- **Unzip once, then the game updates itself.** On the main menu Hearthsiege quietly asks GitHub
  for the newest release. If there is one, an **Update to vX.Y.Z** button appears: it shows the
  release notes and **Update now** downloads the new version, closes the game, swaps the files and
  starts the new version. No more folders per version.
- The game is now `Hearthsiege.exe` plus `Hearthsiege.pck` (keep them together in one folder).
- The version you replaced stays in the game folder under `old_versions\vX.Y.Z\` (the newest 5) -
  run the Hearthsiege.exe in there to go back.
- **Your saves live in `%APPDATA%\Godot\app_userdata\Hearthsiege`**, not in the game folder, so
  updating never touches them. They are also backed up automatically to `backups\` there before
  every update, on the first start of a new version and before a restore (newest 10 kept).
- Main menu > **Backups** lists them; **Restore** puts one back (your current saves are backed up
  first). **Back up now** and **Open saves folder** are there too.
- The version shows on the main menu.

## What's new in 0.11.0 (co-op)
- **Play together, 2-4 players.** Main menu > **Co-op (Host / Join)**. Type your name, then:
  - **Host my saved game** (or **Host a new world**): you play as normal and up to 3 friends can join.
    The host's computer runs the world: creatures, loot, quests, raids and the save file.
  - **Join**: type the host's IP address and port (default **7777**).
- Everyone brings **their own hero**. A joining player's skills, pack, gear and gold are saved on
  their own computer (`character.json` next to the saves) and come along to any host's world.
- In sync: everyone sees each other move, fight and fall; you fight the same creatures and
  see their wounds and deaths; drops go to **whoever picks them up first**; kill XP is shared with
  everyone within 40 m; the host's companions fight with the group; the host's home and homesites
  update for everyone as they build; press **Enter** to chat.
- Not synced yet (host-only for now): going inside crypts/caves/houses, the voyage to Skerrow Isle,
  building by joining players, the quest log (kills by friends still count toward the host's quests), boss health bars
  on joining players, friendly NPCs (each player sees their own villagers), chests (each player
  opens their own copy).

### Hosting, joining and Tailscale
- **Same house / LAN:** the host reads "Your address: 192.168.x.x" in the top-left after hosting;
  friends join that address. Allow Hearthsiege through the Windows firewall when asked.
- **Over the internet without port forwarding - use [Tailscale](https://tailscale.com) (free):**
  1. Everyone installs Tailscale and signs in. The host invites friends to their tailnet
     (admin console > Users > Invite, or share the host's machine with each friend).
  2. The host opens the Tailscale icon and copies their **100.x.y.z** address.
  3. The host chooses Co-op > Host; friends choose Co-op > Join and type that 100.x.y.z address
     and port 7777.
- **Or port forwarding:** forward UDP port 7777 on the host's router to the host's PC and give
  friends your public IP.
- Everyone must run the same version of Hearthsiege.

## What's new in 0.10.1 (fixes)

- Skerrow Isle has green trees, the minimap shows the isle and the sea, Blackwake's health bar hides when he gives up the chase, and the Gull is always moored at the isle's jetty.
- Model licences checked: the kraken, pirate and zombie are CC0 (sources in CREDITS.txt).
- The automated tests are repeatable (fixed seeds, no companion interference).

## What's new in 0.10.0 (the coast and the Grey Sea)

- **The coast:** the vale now ends in a beach and open sea in the east. The **Saltrun** river runs from the hills to the sea, with timber bridges where roads cross it. Nobody swims: deep water stops you at the edge.
- **Stoneford:** a port town on the coast (a safe zone) with a pier, a harbormaster, a fishwife's stall, a tavern and Captain Marrow's sloop, the *Gull*.
- **Rowboats:** Corwin the ferryman rows you between Stoneford, Reedford Landing on the river and Wreckers' Cove (10 gold). You watch the ride, and Esc skips it.
- **Pirates:** cutlass pirates and crossbow gunners hold **Wreckers' Cove** (*Wreckers' Cove*, from Factor Ysolde).
- **The Drowned Ones:** pale, weed-green dead that walk the Saltshore at night only, including hulking Drowned Brutes (*The Drowned Tide*, from Nella).
- **Ship passage:** Captain Marrow sails you to **Skerrow Isle** for 40 gold. You stand on deck as the Gull crosses the Grey Sea.
- **The giant squid:** on the first crossing, **The Thing Below** rises beside the ship. It strikes across the deck, slams its arms down on the party and sends Drowned Ones over the rail. Kill it, gather its spoils from the deck and take the helm to sail on (*The Thing Below*).
- **Skerrow Isle:** a wooded island with a jetty, Blackwake's pirate camp, a wreck haunted by the Drowned, chests, and **Captain Blackwake** with his hoard on the island's crown. He carries Stoneford's strongbox. Bring it back to Ysolde (*Blackwake's Hoard*, legendary reward). From the isle's jetty, the Gull takes you home.
- **New loot:** pearls (a gem that sells well).

## What's new in 0.9.0 (monster visuals)

- **Detailed monsters:** the blocky low-poly monsters are gone.
  - Goblins, hill trolls, werewolves and every skeleton (including the Bone Warden) are detailed, textured models. They share the humans' animation set, so they walk, swing, flinch and fall like people do, and they hold their weapons and shields.
  - Grey wolves are a realistic wolf that trots, gallops and bites.
  - **Emberwing the Drake** is a detailed red dragon. It beats its wings, rears back and strikes, and it takes to the air while it moves.
  - Giant spiders and the Broodmother keep their model but wear bristly, mottled chitin with glowing markings instead of flat grey.
- **Matte skin:** monster skin no longer reflects the sky like metal.
- **Credits:** the new models are Grab3D CC0 models, credited in CREDITS.txt.

## What's new in 0.8.1 (hidden depths)

- **The Underhalls:** once Hessa has her locket back, the barred stairway in the catacombs' hidden room opens onto a dark level full of dark elves.
  - Dark elf blades fight up close, and sorceresses throw shadow bolts.
  - The boss is **Malyth the Shadow-Weaver**. She throws void orbs that burst, sets off shadow blasts around you and calls more blades.
  - This area's quest is *Darkness Under Greyholm*, from Old Hessa.
- **The turning stone:** a room in the Underhalls has three carved stones. Turn the right one and a hidden wall slides away.
- **Lair of the Broodmother:** stairs behind that hidden wall lead down to a cave of giant spiders.
  - Sticky webs on the floor slow you and your companions.
  - **The Broodmother** calls more spiders out of her egg sacs as she weakens.
  - This area's quest is *The Broodmother*, from Hunter Wren.
- **Loot:** each new area has its own chests and a legendary drop from its boss. Spiders drop silk for a new **Spidersilk Mantle** (crafting bench).
- **Climbing back up:** deep levels climb back up one level at a time. If you save down there, you load at the mausoleum door.
- **Fairer dungeon fights:** a fight in one room only pulls in monsters that are nearby. The boss at the far end no longer comes running from across the level.

## What's new in 0.8.0 (economy and loop)

- **Quest turn-ins:** Hessa's locket and Tobin's ledger are handed back to them in a turn-in dialog instead of finishing the moment you pick them up, so no quest item is left useless in your pack. Hessa pays in silver ingots, a sapphire and moonpetal, and tells you about stairs under Greyholm (the deep catacombs, coming in 0.8.1). Tobin pays in steel, an emerald and hardwood, and opens his back room.
- **Restocking containers:** looted chests, urns, crates, barrels, sarcophagi and bone piles refill after 2.5 to 6 in-game days. Each runs on its own clock, so a dungeon never refills all at once, and they only refill while you're out of sight.
- **Dismantling bench:** a new outdoor workshop piece (6 wood, 4 stone, 15 gold). It breaks crafted gear back down into about half of each ingredient, rounded down, and the main material always gives at least 1. Gold isn't returned.
- **Gold sinks:** traders pay less (28% of value instead of 40%). Tobin always sells iron ingots, leather, coal and bolts, and his back room adds steel and silver ingots, gems, greater potions and a good piece of gear. Captain Hale teaches swordplay and marksmanship, and Hessa teaches nature and battle magic once her locket is home. Each lesson gives half a level of XP for gold, one lesson per skill per day.

## What's new in 0.7.1 (fine-tuning)

- **Guards that fight:** Guard Aldric and Captain Hale charge raiders that come near the north gate, can be beaten down but never killed, and walk back to their posts afterwards.
- **Combat feel:** your blows jolt the camera slightly and knock enemies back a touch, and the screen edges flash red when you're hurt. Kills landed by your companions now give you more skill XP (35% instead of 20%).
- **Clearer target frame:** shows level, current/max health and a colour-coded Easy / Tough / Deadly tag compared with your level.
- **Sword stance:** people carrying a one-handed weapon idle in a sword stance instead of holding the blade out sideways at the hip.
- **Ogre knees** no longer poke through their trousers.

## What's new in 0.7.0 (a proper start, creatures that fight)

- **Story intro:** a new game (with *Play the story intro and tutorial* ticked) opens on slow camera flights over the vale, the goblin village and the crypt at dusk, with narration cards that set up who you are and why you came. Space or Esc skips it, a click moves to the next card.
- **A calm arrival:** you walk in along the north road on a quiet morning and Captain Hale meets you at the gate and sends you to Lady Ilse Vey. Nothing can hurt you until you take control.
- **A guided first day:** eleven short objectives that open one system at a time: talk to Ilse, find the well (moving and the camera), equip your sword and shield, drive off a goblin whelp by the south gate (a safe first fight), pick up its loot, gather wood and stone, claim your plot and build a floor, doorway and door, cook at the new campfire in the square, recruit Bryn the smith, take a bounty from the quest board, and report back. Elara waits near the farm and can join any time. Skip it from the pause menu or by telling Ilse you know your way around.
- **Objective tracker, waypoints and tips:** a panel above the quest list shows the current step and how far away it is, a golden beacon marks the spot in the world, an arrow at the screen edge points to it when it is off screen, and one-time tips explain each new system (low health, nightfall, levelling up...). Turn tips off in Settings or from the tip itself.
- **A gentle first day:** while the tutorial runs (or on day 1 if you skip it) there are no wandering war bands or raids, Captain Hale won't sound the horn, and within 260 m of Hearthvale the big creatures leave you alone unless attacked; wolves and goblins notice you later.
- **Every creature fights:** all 24 hostile types were audited with an automated probe (spawn each next to the hero and out of range, time the first hit). Archers and bandit archers now shoot, cultists, shamans and skeleton mages cast instead of punching at range; ogres, the giant, the bandit lord and Grub swing two-handed; the bear rears up and lunges; the dragon no longer freezes on a missing animation; raiders march into the square instead of milling at the gate; creatures no longer give up on prey standing near their den because the path detoured; creatures that can't get home settle where they are instead of walking in place. Deer and stags bolt in a straight line instead of dithering.
- The camera starts a little closer (people looked tiny).

## What's new in 0.6.0 (models)

- **Real-proportioned people:** the hero, Bryn, Elara, every villager and wanderer, bandits, cultists and the hill giant are now about 1.8 m tall, textured (PBR: normal and roughness maps) human models instead of the big-headed KayKit chibis. They are built from Quaternius's free (CC0) *Universal Base Characters* and *Modular Character Outfits - Fantasy* (peasant and ranger clothes in two colourways each, tinted per character, with 4 hairstyles and beards), and animated with the CC0 *Universal Animation Library* (idle, walk, jog, sword attack, punch, crossbow shot, spellcast, hits, death, pick-up, talking, sitting).
- **Your gear on the hero:** a helmet shows as the ranger hood, body armour as the pauldron and bracers, and bronze/iron/steel still show their metal.
- **Monsters that look like themselves:** orcs are green-skinned raiders with axes (Chieftain Grub too), ogres are huge grey-green brutes, lizardfolk are hooded green/teal fighters and shamans, the hill giant is a giant man - no more recoloured goblins and orcs.
- **Less plastic:** the remaining low-poly creatures (goblins, wolves, deer, trolls, werewolves, skeletons, the dragon) get matte, slightly muted materials; skeletons are bone-coloured.

## What's new in 0.5.0 (the world)

- **Landmarks with interiors:** Fort Varn, Greyholm Cemetery, Mossback Cave, an Abandoned Farmstead and the Widow's Cottage stand out in the vale, each with a door into its own interior (Fort Varn Keep, Greyholm Catacombs, the cave, the farmhouse cellar, the cottage). Going in or out fades through black; interiors have their own monsters, chests and lighting, and are shown on the map.
- **Secrets:** every interior hides a cracked wall - search it (click or **F**) and it slides away to a hidden room with loot. A hidden grove with a shrine (pray once a day for a full heal and a blessing) appears on the map only once you find it.
- **Quests:** *Lost in the Fen* (rescue Marta's daughter Tamsin from the lizardmen in Mossback Cave - she then lives in Hearthvale), *The Widow's Locket* (lost item, catacombs), *Tobin's Ledger* (lost item, farmstead cellar), *The Bandit Lord* (storm Fort Varn Keep) and the repeatable *Hold the Line*.
- **Village raids:** every few days (or when Captain Hale warns you) a war band of goblins, skeletons, orcs or lizardmen marches on Hearthvale's gate. Raiders ignore the safe zone; the guards fight with you.
- **Wandering encounters:** on the roads you may meet a travelling merchant, a healer, a lost child (bring them home for a reward) or a pilgrim - or bandits, a cultist band and its leader, an ogre warband, a giant, and (rarely, from day 3 and level 5) a dragon.
- **More people:** Marta, Old Hessa, Captain Hale, Farmer Oswin, Brother Aldo and Pip in Hearthvale, plus Tamsin once rescued.
- **Party window (P):** for each follower, equip weapon, crossbow, shield, helmet and armour from your pack, give them up to four items (they drink their own healing potions when hurt), and set their **stance** (Aggressive, Defensive, Follow, Hold position) and **style** (Melee or Ranged). **T** now also cycles to Hold.

## What's new in 0.4.0 (crafting and building)

- **Mining and ore:** ore veins across the vale hold copper, tin and coal (near Hearthvale), iron (further out), silver (beside the bear cave, troll camp and crypt) and gem veins (ruby, sapphire, emerald) deep in the wilds. Iron needs a bronze pickaxe; silver and gems an iron one. Worked-out veins regrow. Ordinary rocks sometimes give coal or ore too.
- **Smelter and Forge & Anvil** (Build > Outdoors): smelt copper, bronze (copper + tin), iron, steel (iron + coal), silver and charcoal; forge bronze, iron, steel and silver weapons, helms, cuirass, chainmail, plate, an iron-bound shield, silver jewellery, and tools. Metal gear shows its metal on the hero.
- **Metal tools:** bronze/iron/steel pickaxes and hatchets mine and chop faster for more yield; the **Iron Shovel** stakes **Homesites**.
- **Build in more places:** outdoor pieces (smelter, forge, campfire, garden, the new torch post) go anywhere within 24 m of a home, and a Homesite Stake clears trees and rocks and levels a 20 × 20 m plot anywhere in the wilds (up to 4) for a new home. Homesites are saved, shown on the map, and their beds and chests are yours.
- **Lights you carry:** craft a Torch (bench), a Lantern (forge) or an Everglow Orb (alchemy); click it in your pack or press **L** to carry it lit. The torch shows in your off hand.
- **More recipes:** meat pie, apple pie, roast vegetables, pumpkin soup and a miner's breakfast; Stoneskin Draught, Elixir of Might, Quicksilver Tonic and Troll-blood Tonic.

## What's new in 0.3.1 (bug fixes)

- **Loot is always reachable:** drops land on the nearest walkable ground (never on top of rocks, the bear-cave hill or walls), you can pick loot up from further away (3 m), and if the hero can't get any closer to something they reach a little further instead of getting stuck.
- **No more climbing dens:** the bear-cave hill has a steep collider and creatures can't step or hop up onto rocks and den geometry.
- **Readable quest board:** its own fixed-size window with one card per bounty (title, task, reward, progress) and a Take button.
- **Map labels don't overlap:** place names are laid out so they never cover each other.
- **Big night fights are clearer:** when several enemies close in after dark, a "battle light" lifts the ambient light, widens the hero's glow and thins the night fog.

## What's new in 0.3.0

- **Crypt you can see:** torch-lit fill light in every room, and walls or pillars between the camera and your party fade out (a dithered cutaway) instead of hiding the fight.
- **Readable nights:** brighter moonlight and night ambience, softer moon shadows, and a faint lantern glow around the hero after dark and underground. Werewolf fights at Moonfell are readable now.
- **Quest board** in Hearthvale's square: six bounties (Wolf Cull, Goblin Bounty, Fresh Venison, Herbalist's Order, Troll Trouble, Cleanse the Crypt). They pay gold and skill XP as soon as the job is done and can be taken again.
- **Compass and map markers:** a compass strip at the top of the screen and icons for Hearthvale, your plot, the goblin village, wolf dens, the bear cave, the troll camp, the crypt and Moonfell on the minimap (pinned to its rim when off-screen) and the full map (**M**).
- **More to build:** single bed (also sets your respawn point), couch, stool, side and dining tables, open shelves, oval rug, wall torches and candles you can light or snuff, a painting, books, a keg and crates. The build bar has new **Decor** and **Outdoors** tabs (the garden bed and campfire were missing from the build bar in 0.2).
- **Old saves:** v0.1 saves are tested and load properly: your house and furniture move onto the new plot and your bed respawn points at your bed.
- **Smaller download:** model textures are compressed and capped at 1024 px, and unused assets were removed.

## What was new in 0.2.0

- **Seeded random world**, about 800 m across (v0.1 was ~240 m): forests, meadows, hills, lakes, roads and points of interest. Pick or type a seed on the New Game screen; the seed is saved with the game.
- **Safe starting village.** Goblins live in their own walled village, wolves in dens in the woods. Hostiles keep to their territory and never enter Hearthvale.
- **New dangers:** bears, trolls (they regenerate unless you hit them with fire), werewolves at Moonfell Hollow at night (harmless hermits by day). Monsters respawn after a while; bosses don't.
- **Crypt:** real stairs down and back up, an exit portal after the boss, 27 lootable urns, sarcophagi, bone piles and chests (more out in the world). **Unstuck** button in the pause menu.
- **Jump** with **Space**, automatic step-up onto foundations, wooden steps at every outside door, so back doors work.
- **Woodcutting and Mining skills**: higher skill gives more wood and stone per swing.
- **Hunting:** deer, stags and birds (plus wolves and bears) drop meat, leather, bone and feathers for crafting.
- **Foraging, gardens, alchemy:** herbs, berries, mushrooms, moonpetal, carrots, turnips, pumpkins, wheat and apples. Plant seeds in a Garden Bed. Brew potions at the crafting bench (Alchemy tab).
- **Cooking** at your fireplace or a campfire: roasts, soups, stews, tarts and a hunter's feast that give health, mana and regeneration buffs shown on the HUD.

![The crypt, now lit, with walls cut away so the party stays in view](docs/16_crypt_containers.png)

| Night at Moonfell | Map of the Vale |
|---|---|
| ![Night at Moonfell Hollow](docs/08_werewolves_night.png) | ![Map of the Vale with markers](docs/04_generated_map.png) |

## Features

- **Party combat**: you plus Bryn (axe & shield tank) and Elara (mage who heals and throws fireballs). Formations (Wedge / Line / Column) and stances (Aggressive / Defensive / Passive).
- **Use-based skills**: no classes. Melee, Ranged, Combat Magic and Nature Magic improve as you use them.
- **Loot & gear**: rarity-coloured drops, 6 equipment slots, shops, a crafting bench.
- **Quest chain**: clear the goblin camp (Chieftain Grub), build a home, then descend into Hollowmere Crypt for the Bone Warden boss.
- **Home building**: walls, windows, doors, floors, roofs, stairs and an upper floor, with live validity checking. Furniture includes a bed (sleep until morning, sets respawn), a storage chest (24 slots), fireplace, crafting bench and decorations.
- Day/night cycle, minimap + world map, save/load, settings with graphics presets, music and sound effects.

Still a small game: one region, one dungeon, one boss.

## Download and play (Windows)

1. Go to the [**Releases**](../../releases/latest) page and download `Hearthsiege-win64.zip`.
2. Unzip it and run `Hearthsiege.exe` (one file, game data embedded). Needs Windows 10/11 64-bit and a Vulkan-capable GPU. If it runs slowly, pick **Low** in Settings.
3. Windows **SmartScreen** will likely warn ("Windows protected your PC") because the exe isn't code-signed. Click **More info → Run anyway**.

Saves and settings live in `%APPDATA%\Godot\app_userdata\Hearthsiege\`.

## Controls

| Action | Keys |
|---|---|
| Move | Left-click ground (hold to keep walking) or **W A S D** |
| Jump | **Space** |
| Attack | Left-click an enemy |
| Interact (talk, pick up, open, chop, mine) | Left-click it, or **F** for the nearest thing |
| Cast selected spell | Right-click (at the cursor) |
| Abilities / potions | **1** Power Strike, **2** Volley (needs a crossbow), **3** Fireball, **4** Healing Light, **5** health potion, **6** mana potion |
| Show all loot names | **Alt** |
| Camera | **Q / E** or middle-mouse drag to orbit, mouse wheel to zoom |
| Party | **G** cycle formation, **T** cycle stance |
| Quest board | Click the board by the well in Hearthvale to take bounties |
| Windows | **I** / **Tab** inventory, **K** character, **J** quests, **M** map (wheel to zoom, drag to pan), **Esc** pause (has **Unstuck**) |
| Cook | Click your fireplace or a campfire (**Shift**-click to light or put out the fire) |
| Save / load | **F5** quick save, **F9** quick load (autosave every 3 min and when you sleep) |
| Build mode | **B** toggle; left-click place; right-click or **X** remove (full refund); **R** rotate; **PgUp/PgDn** upper/ground floor; **1-8** pick piece. Garden Bed and Campfire go on open ground on your plot |

Getting started: New Game → pick a seed (or keep the random one) → talk to Lady Ilse Vey (the "!" by the big house) for your quests. Build on the gold-outlined plot east of the village square. Wood comes from clicking trees, stone from big rocks, or buy both from Tobin the Trader. Hunter Wren tells you where the game is.

## Editing the game

1. Install **[Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/)** (the standard build, not .NET).
2. Clone the repo:
   ```bash
   git clone https://github.com/Killian-clendenen/hearthsiege.git
   ```
3. Open Godot → **Import** → select `game/project.godot`. The first open imports all assets, which takes a few minutes; later opens are fast.
4. Press **F5** (Run). The main scene is `game/main.tscn`.

### Project layout

```
game/
  project.godot, main.tscn, export_presets.cfg
  scripts/   all gameplay code (world.gd builds the world; build.gd is home building;
             ui.gd + ui_widgets.gd are the HUD and windows; actor.gd/hero.gd are characters)
  assets/    models, textures, audio, fonts (CC0 except one CC-BY model, see CREDITS.txt)
  tests/     automated gameplay tests (excluded from exports)
  probe/     dev-only script checkers (excluded from exports)
scripts/     test.sh, export_windows.sh
docs/        README screenshots
```

### Run the automated tests

Co-op loopback test (a host and a client Godot talking over 127.0.0.1): `GODOT=/path/to/godot bash scripts/net_test.sh`.


The tests run the game headless with `--test`. Use the helper (set `GODOT` to your Godot 4.7.2 binary, or have `godot` on your PATH):

```bash
GODOT=/path/to/Godot_v4.7.2-stable ./scripts/test.sh
```

It prints `== RESULT: N passed, 0 failed ==` when everything is fine. Other useful flags (after `--`): `--soak` (tours every point of interest, fights and reports frame times), `--seed=N`, `--play` (skip the title), `--gfx=N` (graphics preset), `--fps`.

### Export to Windows

1. In Godot: **Editor → Manage Export Templates → Download and Install** (4.7.2).
2. **Project → Export…**, choose the preset **"Windows Desktop"** (already configured: single exe with the data embedded, excludes `tests/` and `probe/`), then **Export Project**. Or from the command line:
   ```bash
   GODOT=/path/to/Godot ./scripts/export_windows.sh   # -> export-win/Hearthsiege.exe
   ```
3. To publish: zip `Hearthsiege.exe` with `README.txt` and `CREDITS.txt` and attach it to a new GitHub Release.

## Contributing (for family and friends)

Easiest path, working on `main` directly:

```bash
git pull                      # get the latest
# ...edit in Godot / your editor...
git add -A
git commit -m "Describe what you changed"
git push
```

Safer path, using a branch so `main` always stays working:

```bash
git checkout -b my-change
git add -A && git commit -m "Describe what you changed"
git push -u origin my-change
# then open a Pull Request on GitHub, or merge it locally:  git checkout main && git merge my-change && git push
```

Tips: run `scripts/test.sh` before pushing; don't commit `game/.godot/` (it's ignored; Godot regenerates it).
All assets are CC0 or open licensed (the bear model is CC-BY 3.0); see [CREDITS.txt](CREDITS.txt).
