extends Node
## Global game state: settings, the player's items/skills/resources, quests, item generation and
## save/load. The 3D world registers itself here as `world` while a game is running.

signal inventory_changed
signal equipment_changed
signal stats_changed
signal resources_changed
signal quest_changed
signal notify(text: String, color: Color)
signal skill_level_up(skill: String, level: int)
signal graphics_changed

const VERSION := "0.19.2"
const SAVE_PATH := "user://hearthsiege_save.json"
const SETTINGS_PATH := "user://settings.cfg"
## v0.14: the pack grows with backpack upgrades (40/48/56/64 slots); INV_SIZE is the current size.
const BAG_SIZES := [40, 48, 56, 64]
const BAG_NAMES := ["Traveller's Pack", "Leather Backpack", "Reinforced Backpack", "Silk-lined Rucksack"]
const MAX_INV := 64
const BELT_SIZE := 4
const DEFAULT_HOTBAR := ["power_strike", "volley", "fireball", "heal", "potion_health", "potion_mana", "", ""]
var INV_SIZE := 40
var bag_tier := 0
var belt: Array = [null, null, null, null]   ## tools and lights: they work from here and keep the pack free
var hotbar: Array = DEFAULT_HOTBAR.duplicate()   ## ability ids or item base ids
const CHEST_SIZE := 24

var test_mode := false
var shot_mode := false
var shot_dir := ""
var save_path := SAVE_PATH
var settings_path := SETTINGS_PATH

# ---------------------------------------------------------------- settings
var graphics := 1            # 0 Low, 1 Medium, 2 High
var master_volume := 0.8
var music_volume := 0.55
var sfx_volume := 0.9
var fullscreen := false
var damage_numbers := true
var edge_scroll := false
var hints_enabled := true     ## v0.7: contextual tip pop-ups

# ---------------------------------------------------------------- run state
var world: Node = null
var gold := 60
var wood := 12
var stone := 6
var inventory: Array = []
var equipment := {"weapon": null, "shield": null, "helmet": null, "armor": null, "amulet": null, "ring": null, "gloves": null, "boots": null}
var skills := {
	"melee": {"lvl": 1, "xp": 0.0},
	"ranged": {"lvl": 1, "xp": 0.0},
	"combat_magic": {"lvl": 1, "xp": 0.0},
	"nature_magic": {"lvl": 1, "xp": 0.0},
	"woodcutting": {"lvl": 1, "xp": 0.0},
	"mining": {"lvl": 1, "xp": 0.0},
	"thievery": {"lvl": 1, "xp": 0.0},   # v0.18: spotting and disarming traps, picking locks
}
const COMBAT_SKILLS := ["melee", "ranged", "combat_magic", "nature_magic"]
var world_seed := 1
var play_time := 0.0         # seconds of play, drives buffs, respawns and regrowth
var buffs := {}              # id -> {name, until, mods, color}
var quests := {}
var flags := {}
var time_of_day := 8.0
var day := 1
var respawn_point := Vector3.ZERO
var has_bed_respawn := false
var kills := 0
var rng := RandomNumberGenerator.new()

const SKILL_NAMES := {"melee": "Melee", "ranged": "Ranged", "combat_magic": "Combat Magic", "nature_magic": "Nature Magic", "woodcutting": "Woodcutting", "mining": "Mining", "thievery": "Perception & Thievery"}
const RARITY_NAMES := ["Common", "Magic", "Rare", "Legendary"]
const RARITY_COLORS := [Color(0.92, 0.9, 0.86), Color(0.45, 0.65, 1.0), Color(1.0, 0.84, 0.3), Color(1.0, 0.52, 0.12)]

## Base item types. kind: melee / ranged / magic for weapons.
const BASES := {
	"sword": {"name": "Sword", "slot": "weapon", "kind": "melee", "model": "sword_1handed", "dmg": [6, 10], "speed": 1.0, "value": 24},
	"axe": {"name": "Hand Axe", "slot": "weapon", "kind": "melee", "model": "axe_1handed", "dmg": [7, 12], "speed": 0.9, "value": 26},
	"dagger": {"name": "Dagger", "slot": "weapon", "kind": "melee", "model": "dagger", "dmg": [4, 7], "speed": 1.45, "value": 18},
	"greatsword": {"name": "Greatsword", "slot": "weapon", "kind": "melee", "model": "sword_2handed", "dmg": [13, 21], "speed": 0.72, "two_handed": true, "value": 60, "req": {"melee": 3}},
	"greataxe": {"name": "Great Axe", "slot": "weapon", "kind": "melee", "model": "axe_2handed", "dmg": [15, 24], "speed": 0.66, "two_handed": true, "value": 70, "req": {"melee": 4}},
	"crossbow": {"name": "Crossbow", "slot": "weapon", "kind": "ranged", "model": "crossbow_1handed", "dmg": [6, 10], "speed": 0.95, "value": 30},
	"heavy_crossbow": {"name": "Heavy Crossbow", "slot": "weapon", "kind": "ranged", "model": "crossbow_2handed", "dmg": [11, 18], "speed": 0.62, "two_handed": true, "value": 64, "req": {"ranged": 3}},
	"staff": {"name": "Staff", "slot": "weapon", "kind": "magic", "model": "staff", "dmg": [6, 10], "speed": 0.85, "two_handed": true, "value": 40, "mods": {"mana": 15}},
	"wand": {"name": "Wand", "slot": "weapon", "kind": "magic", "model": "wand", "dmg": [4, 7], "speed": 1.2, "value": 32},
	"round_shield": {"name": "Round Shield", "slot": "shield", "model": "shield_round", "armor": 4, "value": 18},
	"badge_shield": {"name": "Heater Shield", "slot": "shield", "model": "shield_badge", "armor": 6, "value": 30},
	"tower_shield": {"name": "Tower Shield", "slot": "shield", "model": "shield_square", "armor": 9, "value": 46, "req": {"melee": 3}},
	"spike_shield": {"name": "Spiked Shield", "slot": "shield", "model": "shield_spikes", "armor": 11, "value": 58, "req": {"melee": 4}},
	"helm": {"name": "Iron Helm", "slot": "helmet", "armor": 4, "value": 22, "visual": "helmet"},
	"leather": {"name": "Leather Jerkin", "slot": "armor", "armor": 5, "value": 22},
	"mail": {"name": "Knight's Mail & Cloak", "slot": "armor", "armor": 10, "value": 48, "visual": "cape", "req": {"melee": 2}},
	"amulet": {"name": "Amulet", "slot": "amulet", "value": 35},
	"ring": {"name": "Ring", "slot": "ring", "value": 30},
	# ---- v0.18: hands and feet (Dad: "gloves (and Boots!)")
	"leather_gloves": {"name": "Leather Gloves", "slot": "gloves", "armor": 1, "value": 14},
	"thief_gloves": {"name": "Thief's Gloves", "slot": "gloves", "armor": 1, "value": 40, "mods": {"skill_thievery": 1}},
	"iron_gauntlets": {"name": "Iron Gauntlets", "slot": "gloves", "armor": 3, "value": 34, "req": {"melee": 2}},
	"steel_gauntlets": {"name": "Steel Gauntlets", "slot": "gloves", "armor": 5, "value": 70, "req": {"melee": 4}},
	"leather_boots": {"name": "Leather Boots", "slot": "boots", "armor": 1, "value": 14},
	"travel_boots": {"name": "Traveller's Boots", "slot": "boots", "armor": 1, "value": 40, "mods": {"move_pct": 6}},
	"iron_boots": {"name": "Iron-shod Boots", "slot": "boots", "armor": 3, "value": 34, "req": {"melee": 2}},
	"steel_greaves": {"name": "Steel Greaves", "slot": "boots", "armor": 5, "value": 70, "req": {"melee": 4}},
	"antidote": {"name": "Antidote", "slot": "", "consumable": true, "stackable": true, "cure_poison": true, "heal": 10, "value": 10},
	"potion_health": {"name": "Health Potion", "slot": "", "consumable": true, "stackable": true, "heal": 70, "value": 12},
	"potion_mana": {"name": "Mana Potion", "slot": "", "consumable": true, "stackable": true, "mana": 60, "value": 12},
	"potion_greater": {"name": "Greater Health Potion", "slot": "", "consumable": true, "stackable": true, "heal": 150, "value": 30},
	"potion_mending": {"name": "Draught of Mending", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 20, "buff": ["mending", "Mending", 40, {"hp_regen": 6.0}], "value": 26},
	"potion_clarity": {"name": "Moonpetal Elixir", "slot": "", "consumable": true, "stackable": true, "mana": 90, "buff": ["clarity", "Clarity", 120, {"mana_regen": 3.0}], "value": 34},
	# crafted gear and tools
	"hunter_leathers": {"name": "Hunter's Leathers", "slot": "armor", "armor": 7, "value": 40, "mods": {"hp": 15}},
	"bone_helm": {"name": "Bone Helm", "slot": "helmet", "armor": 5, "value": 30, "mods": {"armor": 1}},
	"bone_hatchet": {"name": "Bone Hatchet", "slot": "", "tool": "woodcutting", "value": 20, "material": true},
	"bone_pick": {"name": "Bone Pick", "slot": "", "tool": "mining", "value": 20, "material": true},
	"bolts": {"name": "Fletched Bolts", "slot": "", "stackable": true, "ammo": true, "value": 1},
	# crafting materials
	"raw_meat": {"name": "Raw Meat", "slot": "", "stackable": true, "material": true, "value": 3},
	"hide": {"name": "Leather", "slot": "", "stackable": true, "material": true, "value": 6},
	"bone": {"name": "Bone", "slot": "", "stackable": true, "material": true, "value": 3},
	"feather": {"name": "Feather", "slot": "", "stackable": true, "material": true, "value": 2},
	"herb": {"name": "Healing Herb", "slot": "", "stackable": true, "material": true, "value": 4},
	"moonpetal": {"name": "Moonpetal", "slot": "", "stackable": true, "material": true, "value": 7},
	"mushroom": {"name": "Forest Mushroom", "slot": "", "stackable": true, "material": true, "value": 3},
	"berries": {"name": "Wild Berries", "slot": "", "stackable": true, "consumable": true, "food": true, "heal": 6, "material": true, "value": 2},
	"apple": {"name": "Apple", "slot": "", "stackable": true, "consumable": true, "food": true, "heal": 10, "material": true, "value": 2},
	"carrot": {"name": "Carrot", "slot": "", "stackable": true, "material": true, "value": 2},
	"turnip": {"name": "Turnip", "slot": "", "stackable": true, "material": true, "value": 2},
	"pumpkin": {"name": "Pumpkin", "slot": "", "stackable": true, "material": true, "value": 4},
	"wheat": {"name": "Wheat", "slot": "", "stackable": true, "material": true, "value": 2},
	"hardwood": {"name": "Hardwood", "slot": "", "stackable": true, "material": true, "value": 9},
	"gem": {"name": "Rough Gem", "slot": "", "stackable": true, "material": true, "value": 40},
	"seeds": {"name": "Seed Pouch", "slot": "", "stackable": true, "material": true, "value": 1},
	# cooked food (eat for a timed buff)
	"roast_meat": {"name": "Roast Meat", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 30, "buff": ["well_fed", "Well Fed", 180, {"hp_regen": 2.5}], "value": 8},
	"hearty_stew": {"name": "Hearty Stew", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 45, "buff": ["hearty", "Hearty", 300, {"max_hp": 40.0, "hp_regen": 1.0}], "value": 16},
	"berry_tart": {"name": "Berry Tart", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 15, "buff": ["inspired", "Inspired", 300, {"xp_pct": 15.0}], "value": 14},
	"herbal_tea": {"name": "Herbal Tea", "slot": "", "consumable": true, "stackable": true, "food": true, "mana": 30, "buff": ["focused", "Focused", 240, {"mana_regen": 3.0}], "value": 10},
	"mushroom_soup": {"name": "Mushroom Soup", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 20, "mana": 20, "buff": ["earthy", "Earthy", 240, {"max_mana": 30.0, "mana_regen": 1.5}], "value": 12},
	"hunters_feast": {"name": "Hunter's Feast", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 80, "buff": ["feast", "Feasted", 420, {"max_hp": 60.0, "hp_regen": 3.0, "xp_pct": 10.0}], "value": 40},
	# ---- v0.4: more meals
	"meat_pie": {"name": "Meat Pie", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 50, "buff": ["pie", "Pie-full", 360, {"max_hp": 30.0, "armor": 3.0}], "value": 20},
	"apple_pie": {"name": "Apple Pie", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 25, "buff": ["sweet", "Sweet Tooth", 300, {"xp_pct": 20.0, "mana_regen": 1.0}], "value": 18},
	"roast_veg": {"name": "Roast Vegetables", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 35, "buff": ["hale", "Hale", 300, {"hp_regen": 2.0, "max_mana": 20.0}], "value": 12},
	"pumpkin_soup": {"name": "Pumpkin Soup", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 30, "mana": 30, "buff": ["warm", "Warmed", 300, {"hp_regen": 1.5, "mana_regen": 1.5}], "value": 14},
	"miners_breakfast": {"name": "Miner's Breakfast", "slot": "", "consumable": true, "stackable": true, "food": true, "heal": 40, "buff": ["miner", "Hearty Miner", 420, {"max_hp": 25.0, "xp_pct": 10.0, "armor": 2.0}], "value": 22},
	# ---- v0.4: more alchemy
	"potion_stoneskin": {"name": "Stoneskin Draught", "slot": "", "consumable": true, "stackable": true, "buff": ["stoneskin", "Stoneskin", 150, {"armor": 10.0}], "value": 30},
	"potion_might": {"name": "Elixir of Might", "slot": "", "consumable": true, "stackable": true, "buff": ["might", "Might", 120, {"dmg_pct": 25.0}], "value": 45},
	"potion_swift": {"name": "Quicksilver Tonic", "slot": "", "consumable": true, "stackable": true, "buff": ["swift", "Swift", 120, {"speed_pct": 20.0}], "value": 40},
	"potion_regen": {"name": "Troll-blood Tonic", "slot": "", "consumable": true, "stackable": true, "heal": 40, "buff": ["trollblood", "Troll Blood", 60, {"hp_regen": 10.0}], "value": 38},
	# ---- v0.4: ores, fuel, gems and ingots
	"copper_ore": {"name": "Copper Ore", "slot": "", "stackable": true, "material": true, "value": 4, "ore": Color(0.85, 0.45, 0.2)},
	"tin_ore": {"name": "Tin Ore", "slot": "", "stackable": true, "material": true, "value": 4, "ore": Color(0.78, 0.8, 0.82)},
	"iron_ore": {"name": "Iron Ore", "slot": "", "stackable": true, "material": true, "value": 7, "ore": Color(0.55, 0.32, 0.25)},
	"silver_ore": {"name": "Silver Ore", "slot": "", "stackable": true, "material": true, "value": 14, "ore": Color(0.9, 0.92, 0.98)},
	"coal": {"name": "Coal", "slot": "", "stackable": true, "material": true, "value": 3, "ore": Color(0.08, 0.08, 0.09)},
	"ruby": {"name": "Ruby", "slot": "", "stackable": true, "material": true, "value": 60, "gem": Color(0.9, 0.1, 0.2)},
	"sapphire": {"name": "Sapphire", "slot": "", "stackable": true, "material": true, "value": 60, "gem": Color(0.15, 0.3, 0.95)},
	"emerald": {"name": "Emerald", "slot": "", "stackable": true, "material": true, "value": 60, "gem": Color(0.1, 0.8, 0.35)},
	"copper_ingot": {"name": "Copper Ingot", "slot": "", "stackable": true, "material": true, "value": 10, "ingot": Color(0.85, 0.45, 0.22)},
	"bronze_ingot": {"name": "Bronze Ingot", "slot": "", "stackable": true, "material": true, "value": 12, "ingot": Color(0.75, 0.55, 0.25)},
	"iron_ingot": {"name": "Iron Ingot", "slot": "", "stackable": true, "material": true, "value": 18, "ingot": Color(0.5, 0.5, 0.52)},
	"steel_ingot": {"name": "Steel Ingot", "slot": "", "stackable": true, "material": true, "value": 30, "ingot": Color(0.72, 0.76, 0.82)},
	"silver_ingot": {"name": "Silver Ingot", "slot": "", "stackable": true, "material": true, "value": 34, "ingot": Color(0.92, 0.93, 0.97)},
	# ---- v0.4: metal weapons and armour (bronze < iron < steel; silver for the undead)
	"bronze_sword": {"name": "Bronze Sword", "slot": "weapon", "kind": "melee", "model": "sword_1handed", "dmg": [8, 13], "speed": 1.0, "value": 40, "tint": Color(0.8, 0.55, 0.25)},
	"iron_sword": {"name": "Iron Sword", "slot": "weapon", "kind": "melee", "model": "sword_1handed", "dmg": [10, 16], "speed": 1.0, "value": 60, "tint": Color(0.55, 0.56, 0.6), "req": {"melee": 2}},
	"iron_waraxe": {"name": "Iron War Axe", "slot": "weapon", "kind": "melee", "model": "axe_1handed", "dmg": [12, 19], "speed": 0.9, "value": 66, "tint": Color(0.55, 0.56, 0.6), "req": {"melee": 2}},
	"steel_sword": {"name": "Steel Longsword", "slot": "weapon", "kind": "melee", "model": "sword_1handed", "dmg": [14, 21], "speed": 1.0, "value": 95, "tint": Color(0.82, 0.86, 0.92), "req": {"melee": 3}},
	"steel_greatsword": {"name": "Steel Greatsword", "slot": "weapon", "kind": "melee", "model": "sword_2handed", "dmg": [22, 33], "speed": 0.72, "two_handed": true, "value": 140, "tint": Color(0.82, 0.86, 0.92), "req": {"melee": 5}},
	"silver_dagger": {"name": "Silver Dagger", "slot": "weapon", "kind": "melee", "model": "dagger", "dmg": [8, 12], "speed": 1.45, "value": 80, "tint": Color(0.95, 0.95, 1.0), "mods": {"dmg_pct": 10}},
	"bronze_helm": {"name": "Bronze Helm", "slot": "helmet", "armor": 5, "value": 30, "visual": "helmet", "tint": Color(0.8, 0.55, 0.25)},
	"iron_greathelm": {"name": "Iron Greathelm", "slot": "helmet", "armor": 7, "value": 46, "visual": "helmet", "tint": Color(0.55, 0.56, 0.6)},
	"steel_helm": {"name": "Steel Helm", "slot": "helmet", "armor": 10, "value": 80, "visual": "helmet", "tint": Color(0.82, 0.86, 0.92), "req": {"melee": 3}},
	"bronze_cuirass": {"name": "Bronze Cuirass", "slot": "armor", "armor": 9, "value": 50, "tint": Color(0.8, 0.55, 0.25)},
	"iron_mail": {"name": "Iron Chainmail", "slot": "armor", "armor": 13, "value": 75, "visual": "cape", "tint": Color(0.55, 0.56, 0.6), "req": {"melee": 2}},
	"steel_plate": {"name": "Steel Plate", "slot": "armor", "armor": 18, "value": 130, "visual": "cape", "tint": Color(0.82, 0.86, 0.92), "req": {"melee": 4}},
	"iron_shield": {"name": "Iron-bound Shield", "slot": "shield", "model": "shield_badge", "armor": 9, "value": 50, "tint": Color(0.55, 0.56, 0.6)},
	"silver_ring": {"name": "Silver Ring", "slot": "ring", "value": 60, "mods": {"mana": 15}},
	"silver_amulet": {"name": "Silver Amulet", "slot": "amulet", "value": 80, "mods": {"hp": 25}},
	# ---- v0.4: metal tools (tier: bone 1, bronze 2, iron 3, steel 4)
	"bronze_pick": {"name": "Bronze Pickaxe", "slot": "", "tool": "mining", "tier": 2, "value": 30, "material": true, "tint": Color(0.8, 0.55, 0.25)},
	"iron_pick": {"name": "Iron Pickaxe", "slot": "", "tool": "mining", "tier": 3, "value": 50, "material": true, "tint": Color(0.55, 0.56, 0.6)},
	"steel_pick": {"name": "Steel Pickaxe", "slot": "", "tool": "mining", "tier": 4, "value": 90, "material": true, "tint": Color(0.82, 0.86, 0.92)},
	"bronze_hatchet": {"name": "Bronze Hatchet", "slot": "", "tool": "woodcutting", "tier": 2, "value": 30, "material": true, "tint": Color(0.8, 0.55, 0.25)},
	"iron_woodaxe": {"name": "Iron Woodaxe", "slot": "", "tool": "woodcutting", "tier": 3, "value": 50, "material": true, "tint": Color(0.55, 0.56, 0.6)},
	"iron_shovel": {"name": "Iron Shovel", "slot": "", "tool": "digging", "tier": 3, "value": 40, "material": true, "tint": Color(0.55, 0.56, 0.6)},
	# ---- v0.4: carried lights (click in the pack, or press L, to light / put away)
	"torch": {"name": "Torch", "slot": "", "stackable": true, "material": true, "value": 2, "light": {"range": 11.0, "energy": 1.8, "color": Color(1.0, 0.62, 0.3), "flicker": true}},
	"lantern": {"name": "Lantern", "slot": "", "material": true, "value": 35, "light": {"range": 15.0, "energy": 2.0, "color": Color(1.0, 0.8, 0.5), "flicker": false}},
	# v0.5 quest items
	# v0.8.1: spiders
	"spider_silk": {"name": "Spider Silk", "slot": "", "stackable": true, "material": true, "value": 14},
	"silk_mantle": {"name": "Spidersilk Mantle", "slot": "armor", "armor": 11, "value": 120, "visual": "cape", "tint": Color(0.92, 0.92, 0.98), "mods": {"mana": 30, "speed_pct": 8}},
	"heirloom_locket": {"name": "Hessa's Heirloom Locket", "slot": "", "material": true, "quest_item": true, "value": 0},
	"saltmere_strongbox": {"name": "Stoneford Strongbox", "slot": "", "material": true, "quest_item": true, "value": 0},
	"pearl": {"name": "Pearl", "slot": "", "stackable": true, "material": true, "value": 40, "gem": Color(0.95, 0.93, 0.86)},
	# ---- v0.13: the Fraying Seals
	"seck_ichor": {"name": "Seck Ichor", "slot": "", "stackable": true, "material": true, "value": 22, "gem": Color(0.55, 0.2, 0.85)},
	"warden_seal": {"name": "Warden Corwin's Seal", "slot": "", "material": true, "quest_item": true, "value": 0, "gem": Color(0.5, 1.0, 0.6)},
	"binding_shard": {"name": "Shard of the Binding", "slot": "", "material": true, "quest_item": true, "value": 0, "gem": Color(0.75, 0.85, 1.0)},
	"circle_letter": {"name": "Sealed Letter of the Circle", "slot": "", "material": true, "quest_item": true, "value": 0},
	"lost_ledger": {"name": "Tobin's Lost Ledger", "slot": "", "material": true, "quest_item": true, "value": 0},
	"everglow": {"name": "Everglow Orb", "slot": "", "material": true, "value": 120, "light": {"range": 20.0, "energy": 2.4, "color": Color(0.62, 0.78, 1.0), "flicker": false, "magic": true}},
	# ---- v0.14: backpack upgrades (right-click to use)
	"pack_leather": {"name": "Leather Backpack", "slot": "", "bag": 1, "value": 40, "tint": Color(0.55, 0.36, 0.2)},
	"pack_reinforced": {"name": "Reinforced Backpack", "slot": "", "bag": 2, "value": 90, "tint": Color(0.45, 0.42, 0.4)},
	"pack_rucksack": {"name": "Silk-lined Rucksack", "slot": "", "bag": 3, "value": 160, "tint": Color(0.82, 0.8, 0.9)},
}

## Which tier a tool base belongs to (bone tools are tier 1).
static func tool_tier_of(b: Dictionary) -> int:
	return int(b.get("tier", 1))

## Short labels for buff stats (HUD tooltips).
const BUFF_LABELS := {"hp_regen": "+%.1f health/s", "mana_regen": "+%.1f mana/s", "max_hp": "+%d max health", "max_mana": "+%d max mana", "xp_pct": "+%d%% skill XP",
	"armor": "+%d armour", "dmg_pct": "+%d%% damage", "speed_pct": "+%d%% attack speed"}

const PREFIXES := [
	{"name": "Keen", "mod": "dmg_pct", "v": [10, 25], "slots": ["weapon"]},
	{"name": "Brutal", "mod": "dmg_pct", "v": [25, 45], "slots": ["weapon"], "min_rarity": 2},
	{"name": "Swift", "mod": "speed_pct", "v": [8, 18], "slots": ["weapon"]},
	{"name": "Sturdy", "mod": "armor", "v": [2, 6], "slots": ["shield", "helmet", "armor"]},
	{"name": "Gleaming", "mod": "mana", "v": [10, 30], "slots": ["amulet", "ring", "helmet"]},
	{"name": "Hale", "mod": "hp", "v": [15, 40], "slots": ["armor", "amulet", "ring", "shield"]},
	# v0.18 gloves: things you do with your hands
	{"name": "Brawler's", "mod": "skill_melee", "v": [1, 2], "slots": ["gloves"]},
	{"name": "Archer's", "mod": "skill_ranged", "v": [1, 2], "slots": ["gloves"]},
	{"name": "Miner's", "mod": "skill_mining", "v": [1, 3], "slots": ["gloves"]},
	{"name": "Nimble", "mod": "skill_thievery", "v": [1, 3], "slots": ["gloves"]},
	{"name": "Picklock", "mod": "lockpick", "v": [10, 25], "slots": ["gloves"]},
	# v0.18 boots: getting about
	{"name": "Fleet", "mod": "move_pct", "v": [5, 12], "slots": ["boots"]},
	{"name": "Springheel", "mod": "jump", "v": [15, 35], "slots": ["boots"]},
	{"name": "Goat-foot", "mod": "climb", "v": [6, 14], "slots": ["boots"]},
	{"name": "Sturdy", "mod": "armor", "v": [1, 4], "slots": ["gloves", "boots"]},
]
const SUFFIXES := [
	{"name": "of the Bear", "mod": "hp", "v": [10, 35], "slots": ["weapon", "shield", "helmet", "armor", "amulet", "ring"]},
	{"name": "of Wisdom", "mod": "mana", "v": [10, 30], "slots": ["weapon", "helmet", "amulet", "ring"]},
	{"name": "of Valor", "mod": "skill_melee", "v": [1, 2], "slots": ["weapon", "helmet", "amulet", "ring"]},
	{"name": "of the Fox", "mod": "skill_ranged", "v": [1, 2], "slots": ["weapon", "helmet", "amulet", "ring"]},
	{"name": "of Embers", "mod": "skill_combat_magic", "v": [1, 2], "slots": ["weapon", "amulet", "ring"]},
	{"name": "of the Grove", "mod": "skill_nature_magic", "v": [1, 2], "slots": ["weapon", "amulet", "ring", "armor"]},
	{"name": "of Warding", "mod": "armor", "v": [2, 5], "slots": ["amulet", "ring", "armor", "shield"]},
	{"name": "of Mending", "mod": "regen", "v": [1, 3], "slots": ["amulet", "ring", "armor"]},
	{"name": "of the Adder", "mod": "poison_res", "v": [20, 45], "slots": ["gloves", "boots", "ring", "amulet", "armor"]},
	{"name": "of Shadows", "mod": "skill_thievery", "v": [1, 2], "slots": ["gloves", "boots", "ring"]},
	{"name": "of the Spider", "mod": "web_walk", "v": [1, 1], "slots": ["boots"]},
	{"name": "of the Heron", "mod": "water_walk", "v": [1, 1], "slots": ["boots"]},
	{"name": "of the Hare", "mod": "move_pct", "v": [4, 9], "slots": ["boots"]},
	{"name": "of Pockets", "mod": "lockpick", "v": [8, 18], "slots": ["gloves", "ring"]},
]
const MOD_LABELS := {
	"dmg_pct": "+%d%% damage", "speed_pct": "+%d%% attack speed", "armor": "+%d armor", "hp": "+%d health",
	"mana": "+%d mana", "skill_melee": "+%d Melee", "skill_ranged": "+%d Ranged",
	"skill_combat_magic": "+%d Combat Magic", "skill_nature_magic": "+%d Nature Magic", "regen": "+%d health regen/s",
	"skill_mining": "+%d Mining", "skill_thievery": "+%d Perception & Thievery (find and disarm traps)", "lockpick": "+%d%% lockpicking",
	"poison_res": "%d%% poison resistance", "move_pct": "+%d%% move speed", "jump": "+%d%% jump height", "climb": "+%d° steeper slopes",
	"web_walk": "No slowdown in webs", "water_walk": "No slowdown in water",
}

## Quest definitions. Progress counters live in quests[id]["progress"].
const QUEST_DEFS := {
	# ---- v0.13: the main questline, Act I
	"act1": {"title": "Act I: The Fraying Seals", "giver": "Lady Ilse Vey", "main": true, "sequential": true,
		"desc": "Small things are going wrong in the Western Reach: sheep vanish from the Vey pastures, a Circle courier never arrived, and the old folk say the dead of Greyholm do not lie easy. Lady Ilse Vey would like it to be wolves and bad luck. It is not.",
		"objectives": [["sheep", "Find what took Farmer Oswin's sheep (follow the light)", 1], ["tainted", "Put down the Seck-tainted beasts", 4],
			["messenger", "Find the Circle courier on the old eastern road", 1], ["thralls", "Destroy the Seck-raised dead in Greyholm Catacombs", 6],
			["shard", "Take up the shard the dead were guarding", 1], ["malyth", "Confront the weaver in the Underhalls below Greyholm", 1],
			["report", "Bring the shard to Lady Ilse Vey", 1]],
		"reward": {"gold": 500, "xp": 520, "item": "legendary", "mats": {"seck_ichor": 3, "sapphire": 2}}},
	"act2": {"title": "Act II: The Road to Greyhaven", "giver": "Lady Ilse Vey", "main": true, "sequential": true,
		"desc": "The shard must go east to the wardens of Greyhaven. The old Legion causeway runs through Mirefen Marsh, where the Circle warden sent to meet you has gone missing - and the marsh folk say the Green Hags are singing again.",
		"objectives": [["causeway", "Find Warden Corwin's camp on the Mirefen causeway (follow the green light)", 1], ["hags", "Break the coven: slay the Green Hags", 3],
			["mother", "Defeat Mother Grisel, the Hag Mother", 1], ["corwin", "Free Warden Corwin", 1], ["report", "Tell Lady Vey the causeway is open", 1]],
		"reward": {"gold": 600, "xp": 700, "item": "rare", "mats": {"emerald": 2, "antidote": 3}}},
	"goblins": {"title": "Goblin Trouble", "giver": "Lady Ilse Vey",
		"desc": "Not every goblin is trouble - the treaty clans of the hill towns have traded with the Vey for generations. Grub's band is a free clan that never signed, and it has made camp in the woods west of the north road, raiding travellers. Clear their camp and bring down their chieftain, Grub.",
		"objectives": [["camp_goblins", "Slay the camp goblins", 6], ["chieftain", "Defeat Chieftain Grub", 1]],
		"reward": {"gold": 150, "item": "rare", "xp": 120}},
	"hearth": {"title": "A Hearth of Your Own", "giver": "Lady Ilse Vey",
		"desc": "The village has granted you the empty plot east of the square. Gather wood and stone (or buy them from Tobin) and build a home: walls, a door, a roof, a bed and a fireplace. Then sleep in your new bed.",
		"objectives": [["walls", "Build walls", 4], ["door", "Hang a door", 1], ["roof", "Raise a roof", 2], ["bed", "Place a bed", 1], ["fireplace", "Build a fireplace", 1], ["sleep", "Sleep in your bed", 1]],
		"reward": {"gold": 100, "wood": 20, "stone": 10, "xp": 60}},
	"warden": {"title": "The Warden Below", "giver": "Lady Ilse Vey",
		"desc": "Grub's raiders were fleeing something. Beneath the northern crags lies the old crypt of Hollowmere, and its dead have begun to stir. Descend and destroy the Bone Warden.",
		"objectives": [["warden", "Destroy the Bone Warden", 1]],
		"reward": {"gold": 300, "item": "legendary", "xp": 250}},
	# ---- v0.5 world quests
	"rescue": {"title": "Lost in the Fen", "giver": "Marta",
		"desc": "Marta's daughter Tamsin went gathering by Mossback Cave and never came back. Lizardmen drag captives into that cave. Find her and set her free.",
		"objectives": [["rescue", "Free Tamsin in Mossback Cave", 1]], "reward": {"gold": 200, "item": "rare", "xp": 200}},
	"locket": {"title": "The Widow's Locket", "giver": "Old Hessa",
		"desc": "Hessa buried her husband in Greyholm Cemetery with her locket around his neck. Grave robbers took it down into the catacombs. Old crypts like that often have hidden rooms - search the cracked walls.",
		"objectives": [["locket", "Find the heirloom locket in Greyholm Catacombs", 1], ["return", "Bring the locket back to Old Hessa", 1]],
		"turnin": "heirloom_locket", "turnin_say": "Is that... Edwin's locket? Oh, my dear. Give it here.",
		"reward": {"gold": 140, "item": "rare", "xp": 160, "mats": {"silver_ingot": 3, "sapphire": 1, "moonpetal": 3}, "unlock": "deep_catacombs"}},
	"ledger": {"title": "Tobin's Ledger", "giver": "Tobin the Trader",
		"desc": "Tobin left his ledger - every debt in Hearthvale - in the cellar of the Abandoned Farmstead when goblins chased him off. The cellar hatch is hidden behind the pantry wall.",
		"objectives": [["ledger", "Recover the ledger from the Abandoned Farmstead", 1], ["return", "Bring the ledger back to Tobin", 1]],
		"turnin": "lost_ledger", "turnin_say": "Is that my ledger under your arm? Hand it over, friend - carefully!",
		"reward": {"gold": 120, "xp": 100, "mats": {"steel_ingot": 2, "emerald": 1, "hardwood": 3}, "unlock": "tobin_backroom"}},
	"underhalls": {"title": "Darkness Under Greyholm", "giver": "Old Hessa",
		"desc": "Edwin always said there were stairs under Greyholm that went deeper than any grave. Behind the hidden room in the catacombs, an old gate opens onto them now - and something down there weaves spells in the dark. Seck thralls, the Circle would say: grey-skinned folk who have listened too long to the voice under the mountain, led by a weaver named Malyth.",
		"objectives": [["archmage", "Defeat Malyth the Seck-Touched in the Underhalls", 1]],
		"reward": {"gold": 420, "xp": 380, "item": "legendary", "mats": {"sapphire": 2, "ruby": 1, "silver_ingot": 3}}},
	"broodmother": {"title": "The Broodmother", "giver": "Hunter Wren",
		"desc": "Giant spiders have been dragging deer underground. Wren has heard the old tale: the spiders' road runs from the dark under Greyholm, behind a stone carved with a spider. Find the lair and kill the broodmother.",
		"objectives": [["broodmother", "Slay the Broodmother in her lair", 1]],
		"reward": {"gold": 380, "xp": 340, "item": "legendary", "mats": {"emerald": 2, "spider_silk": 4, "hardwood": 4}}},
	# ---- v0.10: the coast and the sea
	"drowned": {"title": "The Drowned Tide", "giver": "Nella the Fishwife",
		"desc": "Since the storms, the drowned walk out of the sea on the Saltshore at night and drag nets - and fishers - back under. Put six of them back to rest.",
		"objectives": [["drowned", "Lay Drowned Ones to rest (they walk the shore at night)", 6]],
		"reward": {"gold": 180, "xp": 200, "item": "rare", "mats": {"pearl": 3}}},
	"cove": {"title": "Wreckers' Cove", "giver": "Factor Ysolde",
		"desc": "Pirates have dug in at Wreckers' Cove along the shore. They light false lanterns to run boats onto the rocks - bad for trade, and the Meisters of Stoneford do not tolerate what is bad for trade. Their factor, Ysolde, pays well. The ferryman can row you there.",
		"objectives": [["cove_pirates", "Defeat the pirates at Wreckers' Cove", 5]],
		"reward": {"gold": 220, "xp": 240, "item": "rare"}},
	"skerrow": {"title": "Blackwake's Hoard", "giver": "Factor Ysolde",
		"desc": "The cove pirates answer to Captain Blackwake on Skerrow Isle, out on the Grey Sea. He holds Stoneford's strongbox - the town's whole treasury. Take Captain Marrow's ship to the isle, defeat Blackwake and bring the strongbox home.",
		"objectives": [["blackwake", "Defeat Captain Blackwake on Skerrow Isle", 1], ["strongbox", "Recover Stoneford's strongbox from Blackwake", 1], ["return", "Bring the strongbox to Factor Ysolde", 1]],
		"turnin": "saltmere_strongbox", "turnin_say": "Is that... the strongbox? Still locked, gods be praised. Set it down here.",
		"reward": {"gold": 600, "xp": 520, "item": "legendary", "mats": {"pearl": 6, "silver_ingot": 4, "sapphire": 2}}},
	"squid": {"title": "The Thing Below", "giver": "Captain Marrow",
		"desc": "Something huge took hold of the Gull on the way to Skerrow. Kill it before it drags the ship under.",
		"objectives": [["squid", "Slay the giant squid", 1]],
		"reward": {"gold": 300, "xp": 320, "mats": {"pearl": 4}}},
	"castle": {"title": "The Bandit Lord", "giver": "Captain Hale",
		"desc": "Fort Varn was a Ninth Legion outpost until the Fracture emptied it. Now a bandit lord sits in its ruins and taxes every road with steel. Captain Hale, who served there as a boy, wants it back. Storm the keep and bring him down.",
		"objectives": [["bandit_lord", "Defeat the Bandit Lord in Fort Varn Keep", 1]], "reward": {"gold": 350, "item": "legendary", "xp": 300}},
	"raid": {"title": "Hold the Line", "giver": "Captain Hale", "repeat": true,
		"desc": "Scouts report a war band marching on Hearthvale. Stand with the guards at the gate and drive the raiders off.",
		"objectives": [["raid", "Repel the raid on Hearthvale", 1]], "reward": {"gold": 150, "xp": 150}},
	# ---- v0.19.2 Act II part two: the old Legion road over the Hollow Peaks to Greyhaven
	"act2b": {"title": "Act II: Over the Hollow Peaks", "giver": "Lady Ilse Vey", "main": true, "sequential": true,
		"desc": "Past Mirefen the Legion road climbs into the Hollow Peaks. Corwin has gone ahead to Greyhaven; the shard must follow him, through a pass that something has made its home and a gate the Ninth sealed with a warden's stone.",
		"objectives": [["waystation", "Reach the Legion waystation at the foot of the Hollow Peaks", 1], ["stonemaw", "Clear the Hollow Pass: slay Stonemaw", 1],
			["sealstone", "Wake the Seck seal stone with Corwin's seal", 1], ["greyhaven", "Meet Corwin at the gates of Greyhaven", 1]],
		"reward": {"gold": 500, "xp": 520, "item": "legendary", "mats": {"silver_ingot": 3, "sapphire": 1}}},
	# ---- v0.19.2 radiant contracts: a fresh quarry, count, place and purse every time
	"r_contract": {"title": "Posted Contract", "giver": "Quest Board", "board": true, "repeat": true, "radiant": true,
		"desc": "A fresh contract nailed to the board. The quarry, the count and the purse change every time one is finished.",
		"objectives": [["radiant", "Hunt the marked quarry", 1]], "reward": {"gold": 0, "xp": 0}},
	"r_patrol": {"title": "Warden's Patrol", "giver": "Warden Corwin", "board": true, "repeat": true, "radiant": true, "needs": "act2a_done",
		"desc": "Corwin left standing orders with the board: the marsh and the hill roads must be kept. Each patrol names a different nest to clear.",
		"objectives": [["radiant", "Clear the marked nest", 1]], "reward": {"gold": 0, "xp": 0}},
	# ---- Hearthvale quest board (v0.3): bounties you accept at the board in the square
	"b_wolves": {"title": "Wolf Cull", "giver": "Quest Board", "board": true, "repeat": true,
		"desc": "Shepherds report wolf packs creeping out of the dens in the woods. Thin them out.",
		"objectives": [["wolf", "Slay wolves", 5]], "reward": {"gold": 60, "xp": 60}},
	"b_goblins": {"title": "Goblin Bounty", "giver": "Quest Board", "board": true, "repeat": true,
		"desc": "The goblin village keeps sending raiders down the road. A bounty is paid for every band broken.",
		"objectives": [["goblin", "Slay goblins", 8]], "reward": {"gold": 80, "xp": 80}},
	"b_venison": {"title": "Fresh Venison", "giver": "Quest Board", "board": true, "repeat": true,
		"desc": "The tavern wants venison for the harvest feast. Hunt deer or stags in the meadows.",
		"objectives": [["deer", "Hunt deer", 3]], "reward": {"gold": 55, "xp": 60}},
	"b_herbs": {"title": "Herbalist's Order", "giver": "Quest Board", "board": true, "repeat": true,
		"desc": "Old Hessa needs fresh herbs for poultices. Gather wild herbs (or moonpetal) in the woods.",
		"objectives": [["herb", "Gather herbs", 6]], "reward": {"gold": 50, "xp": 50}},
	"b_troll": {"title": "Troll Trouble", "giver": "Quest Board", "board": true, "repeat": true,
		"desc": "Trolls have been seen near the hill roads. They heal unless burned, so bring fire.",
		"objectives": [["troll", "Slay trolls", 2]], "reward": {"gold": 150, "xp": 150}},
	"b_crypt": {"title": "Cleanse the Crypt", "giver": "Quest Board", "board": true, "repeat": true,
		"desc": "The dead of Hollowmere keep rising. Put them back in their graves.",
		"objectives": [["undead", "Destroy the crypt's undead", 12]], "reward": {"gold": 120, "xp": 120}},
}
const BOUNTIES := ["b_wolves", "b_goblins", "b_venison", "b_herbs", "b_troll", "b_crypt", "r_contract", "r_patrol"]
## v0.19.2 radiant pools: [group key, plural name, min, max, gold each, where to look]
const RADIANT_POOLS := {
	"r_contract": [["wolf", "wolves", 4, 8, 12, "the woods and dens"], ["goblin", "goblins", 6, 12, 10, "the goblin village and the roads"],
		["spider", "giant spiders", 3, 6, 22, "the deep woods"], ["bandit", "bandits", 4, 8, 20, "the camps along the roads"],
		["troll", "trolls", 1, 3, 70, "the hill roads"], ["undead", "restless dead", 6, 12, 12, "the crypts and catacombs"],
		["beast", "bears and boars", 2, 5, 18, "the meadows and woods"], ["orc", "orc raiders", 3, 6, 26, "the war band trails"]],
	"r_patrol": [["marsh", "marsh vermin (bats, wasps)", 5, 10, 14, "Mirefen Marsh"], ["viper", "marsh vipers", 2, 5, 30, "Mirefen Marsh"],
		["slime", "green slimes", 3, 6, 24, "Mirefen Marsh"], ["hag", "Green Hags", 1, 3, 80, "the marsh lights"],
		["lizard", "lizardfolk", 3, 6, 24, "the fens"], ["spider", "giant spiders", 3, 6, 22, "the deep woods"]],
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a == "--shot":
			shot_mode = true
		elif a.begins_with("--shotdir="):
			shot_dir = a.substr(10)
		elif a == "--test":
			test_mode = true
	_setup_input()
	load_settings()
	reset_run()

# ---------------------------------------------------------------- input map
func _key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)

func _setup_input() -> void:
	_key("move_forward", [KEY_W, KEY_UP])
	_key("move_back", [KEY_S, KEY_DOWN])
	_key("move_left", [KEY_A, KEY_LEFT])
	_key("move_right", [KEY_D, KEY_RIGHT])
	_key("cam_left", [KEY_Q])
	_key("cam_right", [KEY_E])
	_key("inventory", [KEY_I, KEY_TAB])
	_key("character", [KEY_K])
	_key("quests", [KEY_J])
	_key("build", [KEY_B])
	_key("map", [KEY_M])
	_key("interact", [KEY_F])
	_key("formation", [KEY_G])
	_key("behavior", [KEY_T])
	_key("rotate", [KEY_R])
	_key("delete", [KEY_X, KEY_DELETE])
	_key("quicksave", [KEY_F5])
	_key("quickload", [KEY_F9])
	_key("show_loot", [KEY_ALT])
	_key("pause", [KEY_ESCAPE])
	_key("level_up", [KEY_PAGEUP])
	_key("level_down", [KEY_PAGEDOWN])
	_key("jump", [KEY_SPACE])
	_key("light", [KEY_L])
	_key("party", [KEY_P])
	for i in 8:
		_key("hot_%d" % (i + 1), [KEY_1 + i])

# ---------------------------------------------------------------- settings
func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "graphics", graphics)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("video", "damage_numbers", damage_numbers)
	cf.set_value("game", "hints", hints_enabled)
	cf.set_value("audio", "master", master_volume)
	cf.set_value("audio", "music", music_volume)
	cf.set_value("audio", "sfx", sfx_volume)
	cf.save(settings_path)

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(settings_path) != OK:
		return
	graphics = int(cf.get_value("video", "graphics", 1))
	fullscreen = bool(cf.get_value("video", "fullscreen", false))
	damage_numbers = bool(cf.get_value("video", "damage_numbers", true))
	hints_enabled = bool(cf.get_value("game", "hints", true))
	master_volume = float(cf.get_value("audio", "master", 0.8))
	music_volume = float(cf.get_value("audio", "music", 0.55))
	sfx_volume = float(cf.get_value("audio", "sfx", 0.9))

func set_graphics(level: int) -> void:
	graphics = clampi(level, 0, 2)
	save_settings()
	graphics_changed.emit()

func apply_window_mode() -> void:
	if test_mode or shot_mode:
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

## Grass density / view distances per preset.
func grass_density() -> float:
	return [0.3, 0.65, 1.0][graphics]

func view_distance() -> float:
	return [110.0, 170.0, 260.0][graphics]

# ---------------------------------------------------------------- new run
func reset_run(tutorial := false) -> void:
	gold = 60
	wood = 12
	stone = 6
	bag_tier = 0
	INV_SIZE = BAG_SIZES[0]
	inventory.clear()
	inventory.resize(INV_SIZE)
	belt = [null, null, null, null]
	hotbar = DEFAULT_HOTBAR.duplicate()
	for k in equipment.keys():
		equipment[k] = null
	for s in skills.keys():
		skills[s] = {"lvl": 1, "xp": 0.0}
	buffs.clear()
	play_time = 0.0
	quests.clear()
	for q in QUEST_DEFS.keys():
		quests[q] = {"state": "inactive", "progress": {}}
	flags.clear()
	time_of_day = 8.5
	day = 1
	has_bed_respawn = false
	kills = 0
	if tutorial:
		# the tutorial has the hero unpack and equip their own gear
		add_item(make_item("sword", 0))
		add_item(make_item("round_shield", 0))
	else:
		equipment["weapon"] = make_item("sword", 0)
		equipment["shield"] = make_item("round_shield", 0)
	add_item(make_item("potion_health", 0, 3))
	add_item(make_item("potion_mana", 0, 2))
	add_item(make_item("crossbow", 0))
	add_item(make_item("wand", 0))

# ---------------------------------------------------------------- items
func make_item(base_id: String, rarity: int = 0, count: int = 1, ilvl: int = 1) -> Dictionary:
	var b: Dictionary = BASES[base_id]
	var it := {"base": base_id, "rarity": rarity, "mods": {}, "count": count}
	var mult := 1.0 + 0.12 * (ilvl - 1) + 0.15 * rarity
	if b.has("dmg"):
		it["dmg"] = [int(round(b["dmg"][0] * mult)), int(round(b["dmg"][1] * mult))]
	if b.has("armor"):
		it["armor"] = int(round(b["armor"] * mult))
	if b.has("mods"):
		for k in b["mods"]:
			it["mods"][k] = b["mods"][k]
	var prefix := ""
	var suffix := ""
	var slot: String = b["slot"]
	if rarity >= 1 and slot != "":
		var n_aff := 1 if rarity == 1 else rng.randi_range(2, 3)
		var tries := 0
		while it["mods"].size() < n_aff + (b.get("mods", {}) as Dictionary).size() and tries < 20:
			tries += 1
			var use_prefix := rng.randf() < 0.5
			var pool: Array = PREFIXES if use_prefix else SUFFIXES
			var a: Dictionary = pool[rng.randi() % pool.size()]
			if not (slot in a["slots"]):
				continue
			if int(a.get("min_rarity", 0)) > rarity:
				continue
			if it["mods"].has(a["mod"]):
				continue
			var v := rng.randi_range(a["v"][0], a["v"][1])
			if rarity == 3:
				v = int(ceil(v * 1.5))
			it["mods"][a["mod"]] = v
			if use_prefix and prefix == "":
				prefix = a["name"]
			elif not use_prefix and suffix == "":
				suffix = a["name"]
	var nm: String = b["name"]
	if prefix != "":
		nm = prefix + " " + nm
	if suffix != "":
		nm = nm + " " + suffix
	it["name"] = nm
	it["value"] = int(b["value"] * (1.0 + rarity * 1.2) * (1.0 + 0.1 * (ilvl - 1)))
	return it

func make_legendary(kind: String) -> Dictionary:
	var it: Dictionary
	if kind == "axe":
		it = make_item("greataxe", 3, 1, 4)
		it["name"] = "Wardenbane"
		it["mods"] = {"dmg_pct": 40, "hp": 60, "skill_melee": 2}
		it["req"] = {"melee": 1}
	elif kind == "staff":
		it = make_item("staff", 3, 1, 4)
		it["name"] = "Emberheart Staff"
		it["mods"] = {"mana": 60, "skill_combat_magic": 3, "dmg_pct": 30}
	else:
		it = make_item("heavy_crossbow", 3, 1, 4)
		it["name"] = "Hollowmere Arbalest"
		it["mods"] = {"dmg_pct": 35, "speed_pct": 20, "skill_ranged": 2}
		it["req"] = {"ranged": 1}
	it["value"] = 600
	return it

## Random loot roll for an enemy of the given level. Returns an item or {}.
func roll_loot(level: int, boost: float = 0.0) -> Dictionary:
	var r := rng.randf()
	var rarity := 0
	if r < 0.04 + boost * 0.5:
		rarity = 2
	elif r < 0.28 + boost:
		rarity = 1
	var keys := ["sword", "axe", "dagger", "crossbow", "wand", "staff", "round_shield", "badge_shield", "helm", "leather", "amulet", "ring",
		"leather_gloves", "leather_boots"]
	if level >= 2:
		keys += ["greatsword", "heavy_crossbow", "tower_shield", "mail", "iron_gauntlets", "iron_boots", "thief_gloves", "travel_boots"]
	if level >= 3:
		keys += ["greataxe", "spike_shield"]
	var base: String = keys[rng.randi() % keys.size()]
	# v0.19: gloves and boots were a bit too common; re-roll about half of them
	if BASES[base]["slot"] in ["gloves", "boots"] and rng.randf() < 0.45:
		base = keys[rng.randi() % keys.size()]
	if (base == "amulet" or base == "ring") and rarity == 0:
		rarity = 1
	return make_item(base, rarity, 1, level)

func item_color(it: Dictionary) -> Color:
	return RARITY_COLORS[clampi(int(it.get("rarity", 0)), 0, 3)]

func base_of(it: Dictionary) -> Dictionary:
	return BASES[it["base"]]

func item_tooltip(it: Dictionary) -> String:
	var b := base_of(it)
	var lines: Array[String] = []
	lines.append("[color=#%s][b]%s[/b][/color]" % [item_color(it).to_html(false), it["name"]])
	var kind := ""
	if b.has("kind"):
		kind = {"melee": "Melee weapon", "ranged": "Ranged weapon", "magic": "Magic weapon"}[b["kind"]]
		if b.get("two_handed", false):
			kind += " (two-handed)"
	elif b["slot"] != "":
		kind = (b["slot"] as String).capitalize()
	elif b.has("tool") and b["tool"] == "digging":
		kind = "Tool: carry it to stake Homesites (Build > Outdoors) - levels ground, clears trees and rocks"
	elif b.has("tool"):
		var tt := tool_tier_of(b)
		kind = "%s tool, tier %d (carry it: +%d %s yield, faster%s)" % [["", "Bone", "Bronze", "Iron", "Steel"][tt], tt, tt, SKILL_NAMES[b["tool"]],
			(", mines iron" if tt == 2 else (", mines silver and gems" if tt >= 3 else "")) if b["tool"] == "mining" else ""]
	elif b.has("light"):
		kind = "Light: click it in your pack (or press L) to carry it lit - %d m glow" % int(b["light"]["range"])
	elif b.has("bag"):
		kind = "Backpack upgrade: right-click to swap your pack for it (%d slots)" % BAG_SIZES[int(b["bag"])]
	elif b.has("ammo"):
		kind = "Ammunition (+30% crossbow damage)"
	elif b.get("food", false) or b.has("buff"):
		kind = "Food" if not base_of(it)["name"].contains("Potion") and not base_of(it)["name"].contains("Draught") and not base_of(it)["name"].contains("Elixir") else "Potion"
	elif b.get("material", false):
		kind = "Crafting material"
	else:
		kind = "Consumable"
	lines.append("[color=#b8a88a]%s %s[/color]" % [RARITY_NAMES[int(it["rarity"])], kind])
	if it.has("dmg"):
		lines.append("Damage: %d - %d   Speed: %.2f" % [it["dmg"][0], it["dmg"][1], b["speed"]])
	if it.has("armor"):
		lines.append("Armor: %d" % it["armor"])
	if b.has("heal"):
		lines.append("Restores %d health" % b["heal"])
	if b.has("mana"):
		lines.append("Restores %d mana" % b["mana"])
	if b.has("buff"):
		var bf: Array = b["buff"]
		var parts := []
		for k in bf[3]:
			parts.append(BUFF_LABELS[k] % bf[3][k])
		lines.append("[color=#9ad48a]%s for %d s: %s[/color]" % [bf[1], int(bf[2]), ", ".join(parts)])
	for m in it["mods"]:
		var lab: String = MOD_LABELS.get(m, m + " %d")
		lines.append("[color=#8fb4ff]" + ((lab % it["mods"][m]) if lab.contains("%") else lab) + "[/color]")
	var req: Dictionary = it.get("req", b.get("req", {}))
	for s in req:
		var ok := skill_level(s) >= int(req[s])
		lines.append("[color=%s]Requires %s %d[/color]" % ["#9ad48a" if ok else "#ff6a5a", SKILL_NAMES[s], req[s]])
	if int(it.get("count", 1)) > 1:
		lines.append("Quantity: %d" % it["count"])
	lines.append("[color=#d8b45a]Value: %d gold[/color]" % it["value"])
	return "\n".join(lines)

func can_equip(it: Dictionary) -> bool:
	var b := base_of(it)
	if b["slot"] == "":
		return false
	var req: Dictionary = it.get("req", b.get("req", {}))
	for s in req:
		if skill_level(s) < int(req[s]):
			return false
	return true

# ---------------------------------------------------------------- inventory
func add_item(it: Dictionary) -> bool:
	var b := base_of(it)
	if b.get("quest_item", false) and world and world.get("landmarks") != null:
		world.get("landmarks").on_item_picked(it["base"])
	if b.get("stackable", false):
		for arr in [belt, inventory]:
			for i in (BELT_SIZE if is_same(arr, belt) else INV_SIZE):
				var s = arr[i]
				if s != null and s["base"] == it["base"]:
					s["count"] = int(s["count"]) + int(it.get("count", 1))
					inventory_changed.emit()
					return true
	# v0.14: a new kind of tool or light goes straight onto a free belt hook
	var hook := belt_hook_for(it)
	if hook >= 0 and belt[hook] == null:
		belt[hook] = it
		inventory_changed.emit()
		return true
	for i in INV_SIZE:
		if inventory[i] == null:
			inventory[i] = it
			inventory_changed.emit()
			return true
	notify.emit("Your pack is full!", Color(1, 0.4, 0.3))
	return false

func count_item(base_id: String) -> int:
	var n := 0
	for s in inventory + belt:
		if s != null and s["base"] == base_id:
			n += int(s.get("count", 1))
	return n

func remove_one(base_id: String) -> bool:
	for arr in [inventory, belt]:
		for i in arr.size():
			var s = arr[i]
			if s != null and s["base"] == base_id:
				s["count"] = int(s.get("count", 1)) - 1
				if int(s["count"]) <= 0:
					arr[i] = null
				inventory_changed.emit()
				return true
	return false

# ---------------------------------------------------------------- v0.14: belt, moving, sorting, backpacks
## Tools and lights can hang on the belt.
func belt_ok(it) -> bool:
	if it == null:
		return true
	var b := base_of(it)
	return b.has("tool") or b.has("light")

## "mining", "woodcutting", "digging" or "light": two of the same kind don't both get auto-hooked.
func belt_role(it) -> String:
	var b := base_of(it)
	return "light" if b.has("light") else str(b.get("tool", ""))

## The belt hook a new item should go on: -1 if it isn't a belt item or the belt already has that kind.
func belt_hook_for(it) -> int:
	if not belt_ok(it) or it == null:
		return -1
	var role := belt_role(it)
	var free := -1
	for i in BELT_SIZE:
		if belt[i] == null:
			if free < 0:
				free = i
		elif belt_role(belt[i]) == role:
			return -1
	return free

func _limit(arr: Array) -> int:
	if is_same(arr, inventory):
		return INV_SIZE
	return arr.size()

## Moves (or merges, or swaps) arr_a[ia] onto arr_b[ib]. Works for the pack, the belt and chests.
func move_item(src: Array, si: int, dst: Array, di: int) -> bool:
	if si < 0 or di < 0 or si >= _limit(src) or di >= _limit(dst):
		return false
	if is_same(src, dst) and si == di:
		return false
	var a = src[si]
	var b = dst[di]
	if a == null:
		return false
	if is_same(dst, belt) and not belt_ok(a):
		notify.emit("Only tools and lights go on the belt.", Color(1, 0.6, 0.4))
		return false
	if b != null and is_same(src, belt) and not belt_ok(b):
		notify.emit("Only tools and lights go on the belt.", Color(1, 0.6, 0.4))
		return false
	if b != null and b["base"] == a["base"] and base_of(a).get("stackable", false):
		b["count"] = int(b.get("count", 1)) + int(a.get("count", 1))
		src[si] = null
	else:
		dst[di] = a
		src[si] = b
	inventory_changed.emit()
	return true

## First free slot in an array (respects the pack size), or -1.
func free_slot(arr: Array) -> int:
	for i in _limit(arr):
		if arr[i] == null:
			return i
	return -1

## Puts an item into an array, stacking where it can. Returns true if it all fitted.
func put_into(arr: Array, it: Dictionary) -> bool:
	if base_of(it).get("stackable", false):
		for i in _limit(arr):
			if arr[i] != null and arr[i]["base"] == it["base"]:
				arr[i]["count"] = int(arr[i]["count"]) + int(it.get("count", 1))
				return true
	var f := free_slot(arr)
	if f < 0:
		return false
	arr[f] = it
	return true

const _SORT_SLOTS := ["weapon", "shield", "helmet", "armor", "gloves", "boots", "amulet", "ring"]

func _sort_group(it: Dictionary) -> int:
	var b := base_of(it)
	if b.get("quest_item", false):
		return 12
	if b["slot"] != "":
		return _SORT_SLOTS.find(b["slot"])
	if b.has("tool"):
		return 6
	if b.has("light"):
		return 7
	if b.has("bag"):
		return 8
	if b.get("consumable", false):
		return 9
	if b.has("ammo"):
		return 10
	return 11

## Merges stacks and orders a container: gear by slot (best first), tools, lights, potions and food,
## then materials. Empty slots end up at the back.
func sort_items(arr: Array) -> void:
	var n := _limit(arr)
	var items: Array = []
	for i in n:
		var it = arr[i]
		if it == null:
			continue
		var merged := false
		if base_of(it).get("stackable", false):
			for o in items:
				if o["base"] == it["base"]:
					o["count"] = int(o["count"]) + int(it.get("count", 1))
					merged = true
					break
		if not merged:
			items.append(it)
	items.sort_custom(func(x, y):
		var gx := _sort_group(x)
		var gy := _sort_group(y)
		if gx != gy:
			return gx < gy
		if int(x.get("rarity", 0)) != int(y.get("rarity", 0)):
			return int(x.get("rarity", 0)) > int(y.get("rarity", 0))
		return String(x["name"]) < String(y["name"]))
	for i in n:
		arr[i] = items[i] if i < items.size() else null
	inventory_changed.emit()

func set_bag_tier(t: int) -> void:
	bag_tier = clampi(t, 0, BAG_SIZES.size() - 1)
	INV_SIZE = BAG_SIZES[bag_tier]
	if inventory.size() < INV_SIZE:
		inventory.resize(INV_SIZE)

## Right-click a backpack: the pack grows. Returns "" or why not.
func use_backpack(arr: Array, idx: int) -> String:
	var it = arr[idx]
	if it == null or not base_of(it).has("bag"):
		return "That isn't a backpack."
	var t := int(base_of(it)["bag"])
	if t <= bag_tier:
		return "Your %s is already as big." % BAG_NAMES[bag_tier]
	arr[idx] = null
	set_bag_tier(t)
	inventory_changed.emit()
	notify.emit("You swap to the %s: %d pack slots." % [BAG_NAMES[t], INV_SIZE], Color(0.7, 1.0, 0.6))
	return ""

## Hotbar: put an ability or item base on slot i. If it was already on the bar the two slots swap.
func hotbar_set(i: int, id: String) -> void:
	if i < 0 or i >= hotbar.size():
		return
	var j := hotbar.find(id) if id != "" else -1
	if j >= 0 and j != i:
		hotbar[j] = hotbar[i]
	hotbar[i] = id
	inventory_changed.emit()

## Can this item go on the hotbar (something you use rather than wear)?
func hotbar_ok(it) -> bool:
	if it == null:
		return false
	var b := base_of(it)
	return b.get("consumable", false) or b.has("light") or b.has("bag")

## Equip the item in inventory slot `idx`. Returns true on success.
func equip_from_inventory(idx: int) -> bool:
	var it = inventory[idx]
	if it == null:
		return false
	if not can_equip(it):
		notify.emit("You lack the skill to use %s." % it["name"], Color(1, 0.45, 0.35))
		return false
	var slot: String = base_of(it)["slot"]
	var old = equipment[slot]
	inventory[idx] = old
	equipment[slot] = it
	# two-handed weapons free the shield slot
	if slot == "weapon" and base_of(it).get("two_handed", false) and equipment["shield"] != null:
		var sh = equipment["shield"]
		equipment["shield"] = null
		if not add_item(sh):
			equipment["shield"] = sh
	if slot == "shield" and equipment["weapon"] != null and base_of(equipment["weapon"]).get("two_handed", false):
		var w = equipment["weapon"]
		equipment["weapon"] = null
		add_item(w)
	inventory_changed.emit()
	equipment_changed.emit()
	stats_changed.emit()
	return true

func unequip(slot: String) -> bool:
	var it = equipment[slot]
	if it == null:
		return false
	for i in INV_SIZE:
		if inventory[i] == null:
			inventory[i] = it
			equipment[slot] = null
			inventory_changed.emit()
			equipment_changed.emit()
			stats_changed.emit()
			return true
	notify.emit("Your pack is full!", Color(1, 0.4, 0.3))
	return false

func add_gold(n: int) -> void:
	gold += n
	resources_changed.emit()

func add_resources(w: int, s: int) -> void:
	wood += w
	stone += s
	resources_changed.emit()

func can_afford(cost: Dictionary) -> bool:
	return wood >= int(cost.get("wood", 0)) and stone >= int(cost.get("stone", 0)) and gold >= int(cost.get("gold", 0))

func pay(cost: Dictionary, sign_: int = 1) -> void:
	wood -= sign_ * int(cost.get("wood", 0))
	stone -= sign_ * int(cost.get("stone", 0))
	gold -= sign_ * int(cost.get("gold", 0))
	resources_changed.emit()

# ---------------------------------------------------------------- skills & stats
func skill_level(s: String) -> int:
	return int(skills[s]["lvl"]) + int(gear_mod("skill_" + s))

func base_skill(s: String) -> int:
	return int(skills[s]["lvl"])

func xp_to_next(lvl: int) -> float:
	return 30.0 * pow(lvl, 1.55)

func add_skill_xp(s: String, amount: float) -> void:
	amount *= 1.0 + buff_mod("xp_pct") / 100.0
	var d: Dictionary = skills[s]
	d["xp"] = float(d["xp"]) + amount
	var leveled := false
	while float(d["xp"]) >= xp_to_next(int(d["lvl"])):
		d["xp"] = float(d["xp"]) - xp_to_next(int(d["lvl"]))
		d["lvl"] = int(d["lvl"]) + 1
		leveled = true
		skill_level_up.emit(s, int(d["lvl"]))
	if leveled:
		stats_changed.emit()

func gear_mod(m: String) -> float:
	var t := 0.0
	for k in equipment:
		var it = equipment[k]
		if it != null:
			t += float(it["mods"].get(m, 0))
	return t

func strength() -> int:
	return int(9 + skill_level("melee") * 1.3 + skill_level("ranged") * 0.3)

func dexterity() -> int:
	return int(9 + skill_level("ranged") * 1.3 + skill_level("melee") * 0.4)

func intelligence() -> int:
	return int(9 + (skill_level("combat_magic") + skill_level("nature_magic")) * 0.9)

func max_hp() -> float:
	return 80.0 + strength() * 5.0 + gear_mod("hp") + buff_mod("max_hp")

func max_mana() -> float:
	return 30.0 + intelligence() * 5.0 + gear_mod("mana") + buff_mod("max_mana")

func armor() -> int:
	var a := 0
	for k in equipment:
		var it = equipment[k]
		if it != null:
			a += int(it.get("armor", 0))
	return a + int(gear_mod("armor")) + int(buff_mod("armor"))

func hp_regen() -> float:
	return 0.6 + gear_mod("regen") + buff_mod("hp_regen")

# ---------------------------------------------------------------- buffs (food and potions)
func add_buff(id: String, name: String, seconds: float, mods: Dictionary) -> void:
	buffs[id] = {"name": name, "until": play_time + seconds, "dur": seconds, "mods": mods.duplicate()}
	notify.emit("%s (%d s)" % [name, int(seconds)], Color(0.6, 1.0, 0.6))
	stats_changed.emit()

## Sum of a buff stat over all active buffs. For multiplier stats pass default 1.0.
func buff_mod(m: String, default: float = 0.0) -> float:
	var t := default
	for id in buffs:
		var b: Dictionary = buffs[id]
		if float(b["until"]) > play_time and b["mods"].has(m):
			t += float(b["mods"][m])
	return t

func buff_left(id: String) -> float:
	if not buffs.has(id):
		return 0.0
	return max(float(buffs[id]["until"]) - play_time, 0.0)

## Removes expired buffs. Called once a second by the world.
func tick_buffs() -> void:
	var gone := []
	for id in buffs:
		if float(buffs[id]["until"]) <= play_time:
			gone.append(id)
	for id in gone:
		notify.emit("%s wore off." % buffs[id]["name"], Color(0.8, 0.8, 0.7))
		buffs.erase(id)
	if not gone.is_empty():
		stats_changed.emit()

func has_tool(skill: String) -> bool:
	return tool_tier(skill) > 0

## Best tool tier in the pack for a skill: 0 none, 1 bone, 2 bronze, 3 iron, 4 steel.
func tool_tier(skill: String) -> int:
	var t := 0
	for s in inventory + belt:
		if s != null and BASES[s["base"]].get("tool", "") == skill:
			t = maxi(t, tool_tier_of(BASES[s["base"]]))
	return t

## The carried light (a base id with a "light" entry) or "" - stored in flags so saves keep it.
func carried_light() -> String:
	var l: String = str(flags.get("light", ""))
	if l != "" and count_item(l) <= 0:
		return ""
	return l

## Best light in the pack (magic > lantern > torch), or "".
func best_light() -> String:
	for id in ["everglow", "lantern", "torch"]:
		if count_item(id) > 0:
			return id
	return ""

## Removes `n` of a stackable base from the pack. Returns false (and removes nothing) if short.
func remove_items(base_id: String, n: int) -> bool:
	if count_item(base_id) < n:
		return false
	for i in n:
		remove_one(base_id)
	return true

func weapon_kind() -> String:
	var w = equipment["weapon"]
	if w == null:
		return "melee"
	return base_of(w)["kind"]

func weapon_skill() -> String:
	return {"melee": "melee", "ranged": "ranged", "magic": "combat_magic"}[weapon_kind()]

func attack_interval() -> float:
	var w = equipment["weapon"]
	var spd := 1.0 if w == null else float(base_of(w)["speed"])
	spd *= 1.0 + (gear_mod("speed_pct") + buff_mod("speed_pct")) / 100.0 + dexterity() * 0.004
	return 1.15 / spd

func roll_weapon_damage() -> float:
	var w = equipment["weapon"]
	var lo := 2.0
	var hi := 4.0
	if w != null:
		lo = float(w["dmg"][0])
		hi = float(w["dmg"][1])
	var d := rng.randf_range(lo, hi)
	var k := weapon_kind()
	var mult := 1.0 + (gear_mod("dmg_pct") + buff_mod("dmg_pct")) / 100.0
	if k == "melee":
		mult += (skill_level("melee") - 1) * 0.09 + strength() * 0.01
	elif k == "ranged":
		mult += (skill_level("ranged") - 1) * 0.09 + dexterity() * 0.01
	else:
		mult += (skill_level("combat_magic") - 1) * 0.09 + intelligence() * 0.01
	return d * mult

func spell_power(s: String) -> float:
	return 1.0 + (skill_level(s) - 1) * 0.12 + intelligence() * 0.012

func hero_level() -> int:
	var t := 0
	for s in COMBAT_SKILLS:
		t += int(skills[s]["lvl"])
	return t - 3

# ---------------------------------------------------------------- quest board
## Accepts (or re-accepts a finished, repeatable) bounty. Returns false if it can't be taken now.
## v0.7 early-game ramp: set by a new game; holds while the tutorial runs, or through the
## first day for players who skip it. No wandering war bands, no horn, gentle creatures nearby.
func early_ramp() -> bool:
	if not bool(flags.get("ramp", false)):
		return false
	if flags.has("tut") and not bool(flags.get("tut_done", false)):
		return true
	return day <= 1 and not flags.has("tut")

func accept_bounty(q: String) -> bool:
	var st := quest_state(q)
	if st == "active" or (st == "done" and not QUEST_DEFS[q].get("repeat", false)):
		return false
	if not radiant_open(q):
		return false
	var nq := {"state": "active", "progress": {}, "times": int(quests[q].get("times", 0))}
	if QUEST_DEFS[q].get("radiant", false):
		nq["r"] = radiant_offer(q)
	quests[q] = nq
	notify.emit("Bounty accepted: " + QUEST_DEFS[q]["title"], Color(1, 0.85, 0.4))
	quest_changed.emit()
	return true

func bounty_times(q: String) -> int:
	return int(quests[q].get("times", 0))

## v0.19.2: radiant contracts. Returns false while a gated one (Corwin's patrols) isn't open yet.
func radiant_open(q: String) -> bool:
	var need: String = QUEST_DEFS[q].get("needs", "")
	return need == "" or bool(flags.get(need, false))

## The offer on the board for a radiant quest: rolled once, kept until taken.
func radiant_offer(q: String) -> Dictionary:
	if quests[q].has("offer"):
		return quests[q]["offer"]
	var pool: Array = RADIANT_POOLS[q]
	var last: String = quests[q].get("r", {}).get("key", "")
	var pick: Array = pool[rng.randi() % pool.size()]
	if pick[0] == last:
		pick = pool[(pool.find(pick) + 1 + rng.randi() % (pool.size() - 1)) % pool.size()]
	var n := rng.randi_range(int(pick[2]), int(pick[3]))
	var lvl := maxi(hero_level(), 1)
	var scale := 1.0 + 0.06 * lvl + 0.1 * bounty_times(q)
	var o := {"key": pick[0], "n": n, "text": "Slay %d %s in %s" % [n, pick[1], pick[5]],
		"gold": int(n * int(pick[4]) * scale), "xp": int(n * int(pick[4]) * 1.1 * scale)}
	quests[q]["offer"] = o
	return o

## Objectives of a quest; a radiant one carries its own rolled target.
func quest_objectives(q: String) -> Array:
	if QUEST_DEFS[q].get("radiant", false):
		var r: Dictionary = quests[q].get("r", {})
		if r.has("key"):
			return [[r["key"], r["text"], int(r["n"])]]
	return QUEST_DEFS[q]["objectives"]

func quest_reward(q: String) -> Dictionary:
	if QUEST_DEFS[q].get("radiant", false):
		var r: Dictionary = quests[q].get("r", {})
		var rw := {"gold": int(r.get("gold", 0)), "xp": int(r.get("xp", 0))}
		if bounty_times(q) % 3 == 2:
			rw["item"] = "rare"   # every third contract pays a piece of gear too
		return rw
	return QUEST_DEFS[q]["reward"]

## Which radiant group an enemy type counts for ("" for none).
static func radiant_group(t: String) -> String:
	if t == "wolf" or t == "werewolf":
		return "wolf"
	if t.begins_with("goblin") or t == "chieftain":
		return "goblin"
	if t == "giant_spider" or t == "broodmother":
		return "spider"
	if t.begins_with("bandit"):
		return "bandit"
	if t == "troll":
		return "troll"
	if t.begins_with("skeleton") or t == "boss" or t == "ossuary_king" or t == "drowned" or t == "drowned_brute":
		return "undead"
	if t == "bear" or t == "boar":
		return "beast"
	if t == "orc_raider" or t == "ogre":
		return "orc"
	if t == "giant_bat" or t == "bog_wasp":
		return "marsh"
	if t == "giant_snake" or t == "viper_queen":
		return "viper"
	if t == "green_slime":
		return "slime"
	if t == "green_hag" or t == "hag_mother":
		return "hag"
	if t == "lizardman" or t == "lizard_shaman":
		return "lizard"
	return ""

## Counts a kill towards every active radiant contract that wants this group.
func radiant_event(group: String) -> void:
	if group == "":
		return
	for q in BOUNTIES:
		if QUEST_DEFS[q].get("radiant", false) and quest_state(q) == "active":
			for o in quest_objectives(q):
				if o[0] == group:
					add_progress(q, group, 1)

## Counts a kill or a gathered item towards every active bounty it matches.
func bounty_event(key: String, n: int = 1) -> void:
	for q in BOUNTIES:
		if quest_state(q) != "active" or QUEST_DEFS[q].get("radiant", false):
			continue
		for o in QUEST_DEFS[q]["objectives"]:
			if o[0] == key:
				add_progress(q, key, n)

# ---------------------------------------------------------------- quests
func quest_state(q: String) -> String:
	return quests[q]["state"]

func start_quest(q: String) -> void:
	if quests[q]["state"] != "inactive":
		return
	quests[q]["state"] = "active"
	notify.emit("New quest: " + QUEST_DEFS[q]["title"], Color(1, 0.85, 0.4))
	quest_changed.emit()
	# v0.8: already carrying the quest item counts as found
	var ti: String = QUEST_DEFS[q].get("turnin", "")
	if ti != "" and count_item(ti) > 0:
		set_progress(q, QUEST_DEFS[q]["objectives"][0][0], 1)

## v0.8 gold sink: paid training. Half a level of xp, once per skill per day; the price climbs with the level.
const TRAIN_NAMES := {"melee": "Swordplay", "ranged": "Marksmanship", "combat_magic": "Battle magic", "nature_magic": "Nature magic"}

func train_cost(s: String) -> int:
	return int(25.0 + xp_to_next(int(skills[s]["lvl"])) * 0.9)

func trained_today(s: String) -> bool:
	return int(flags.get("trained_" + s, -1)) == day

## Returns "" on success, or why not.
func train(s: String) -> String:
	if trained_today(s):
		return "That's enough %s for today. Come back tomorrow." % TRAIN_NAMES[s].to_lower()
	var c := train_cost(s)
	if gold < c:
		return "That lesson costs %d gold." % c
	add_gold(-c)
	flags["trained_" + s] = day
	flags["gold_trained"] = int(flags.get("gold_trained", 0)) + c
	add_skill_xp(s, xp_to_next(int(skills[s]["lvl"])) * 0.5)
	return ""

## v0.8: game time in days (for container restocks).
func now_days() -> float:
	return float(day) + time_of_day / 24.0

## v0.8: quest items are handed back to the giver. Returns true if the quest item was given.
func can_turn_in(q: String) -> bool:
	var ti: String = QUEST_DEFS[q].get("turnin", "")
	return ti != "" and quests[q]["state"] != "done" and count_item(ti) > 0

func turn_in(q: String) -> bool:
	if not can_turn_in(q):
		return false
	if quests[q]["state"] == "inactive":
		start_quest(q)
	remove_items(QUEST_DEFS[q]["turnin"], 1)
	inventory_changed.emit()
	# the quest item in hand stands for every step before handing it over
	for obj in QUEST_DEFS[q]["objectives"]:
		if obj[0] != "return":
			quests[q]["progress"][obj[0]] = maxi(quest_progress(q, obj[0]), int(obj[2]))
	set_progress(q, "return", 1)
	return quests[q]["state"] == "done"

func _give_mats(mats: Dictionary) -> void:
	for k in mats:
		var n := int(mats[k])
		if k == "wood" or k == "stone":
			add_resources(n if k == "wood" else 0, n if k == "stone" else 0)
			continue
		var it := make_item(k, 0, n)
		if not add_item(it) and world != null and world.has_method("drop_item") and world.get("player") != null:
			world.drop_item(world.player.global_position, it)
		notify.emit("Received %d %s" % [n, BASES[k]["name"]], Color(0.75, 0.85, 1.0))

## v0.8: saves from before turn-ins may still hold quest items for finished quests - hand them over.
func tidy_quest_items() -> void:
	for q in QUEST_DEFS:
		var ti: String = QUEST_DEFS[q].get("turnin", "")
		if ti == "":
			continue
		if quests[q]["state"] == "done":
			quests[q]["progress"]["return"] = 1
			if count_item(ti) > 0:
				remove_items(ti, count_item(ti))
				if not flags.get("mats_" + q, false):
					flags["mats_" + q] = true
					_give_mats(QUEST_DEFS[q]["reward"].get("mats", {}))
				var u: String = QUEST_DEFS[q]["reward"].get("unlock", "")
				if u != "":
					flags["unlock_" + u] = true
		elif quests[q]["state"] == "active" and count_item(ti) > 0:
			quests[q]["progress"][QUEST_DEFS[q]["objectives"][0][0]] = 1

func quest_progress(q: String, key: String) -> int:
	return int(quests[q]["progress"].get(key, 0))

## Sets (not adds) a counter. Completes the quest when all objectives are met.
func set_progress(q: String, key: String, value: int) -> void:
	if quests[q]["state"] != "active":
		return
	var old := quest_progress(q, key)
	quests[q]["progress"][key] = value
	if value != old:
		quest_changed.emit()
	_check_complete(q)

func add_progress(q: String, key: String, n: int = 1) -> void:
	set_progress(q, key, quest_progress(q, key) + n)

func objective_done(q: String, obj: Array) -> bool:
	return quest_progress(q, obj[0]) >= int(obj[2])

func _check_complete(q: String) -> void:
	for obj in quest_objectives(q):
		if not objective_done(q, obj):
			return
	var rw: Dictionary = quest_reward(q)
	quests[q]["state"] = "done"
	quests[q]["times"] = int(quests[q].get("times", 0)) + 1
	add_gold(int(rw.get("gold", 0)))
	add_resources(int(rw.get("wood", 0)), int(rw.get("stone", 0)))
	var xp := float(rw.get("xp", 0))
	for s in skills:
		add_skill_xp(s, xp * 0.25)
	if rw.has("item"):
		if rw["item"] == "legendary":
			add_item(make_legendary(["axe", "staff", "bow"][rng.randi() % 3]))
		else:
			add_item(roll_loot(3, 0.9))
	if rw.has("mats"):
		flags["mats_" + q] = true
		_give_mats(rw["mats"])
	if rw.has("unlock"):
		flags["unlock_" + str(rw["unlock"])] = true
	notify.emit("Quest complete: %s  (+%d gold)" % [QUEST_DEFS[q]["title"], int(rw.get("gold", 0))], Color(1, 0.8, 0.3))
	if q == "goblins":
		start_quest("warden")
	if q == "locket":
		start_quest("underhalls")
	if QUEST_DEFS[q].get("radiant", false):
		quests[q].erase("offer")   # the board posts a fresh one
	quest_changed.emit()
	if world != null and world.has_method("on_quest_complete"):
		world.on_quest_complete(q)

# ---------------------------------------------------------------- save / load
func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func save_game() -> bool:
	if world == null:
		return false
	var data := {
		"version": 2,
		"game_version": VERSION,
		"seed": world_seed, "play_time": play_time, "buffs": buffs,
		"gold": gold, "wood": wood, "stone": stone,
		"inventory": inventory, "equipment": equipment, "skills": skills,
		"bag_tier": bag_tier, "belt": belt, "hotbar": hotbar,
		"quests": quests, "flags": flags, "time": time_of_day, "day": day,
		"respawn": [respawn_point.x, respawn_point.y, respawn_point.z], "has_bed": has_bed_respawn,
		"kills": kills,
		"world": world.get_save_state(),
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "", false))
	f.close()
	return true

func read_save() -> Dictionary:
	if not has_save():
		return {}
	var txt := FileAccess.get_file_as_string(save_path)
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	return d

## Loads the non-world part of a save into Game. Returns the world sub-dictionary.
func apply_save(d: Dictionary) -> Dictionary:
	gold = int(d["gold"])
	wood = int(d["wood"])
	stone = int(d["stone"])
	set_bag_tier(int(d.get("bag_tier", 0)))
	inventory = _fix_items(d["inventory"])
	inventory.resize(INV_SIZE)
	load_belt_hotbar(d)
	for k in equipment.keys():
		var e = d["equipment"].get(k)
		equipment[k] = _fix_item(e) if e != null else null
	for s in skills.keys():
		var sd: Dictionary = d["skills"].get(s, {"lvl": 1, "xp": 0.0})
		skills[s] = {"lvl": int(sd["lvl"]), "xp": float(sd["xp"])}
	world_seed = int(d.get("seed", 1))
	play_time = float(d.get("play_time", 0.0))
	buffs = d.get("buffs", {})
	quests = d["quests"]
	for q in QUEST_DEFS:
		if not quests.has(q):
			quests[q] = {"state": "inactive", "progress": {}}   # quests added after this save was made
	for q in quests:
		for k in quests[q]["progress"]:
			quests[q]["progress"][k] = int(quests[q]["progress"][k])
	flags = d["flags"]
	# v0.5: companion gear and packs are items too
	if flags.has("party"):
		for nm in flags["party"]:
			var pd: Dictionary = flags["party"][nm]
			for sl in pd["gear"]:
				if pd["gear"][sl] != null:
					pd["gear"][sl] = _fix_item(pd["gear"][sl])
			var pk: Array = pd["pack"]
			for i in pk.size():
				if pk[i] != null:
					pk[i] = _fix_item(pk[i])
	time_of_day = float(d["time"])
	day = int(d["day"])
	var r: Array = d["respawn"]
	respawn_point = Vector3(r[0], r[1], r[2])
	has_bed_respawn = bool(d["has_bed"])
	kills = int(d.get("kills", 0))
	tidy_quest_items()
	inventory_changed.emit()
	equipment_changed.emit()
	stats_changed.emit()
	resources_changed.emit()
	quest_changed.emit()
	return d["world"]

## JSON turns ints into floats; normalise item dictionaries.
func _fix_item(it) -> Variant:
	if it == null:
		return null
	var o: Dictionary = it.duplicate(true)
	o["rarity"] = int(o["rarity"])
	o["count"] = int(o.get("count", 1))
	o["value"] = int(o["value"])
	if o.has("dmg"):
		o["dmg"] = [int(o["dmg"][0]), int(o["dmg"][1])]
	if o.has("armor"):
		o["armor"] = int(o["armor"])
	for m in o["mods"]:
		o["mods"][m] = int(o["mods"][m])
	if o.has("req"):
		for s in o["req"]:
			o["req"][s] = int(o["req"][s])
	return o

func _fix_items(arr: Array) -> Array:
	var out := []
	for it in arr:
		out.append(_fix_item(it))
	return out

# ---------------------------------------------------------------- UI theme helpers
var _fonts := {}
func font(which: String) -> Font:
	if _fonts.has(which):
		return _fonts[which]
	var path = {"title": "res://assets/fonts/cinzel_Cinzel.ttf", "body": "res://assets/fonts/alegreyasans_AlegreyaSans-Regular.ttf", "bold": "res://assets/fonts/alegreyasans_AlegreyaSans-Bold.ttf"}[which]
	var f: Font = load(path)
	if which == "title":
		var fv := FontVariation.new()
		fv.base_font = f
		fv.variation_opentype = {"wght": 700}
		f = fv
	_fonts[which] = f
	return f

func panel_style(alpha: float = 0.94, border: Color = Color(0.72, 0.56, 0.3)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.055, alpha)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	sb.set_content_margin_all(10)
	return sb

func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 19
	t.set_stylebox("panel", "Panel", panel_style())
	t.set_stylebox("panel", "PanelContainer", panel_style())
	var bn := StyleBoxFlat.new()
	bn.bg_color = Color(0.2, 0.14, 0.09, 0.95)
	bn.border_color = Color(0.62, 0.47, 0.25)
	bn.set_border_width_all(2)
	bn.set_corner_radius_all(4)
	bn.set_content_margin_all(8)
	var bh := bn.duplicate() as StyleBoxFlat
	bh.bg_color = Color(0.32, 0.22, 0.12, 0.98)
	bh.border_color = Color(0.95, 0.77, 0.4)
	var bp := bn.duplicate() as StyleBoxFlat
	bp.bg_color = Color(0.13, 0.09, 0.06, 1)
	var bd := bn.duplicate() as StyleBoxFlat
	bd.bg_color = Color(0.14, 0.12, 0.1, 0.7)
	bd.border_color = Color(0.35, 0.3, 0.24)
	for cls in ["Button", "OptionButton"]:
		t.set_stylebox("normal", cls, bn)
		t.set_stylebox("hover", cls, bh)
		t.set_stylebox("pressed", cls, bp)
		t.set_stylebox("disabled", cls, bd)
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_color("font_color", cls, Color(0.95, 0.88, 0.72))
		t.set_color("font_hover_color", cls, Color(1, 0.95, 0.8))
		t.set_color("font_disabled_color", cls, Color(0.5, 0.47, 0.42))
	t.set_color("font_color", "Label", Color(0.93, 0.88, 0.78))
	t.set_color("default_color", "RichTextLabel", Color(0.93, 0.88, 0.78))
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	t.set_font_size("normal_font_size", "RichTextLabel", 18)
	t.set_font_size("bold_font_size", "RichTextLabel", 19)
	var tp := panel_style(0.97)
	tp.set_content_margin_all(8)
	t.set_stylebox("panel", "TooltipPanel", tp)
	t.set_color("font_color", "TooltipLabel", Color(0.93, 0.88, 0.78))
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(0.25, 0.19, 0.12)
	sl.set_content_margin_all(3)
	sl.set_corner_radius_all(3)
	t.set_stylebox("slider", "HSlider", sl)
	var gr := StyleBoxFlat.new()
	gr.bg_color = Color(0.85, 0.65, 0.3)
	gr.set_corner_radius_all(3)
	gr.set_content_margin_all(3)
	t.set_stylebox("grabber_area", "HSlider", gr)
	t.set_stylebox("grabber_area_highlight", "HSlider", gr)
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.05, 0.04, 0.03, 0.9)
	pbg.border_color = Color(0.45, 0.35, 0.2)
	pbg.set_border_width_all(1)
	pbg.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", pbg)
	return t

# ---------------------------------------------------------------- storage chests
## Move inventory slot `inv_idx` into the first free slot of a chest's item array.
func chest_store(items: Array, inv_idx: int) -> bool:
	var it = inventory[inv_idx]
	if it == null:
		return false
	if base_of(it).get("stackable", false):
		for i in items.size():
			if items[i] != null and items[i]["base"] == it["base"]:
				items[i]["count"] = int(items[i]["count"]) + int(it.get("count", 1))
				inventory[inv_idx] = null
				inventory_changed.emit()
				return true
	for i in items.size():
		if items[i] == null:
			items[i] = it
			inventory[inv_idx] = null
			inventory_changed.emit()
			return true
	notify.emit("The chest is full.", Color(1, 0.5, 0.4))
	return false

## Move chest slot `idx` back into the pack.
func chest_take(items: Array, idx: int) -> bool:
	var it = items[idx]
	if it == null:
		return false
	if add_item(it):
		items[idx] = null
		inventory_changed.emit()
		return true
	return false

func sell_value(it: Dictionary) -> int:
	var v := int(base_of(it).get("value", 5))
	v = int(v * [1.0, 1.8, 3.0, 6.0][int(it.get("rarity", 0))] * 0.28)   # v0.8: traders pay less (was 0.4)
	return max(v * int(it.get("count", 1)), 1)

func buy_value(it: Dictionary) -> int:
	var v := int(base_of(it).get("value", 5))
	return int(v * [1.0, 1.8, 3.0, 6.0][int(it.get("rarity", 0))] * 1.2) * int(it.get("count", 1))

## v0.15: chests a Homestead workbench can craft from (set when its window opens).
var craft_storage: Array = []

func avail(base_id: String) -> int:
	var n := count_item(base_id)
	for arr in craft_storage:
		for it in arr:
			if it != null and it["base"] == base_id:
				n += int(it.get("count", 1))
	return n

## Removes n of an item: pack and belt first, then the workbench's chests.
func take(base_id: String, n: int) -> bool:
	if avail(base_id) < n:
		return false
	while n > 0 and count_item(base_id) > 0:
		remove_one(base_id)
		n -= 1
	for arr in craft_storage:
		for i in arr.size():
			while n > 0 and arr[i] != null and arr[i]["base"] == base_id:
				arr[i]["count"] = int(arr[i].get("count", 1)) - 1
				n -= 1
				if int(arr[i]["count"]) <= 0:
					arr[i] = null
	inventory_changed.emit()
	return true

## v0.14: belt and hotbar from a save or character file (older files have neither).
func load_belt_hotbar(d: Dictionary) -> void:
	belt = _fix_items(d.get("belt", [])) if d.get("belt") is Array else []
	belt.resize(BELT_SIZE)
	hotbar = DEFAULT_HOTBAR.duplicate()
	var hb = d.get("hotbar")
	if hb is Array and hb.size() == hotbar.size():
		for i in hb.size():
			var id := str(hb[i]) if hb[i] != null else ""
			if id == "" or BASES.has(id) or Hero.ABILITIES.has(id):
				hotbar[i] = id
