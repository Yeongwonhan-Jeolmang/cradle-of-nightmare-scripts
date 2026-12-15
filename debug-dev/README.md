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

The first run copies the game's `Data` folder into `work\` and runs everything
there, so your game folder is never written to (the tests create and delete
`ModToggles.dat`). It works with a game that already has the mods installed:
script slots named like the mods are skipped.

## Running

```
cd emu
ruby run_all.rb          (summary: one line per test)
ruby run_all.rb -v       (also the checks that failed)
ruby blood_test.rb       (one test, with every mod)
ruby standalone.rb ..\..\scripts\GodMode.rb   (one test, with only the mods listed)
```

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
| `emu/sweep_test.rb` | Performance sweep: Route Finder arrow, Charge Warning labels, Boss Tracker list, Backlog blocking other hotkeys |
| `emu/anysanity_test.rb` | Any-Sanity Encounters (skipped if `AnySanityEncounters.rb` isn't in the mods folder) |

## Screenshots

The stand-in records every drawing call, and `render_ui.py` turns that into a
PNG using the game's window skin and font from your game folder.

```
cd emu
set SCENE=fang
ruby ui_new.rb                                       (writes ..\out\ui_fang.json)
python render_ui.py ..\out\ui_fang.json ..\out\fang.png
```

Any test can do the same: call `dump_windows(File.join(Cfg::OUT, 'name.json'), 'map')`
after building a screen, then render that file.
`ui_newmods.rb` does this for the Message Backlog, Route Finder and Bestiary (`SCENE` = `backlog`, `route`, `route_rooms` or `bestiary`).

## Data tools

Used to find switches, variables, item sources and so on. Output goes to `out\`.

| Command | What it does |
|---|---|
| `ruby tools/dumpall.rb` | Every map event and common event as readable text: `out/events.txt` |
| `ruby tools/trace.rb V73 S76 I253` | Everywhere a variable (V), switch (S) or item (I) is set, checked or gates an event page |
| `ruby tools/where.rb 137 175` | A map's name, area and nearest flower baskets |
| `ruby tools/sources.rb` then `ruby tools/gen_collection.rb` | Where every item comes from, and the Collection Tracker's data block |
| `ruby tools/gen_routes.rb` then `ruby tools/gen_bestiary.rb` | Rebuild the Route Finder's doors and the Bestiary's enemies from the game data and write them into those scripts (`--no-write`: only to `out\`) |
| `bash tools/evc.sh 136 105` | One event, compact (needs `events.txt`; bash only, e.g. Git Bash) |
| `ruby tools/patch2.rb <in> <out> "Slot" file.rb ...` | Build a Scripts.rvdata2 with scripts inserted above Main |
| `ruby tools/replace_slot.rb <in> <out> "Slot" file.rb ...` | Replace scripts in their existing slots, keeping the load order (for updating `Scripts.rvdata2`) |
| `ruby tools/find.rb Eye of Narora` | Every enemy, item, skill, state, room and line of event text matching the text |
| `ruby tools/enemy.rb 273` (or a name) | One enemy: stats, actions and when it uses them, weak points, immunities, drops, where it's fought |
| `ruby tools/route.rb 106 376` | The shortest walk between two rooms, door by door, with what each door needs |
| `ruby tools/map.rb 107 out/apt.png --exits "43,11,stuck door"` | A picture of a room with your markers; `--exits` labels every door (see the top of `map.rb` for options) |

`find.rb`, `enemy.rb`, `route.rb` and `map.rb --exits` read `out/events.txt`, so run
`dumpall.rb` once first. `map.rb` uses the game's own tilesets, sprites and font
from your game folder (through `map_export.rb` and `render_map.py`).

`data/worldmap.json` (rooms, areas, connections and baskets) is used by
`where.rb`, `sources.rb` and the tools above for English room names.

## Checks and benchmarks

| Command | What it does |
|---|---|
| `ruby tools/check_ruby19.rb` | Finds syntax and methods the game's Ruby (1.9.2) doesn't have; the tests run on modern Ruby and won't catch them |
| `ruby tools/check_pack.rb` | Is every mod inside `..\Scripts.rvdata2` the same as its .rb file (a pack not rebuilt after a change installs the old script) |
| `ruby tools/sync_shared_ui.rb` | Are the copies of the shared tracker window code the same in every script (`--write` copies the first one into the others) |
| `ruby emu/bench_map.rb` (and `--none`) | Time per map frame with all mods, and with none for comparison |
| `ruby emu/bench_screens.rb` | How much every mod screen draws when it opens, changes tab and moves the cursor |
