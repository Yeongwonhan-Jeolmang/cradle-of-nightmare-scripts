# Cradle of Nightmare mod tests

The setup used to test the mods without opening the game. It loads the game's
real script list and database into a stand-in for the RPG Maker engine (no
graphics or sound), adds the mods, and then checks what they do: hotkeys,
screens, settings, and each mod's actual effect on real maps and events.

It is not the real engine. Passing tests mean the mods load, don't crash and
behave right in these situations, not that every in-game case works.

## What you need

- **Ruby 3.x** (on Windows: RubyInstaller, https://rubyinstaller.org)
- Your **Cradle of Nightmare game folder** (v3.0.0 + English patch)
- Optional, for screenshots and map pictures: **Python 3** with **Pillow** (`pip install pillow`)

## Setup

1. Put the game folder next to this README and name it `game`, or set
   `CON_GAME` to where it is (PowerShell: `$env:CON_GAME = "C:\Games\Cradle of Nightmare"`;
   Command Prompt: `set CON_GAME=C:\Games\Cradle of Nightmare`; `setx` instead keeps it for new terminals).
2. The tests use the mod `.rb` files in the repo's `scripts` folder. To test
   others, set `CON_MODS` to their folder the same way.
   The developer tools are read from the repo's `dev` folder (`CON_DEV` to use another).
   The katana mod is read from `modded-weapons\Katana.rb` (`CON_KATANA` to use another). Its test checks its sounds and pictures against the game's `Audio\SE` and `Graphics\Animations` folders (`CON_SE` and `CON_ANIMS` if those are elsewhere).

The first run copies the game's `Data` folder into `work\` and runs everything
there, so your game folder is never written to (the tests create and delete
`ModToggles.dat`). It works with a game that already has the mods installed:
script slots named like the mods are skipped.

## Running

```
cd emu
ruby run_all.rb          (summary: one line per test)
ruby run_all.rb -v       (also the checks that failed)
ruby run_all.rb -j 4     (4 tests at a time; the default is one per CPU core, -j 1 runs them one by one)
ruby blood_test.rb       (one test, with every mod)
ruby standalone.rb ..\..\scripts\GodMode.rb   (one test, with only the mods listed)
ruby integration.rb ..\..\Scripts.rvdata2     (the whole game from a built pack instead of the scripts folder)
```

`run_all.rb` runs several tests side by side, each in its own folder under `work\`
(`job1`, `job2` ...), all reading one copy of the game's Data. The results print in
the same order every time. Set `CON_JOBS` to change the default number at once.
On Linux and macOS it also loads the game's scripts once and starts each test as a
copy of itself, which saves about half a second per test; on Windows (or with
`CON_NO_PRELOAD=1`) each test loads the game itself as before.

Most tests take mod files as arguments the same way (`ruby blood_test.rb ..\..\scripts\StealthMode.rb`);
with none it loads every mod in the `scripts` folder.

`run_all.rb` runs the whole game with all mods, all mods together, every mod
alone, and every `*_test.rb`. It exits with 0 when everything passes.

| File | What it covers |
|---|---|
| `config.rb` | Paths (game, mods, work folder) and the mod slot order |
| `emu/rgss_stub.rb`, `emu/full_stub.rb` | The stand-in engine |
| `emu/harness.rb` | Shared test setup: loads the game's scripts, then the mods; `check`, `finish`, key presses |
| `emu/load_all.rb` | Loads the full script list like Game.exe (mods inserted above Main) |
| `emu/integration.rb` | Whole game: Mod Menu contents, options, saved settings, hotkeys |
| `emu/standalone.rb` | Every mod's hotkeys, screens and settings |
| `emu/partial_test.rb` | Mod Menu with only some mods installed |
| `emu/blood_test.rb` | Stealth Mode vs. the boiling blood puddles |
| `emu/elev_test.rb` | Elevator Sound Fix |
| `emu/godmode_electro_test.rb` | God Mode vs. the Corridor electrocution |
| `emu/godmode_mouth_test.rb` | God Mode vs. the chewing mouths in the floor (Big Public Bathroom) |
| `emu/loadouts_test.rb` | Equipment Loadouts: sets switch with nothing lost, missing items, HP kept, spells, menu and hotkey |
| `emu/meters_test.rb` | God Mode vs. the Horror, Blight and Stumble bars and leech jars |
| `emu/mimic_test.rb` | God Mode vs. mimic grabs |
| `emu/insect_trap_test.rb` | God Mode vs. the lightning trap on the Floor of Bone-Bound Insects |
| `emu/charge_layout_test.rb` | Charge Warning labels: drawn on top, on screen, not on each other or on menus |
| `emu/soul_test.rb` | Soul Editor |
| `emu/souls_giver_test.rb` | Item Giver's boss-soul setting |
| `emu/tp_route_test.rb`, `emu/tp_destinations_test.rb` | Flower Basket Teleport |
| `emu/trackers_test.rb` | Boss, Ending and Fang Yu trackers |
| `emu/madness_test.rb` | Boss Tracker hiding the after-madness bosses |
| `emu/trackers2_test.rb` | Questline Tracker, Ally Finder, Collection Tracker, Map Secrets |
| `emu/logic_test.rb` | Auto-Lantern, Freeze Enemies and Boss Tracker on raw game data |
| `emu/newmods_test.rb` | Message Backlog, Route Finder and Bestiary |
| `emu/effects_test.rb` | Item Effects and Turn Order |
| `emu/escape_test.rb` | Always Escape: escapes always work where the game allows them, and boss/story fights and the "No retreat" status still block them |
| `emu/dev_test.rb` | Developer tools: the warning, the menu, `DevToggles.dat`, and every tool. `ruby dev_test.rb all` runs it with every mod too, `core_last` with the tool files above `DevCore.rb`, `no_core` without it (`run_all.rb` does all of them) |
| `emu/katana_test.rb` | The katana mod: its data, every art against Raven of the Blade (costs, chains, the spell interrupt, Shadowfall needing Airborne), the Mikiri counter, the follow-up strikes, its animations (only the game's own pictures and sounds), the drop and old saves. `ruby katana_test.rb all` runs it with every mod too (`run_all.rb` does both) |
| `emu/sweep_test.rb` | Performance sweep: Route Finder arrow, Charge Warning labels, Boss Tracker list, Backlog blocking other hotkeys |
| `emu/anysanity_test.rb` | Any-Sanity Encounters (skipped if `AnySanityEncounters.rb` isn't in the mods folder) |

## Writing a test

Start the file with `require_relative 'harness'` and end it with `finish`.
The harness loads the game's scripts and the mods, then gives you:

| Helper | What it does |
|---|---|
| `check "name", condition` | Prints PASS or FAIL and counts failures |
| `finish` | Prints the summary; the exit code is 0 only if nothing failed |
| `press_vk(0x4C)`, `press_vk(0x10, 0x73)` | Presses Windows keys (here L, then Shift+F4) for one frame, on the map |
| `press_here(0x52)` | The same, without switching to the map first |
| `press_sym(:F7)` | Presses an RPG Maker key (`:C`, `:B`, `:F7` ...) |
| `map_scene` | Makes a map screen the current scene and returns it |
| `opened_by(:bestiary_check_open)` | Runs that map check and returns the class of the screen it opened (`Scene_Bestiary`) |
| `has('GodMode')` | Whether that mod was loaded (for tests that also run with only some mods) |

Name it `something_test.rb` and `run_all.rb` picks it up.
`emu/load_all.rb` loads the scripts the way Game.exe does without any test helpers:
`ruby load_all.rb` uses the `scripts` folder, `ruby load_all.rb ..\..\Scripts.rvdata2` a built pack.

## Screenshots

The stand-in records every drawing call. A screenshot script builds a screen
and saves those calls to `out\ui_<name>.json`, and `render_ui.py` turns that
into a PNG using the window skin and font from your game folder. Run these in `emu`:

| Command | Screens |
|---|---|
| `$env:SCENE = "fang"` then `ruby ui_new.rb` | `battle` (Damage Log and a Charge Warning label in a fight), `ending` (Ending Tracker), `fang` (Fang Yu Tracker) |
| `$env:SCENE = "bestiary"` then `ruby ui_newmods.rb` | `backlog`, `route` (Route Finder, Bosses tab), `route_rooms` (Rooms tab), `bestiary`, `effects` (Item Effects help boxes), `turnorder` (Turn Order panel), `turnorder_menu` (Turn Order with the battle menu open), `loadouts` (Equipment Loadouts), `loadouts_cmd` (with Equip / Save / Clear open), `gamemenu` (the game's menu with Loadouts) |
| `$env:SCENE = "menu"` then `ruby ui_dev.rb` | Developer tools: `warning`, `menu`, `inspector` (Event inspector), `browser` (switch & variable browser), `panels` (tile info, watch list, performance) |
| `ruby ui_scenes.rb ..\..\Scripts.rvdata2 menu` | `menu` (Mod Menu), `menu_missing` (with three mods not installed), `souls` (Soul Editor), `teleport` (Flower Basket Teleport), `giversouls` (Item Giver's Boss Souls tab), `tracker` (Boss Tracker), `bossdrops` (a boss's drops), `weak 78` (Enemy Weakness for enemy 78; any enemy id) |

`ui_scenes.rb` needs a built pack as its first argument; the others use the `scripts` and `dev` folders.
(Command Prompt: `set SCENE=fang` instead of `$env:SCENE = "fang"`.)

Then render the file it wrote (this needs the full game folder, `Graphics` included: the
colors, window frame and font all come from it):

```
python render_ui.py ..\out\ui_fang.json ..\out\fang.png
```

Any test can make its own: build the screen, call
`dump_windows(File.join(Cfg::OUT, 'name.json'), 'map')`, then render that file.
`'map'` puts a dimmed map behind the windows; give a picture's path instead to use that.

The stand-in uses `emu/skin.json` (the window skin's text colors) and `emu/widths.json`
(the font's letter widths, to measure text like the game does). The renderer finds the
game folder through `emu/paths.py` (same `CON_GAME` rule as `config.rb`).
`emu/render.py` is an older battle-screen renderer for a recording format nothing here writes any more.

## Data tools

For finding switches, variables, item sources, routes and so on. Run them from
this folder (`debug-dev`); output goes to `out\`.

Several tools read `out\events.txt`, so run this once first (and again after a game update):

```
ruby tools/dumpall.rb
```

It writes every map event and common event as readable text: one block per event page
with its conditions, then every command.

### Looking things up

| Command | What it shows |
|---|---|
| `ruby tools/find.rb Eye of Narora` | Every enemy, item, weapon, armor, skill, state, actor, troop, map and common event whose name matches, then matching lines of event text and dialogue. Any language, any case. `-n 50` shows up to 50 text hits (default 15) |
| `ruby tools/enemy.rb 273` or `ruby tools/enemy.rb "Union Marks"` | One enemy by id or (part of) its name: stats, actions and when it uses them, weak points, immunities, drops, and every fight it's in with where it happens |
| `ruby tools/trace.rb V73 S76 I253` | Every place a variable (V), switch (S) or item (I) is set, checked or needed by an event page, with the nearest line of dialogue. Give as many as you like |
| `ruby tools/where.rb 137 175` | Each map's name, area and the nearest flower baskets |
| `ruby tools/route.rb 106 376` | The shortest walk from the first room to the nearest of the others (`ruby tools/route.rb 106 376 377`), door by door, with the tile you leave from and any switch or item a door needs. On foot only, no flower-basket travel |
| `bash tools/ev.sh 136 105` | Every page of one event (map 136, event 105) from `events.txt`. Add a number to cap the lines: `bash tools/ev.sh 136 105 300` |
| `bash tools/evc.sh 136 105` | The same, compact: conditions and commands, plus only the first line of each message. Cap: `bash tools/evc.sh 136 105 80` (default 150) |

`ev.sh` and `evc.sh` need bash (Git Bash on Windows).

### Map pictures

```
ruby tools/map.rb MAP OUT.png [options] ["x,y,label[,color]" ...]
```

Draws a room with the game's own tiles and sprites, plus your markers. Each
`"x,y,label"` puts a marker with that label on the tile; colors are `#7dff7d` (green),
`#ffd84a` (yellow), `#ff5a5a` (red, the default) or `#aaaaaa` (grey).

| Option | What it does |
|---|---|
| `--exits` | Marks every door and transfer with where it leads (needs `events.txt`) |
| `--title "text"` | The title bar text (default: the room's English name) |
| `--crop x0,y0,x1,y1` | Only that part of the map, in tiles |
| `--scale 0.8` | Shrinks the picture |
| `--arrow x0,y0,x1,y1` | Draws an arrow between two tiles (repeat it for more) |

Example: `ruby tools/map.rb 107 out/apartment.png --exits "43,11,stuck door,#ffd84a"`

It needs Python 3 with Pillow; set `PYTHON` if yours isn't called `python`.
It runs two helpers for you, which you only need when scripting the renderer yourself:
`ruby tools/map_export.rb 107 [108 ...]` writes `out/maps/map107.json` (tiles and event graphics),
and `python tools/render_map.py out/maps/map107.json out.png [annotations.json]` draws it.

### Generating the trackers' data

Route Finder, Bestiary and Collection Tracker carry data worked out from the game files.
After a game update, rebuild it:

| Command | What it does |
|---|---|
| `ruby tools/gen_routes.rb` | Rooms, doors with the game's own conditions, bosses and baskets, written into `scripts/RouteFinder.rb` (and `out/routes.json`, `out/route_data.rb`). Reads `data/worldmap.json` and `scripts/BossTracker.rb` |
| `ruby tools/gen_bestiary.rb` | Every enemy with its souls, drops and rooms, written into `scripts/Bestiary.rb` (and `out/bestiary_data.rb`). Run `gen_routes.rb` first: it uses `out/routes.json` |
| `ruby tools/sources.rb` then `ruby tools/gen_collection.rb` | Where every item comes from (`out/sources.dump`), then the Collection Tracker's lists in `out/collection_data.rb` |

Add `--no-write` to `gen_routes.rb` or `gen_bestiary.rb` to only write the files in `out\`.
Only the data part of those scripts is replaced; the code around it stays.
`gen_collection.rb` doesn't change the script: paste `out/collection_data.rb` over the block
in `scripts/CollectionTracker.rb` that starts at `# [name, [weapon ids, every upgrade level], where to get it]`
and ends with the `KEY_ITEMS` list.

`data/worldmap.json` (rooms, areas, connections and baskets) gives `where.rb`, `sources.rb`,
`gen_routes.rb` and the tools above their English room names.

### Your own lookups

`tools/load.rb` loads the game's data files. It's what every tool above starts with,
and handy for quick questions:

```
ruby -r ./tools/load -e "e = db('Enemies')[273]; puts u(e.iv(:name)), e.iv(:params).inspect"
```

`db("Enemies")` loads `Data/Enemies.rvdata2` once (any data file works the same way),
`.iv(:name)` reads a field, `u(text)` fixes the text encoding, `rload(path)` loads any `.rvdata2` file,
and `room_name(107)` gives a map's English name.

## Building Scripts.rvdata2

| Command | What it does |
|---|---|
| `ruby tools/replace_slot.rb IN.rvdata2 OUT.rvdata2 "God Mode" ..\scripts\GodMode.rb [...]` | Replaces scripts in their existing slots, so the load order stays the same. Use this to update the pack |
| `ruby tools/patch2.rb IN.rvdata2 OUT.rvdata2 "God Mode" ..\scripts\GodMode.rb [...]` | Inserts scripts above Main (removing any slot with the same name first). Use this to add a new mod |

Give as many `"Slot name" file.rb` pairs as you like. Slot names are the ones in `config.rb`.
For example, after changing two mods:

```
ruby tools/replace_slot.rb ..\Scripts.rvdata2 ..\Scripts.new.rvdata2 "Boss Tracker" ..\scripts\BossTracker.rb "Mod Menu" ..\scripts\ModMenu.rb
```

then check the new pack and replace the old one with it.

## Checks and benchmarks

Run the checks before pushing; each exits with 0 when everything is fine.

| Command | What it does |
|---|---|
| `ruby tools/check_ruby19.rb` | Finds syntax and methods the game's Ruby (1.9.2) doesn't have; the tests run on modern Ruby and won't catch them. Give file names to check only those |
| `ruby tools/check_pack.rb` | Is every mod inside `..\Scripts.rvdata2` the same as its .rb file (a pack not rebuilt after a change installs the old script). Give another pack's path to check that one |
| `ruby tools/sync_shared_ui.rb` | Are the copies of the shared tracker window code the same in every script. `--write` copies the first one into the others; `--write --from RouteFinder` copies that script's version instead |
| `ruby emu/bench_map.rb` | Time per map frame on five busy maps with all mods. `--none` runs it with no mods to compare; with `$env:ON = "1"` first, Freeze Enemies and Stealth Mode are switched on. Compare the two runs: times are for modern Ruby, the game's is slower |
| `ruby emu/bench_screens.rb` | How much every mod screen draws when it opens, changes tab and moves the cursor. Hundreds of `draw_text` calls in one step is what stutters in the game |
