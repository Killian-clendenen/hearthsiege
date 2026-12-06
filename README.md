# Hearthsiege

*Defend the vale. Build a home.*

A Dungeon Siege-style action RPG vertical slice with a home-building system, made in **Godot 4.7.2** (GDScript, Forward+ renderer, Jolt physics).
Lead a small party through a wolf-infested forest, a goblin camp and a crypt, loot gear, level skills by using them, and build and furnish your own house in the village of Hearthvale.

![Title screen](docs/01_title.png)

| | |
|---|---|
| ![Forest road](docs/12_forest_road.png) | ![Building a house](docs/06_build_ghost_valid.png) |
| ![Boss fight](docs/10_boss.png) | |

## Features

- **Party combat**: you plus Bryn (axe & shield tank) and Elara (mage who heals and throws fireballs). Formations (Wedge / Line / Column) and stances (Aggressive / Defensive / Passive).
- **Use-based skills**: no classes. Melee, Ranged, Combat Magic and Nature Magic improve as you use them.
- **Loot & gear**: rarity-coloured drops, 6 equipment slots, shops, a crafting bench.
- **Quest chain**: clear the goblin camp (Chieftain Grub), build a home, then descend into Hollowmere Crypt for the Bone Warden boss.
- **Home building**: walls, windows, doors, floors, roofs, stairs and an upper floor, with live validity checking. Furniture includes a bed (sleep until morning, sets respawn), a storage chest (24 slots), fireplace, crafting bench and decorations.
- Day/night cycle, minimap + world map, save/load, settings with graphics presets, music and sound effects.

It is a vertical slice: one region, one dungeon, one boss.

## Download and play (Windows)

1. Go to the [**Releases**](../../releases/latest) page and download `Hearthsiege-win64.zip`.
2. Unzip it and run `Hearthsiege.exe` (one file, game data embedded). Needs Windows 10/11 64-bit and a Vulkan-capable GPU. If it runs slowly, pick **Low** in Settings.
3. Windows **SmartScreen** will likely warn ("Windows protected your PC") because the exe isn't code-signed. Click **More info → Run anyway**.

Saves and settings live in `%APPDATA%\Godot\app_userdata\Hearthsiege\`.

## Controls

| Action | Keys |
|---|---|
| Move | Left-click ground (hold to keep walking) or **W A S D** |
| Attack | Left-click an enemy |
| Interact (talk, pick up, open, chop, mine) | Left-click it, or **F** for the nearest thing |
| Cast selected spell | Right-click (at the cursor) |
| Abilities / potions | **1** Power Strike, **2** Volley (needs a crossbow), **3** Fireball, **4** Healing Light, **5** health potion, **6** mana potion |
| Show all loot names | **Alt** |
| Camera | **Q / E** or middle-mouse drag to orbit, mouse wheel to zoom |
| Party | **G** cycle formation, **T** cycle stance |
| Windows | **I** / **Tab** inventory, **K** character, **J** quests, **M** map, **Esc** pause |
| Save / load | **F5** quick save, **F9** quick load (autosave every 3 min and when you sleep) |
| Build mode | **B** toggle; left-click place; right-click or **X** remove (full refund); **R** rotate; **PgUp/PgDn** upper/ground floor; **1-8** pick piece |

Getting started: New Game → talk to Elder Maren (the "!" by the big house) for your quests. Build on the gold-outlined plot east of the village square. Wood comes from clicking trees, stone from big rocks, or buy both from Tobin the Trader.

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
  assets/    models, textures, audio, fonts (all CC0, see CREDITS.txt)
  tests/     automated gameplay tests (excluded from exports)
  probe/     dev-only script checkers (excluded from exports)
scripts/     test.sh, export_windows.sh
docs/        README screenshots
```

### Run the automated tests

The tests run the game headless with `--test`. Use the helper (set `GODOT` to your Godot 4.7.2 binary, or have `godot` on your PATH):

```bash
GODOT=/path/to/Godot_v4.7.2-stable ./scripts/test.sh
```

It prints `== RESULT: 54 passed, 0 failed ==` when everything is fine. Other useful flags (after `--`): `--play` (skip the title), `--gfx=N` (graphics preset), `--fps`.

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
All assets are CC0 or open licensed; see [CREDITS.txt](CREDITS.txt).
