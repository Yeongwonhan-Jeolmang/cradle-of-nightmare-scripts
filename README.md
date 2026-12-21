# cradle-of-nightmare-scripts

Ruby (RGSS3) scripts for **Cradle of Nightmare** that make the game easier or completely effortless: cheats like God Mode and One-Hit Kill, quality-of-life tools like fast travel and an item giver, extra battle information, and trackers for bosses, endings, questlines, collectibles, summonable allies and map secrets.

- **35 scripts**, each works **on its own** in any combination.
- An optional **Mod Menu** (press **M**) to switch every mod and its options in-game.
- **F-key hotkeys** that work with or without the menu.

> Made for **Cradle of Nightmare v3.0.0 with the English patch** (RPG Maker VX Ace). Other versions may use different switches and variables.

---

## Contents

- [Installing](#installing)
- [Hotkeys](#hotkeys)
- [Mod Menu](#mod-menu)
- [Scripts](#scripts)
- [Ending requirements](#ending-requirements)
- [Configuring without the menu](#configuring-without-the-menu)
- [Developer tools](#developer-tools)
- [Kuroha (katana)](#kuroha-katana)
- [Troubleshooting](#troubleshooting)
- [License](#license)

---

## Installing

There are two ways. The quick one needs no editor and installs every mod at once; the other lets you pick which mods you want.

**Back up `Data/Scripts.rvdata2` first**, so you can undo everything by copying it back.

### Quick: the whole pack

1. Download [`Scripts.rvdata2`](Scripts.rvdata2) from this repository.
2. Copy it into the game's `Data` folder (next to `Game.exe`), replacing the file there.
3. Start the game from `Game.exe`.

This gives you all 35 mods with the Mod Menu (press **M**), where you can switch off the ones you don't want. It doesn't include the [developer tools](#developer-tools) or [Kuroha](#kuroha-katana); add those with the editor if you want them.

### Pick your own: the editor

You need the **RPG Maker VX Ace** editor. The game ships with a project file, so double-click **`Game.rvproj2`** in the game folder to open it.

1. Open the **Script Editor** (F11 in the editor).
2. Scroll to the bottom of the list on the left. For each script you want:
   - right-click **Main** → **Insert**,
   - give the new slot a name (e.g. `God Mode`),
   - open the matching file from [`scripts/`](scripts) and paste its whole contents into the slot.
3. If you use [`ModMenu.rb`](scripts/ModMenu.rb), make it the **last** slot, directly above **Main**.
4. Click **OK**, save the project (Ctrl+S), and start the game from `Game.exe`.

Order doesn't matter for the other scripts.

### Uninstalling

Restore your backed-up `Scripts.rvdata2`, or delete a script's slot in the Script Editor.
Mod settings are saved in `ModToggles.dat` in the game folder; delete it to reset every setting.

---

## Hotkeys

| Key | Without Shift | With Shift |
|---|---|---|
| **F3** | Item Giver | Boss Tracker |
| **F4** | Stealth Mode on/off | Freeze Enemies on/off |
| **F7** | God Mode on/off | Ending Tracker |
| **F8** | One-Hit Kill on/off | Fang Yu Tracker |
| **F11** | Flower Basket Teleport | Soul Editor |
| **M** | Mod Menu | — |
| **J** | Questline Tracker | — |
| **I** | Collection Tracker | — |
| **U** | Ally Finder | — |
| **H** | Map Secrets | — |
| **L** | Message Backlog | — |
| **R** | Route Finder | — |
| **B** | Bestiary | — |
| **O** | Equipment Loadouts | — |

- A hotkey only works if its script is installed.
- God Mode, One-Hit Kill, Stealth Mode and Freeze Enemies show a short on/off banner.
- Screens such as the Item Giver, Teleport and the trackers open on the map, but not during cutscenes or conversations.
- The Mod Menu's **Hotkeys** setting turns all of these hotkeys off, if you'd rather use only the menu.
- The Mod Menu lists every mod even if you didn't install it. A mod whose script is missing shows greyed out as **not installed**. Selecting it does nothing, and the menu saves no settings for it.

---

## Mod Menu

[`ModMenu.rb`](scripts/ModMenu.rb) adds one screen for every installed mod.

| Key | Action |
|---|---|
| Enter | Switch the selected mod on/off, or open a tool |
| → or Shift | Open that mod's options (mods marked **›**) |
| Esc | Back / close |

- Only installed mods are listed.
- Settings are saved in `ModToggles.dat`, so they're the same in every save file and survive restarts.
- With the menu installed, **Keep Souls, Free Skills, Free Costs, Infinite Items and Infinite Flasks start off** until you switch them on. Without the menu they're on as soon as they're installed.

---

## Scripts

### Cheats

| Script | What it does | Menu options |
|---|---|---|
| [God Mode](scripts/GodMode.rb) · F7 | No damage and no harmful statuses for your party. The Horror, Blight and Stumble bars never fill, so no horror stagger, no blight knock-back and no slipping or falling. | Block MP damage · Block TP damage · No horror build-up · No blight build-up · No stumbling · Survive trap & horror deaths (off by default; some story events kill you on purpose; also stops the max-Horror stagger and trap loops like the Corridor's electricity; a trap that throws you off a ledge first puts you back where you stood; the chewing mouths in the floor just spit you out) · On/off banner |
| [One-Hit Kill](scripts/OneHitKill.rb) · F8 | Your attacks defeat enemies in one hit. | Never miss · On/off banner |
| [Keep Souls](scripts/KeepSouls.rb) | You don't drop your souls when you die. | — |
| [Always Escape](scripts/AlwaysEscape.rb) | Escaping from a battle always works. Fights where the game doesn't let you run (bosses, story fights, the "No retreat" status) stay as they are. | — |
| [Free Skills](scripts/FreeSkills.rb) | Skills and spells cost nothing. | No MP cost · No TP cost |
| [Free Costs](scripts/FreeCosts.rb) | Shops, crafting and soul payments are free. | Free shops · Free crafting · Free soul costs in events |
| [Infinite Items](scripts/InfiniteItems.rb) | Items aren't used up. | Usable items · Ammo |
| [Infinite Flasks](scripts/InfiniteFlasks.rb) | Cordyceps flasks are never used up. | — |
| [Spell Memory](scripts/SpellMemory.rb) | Every learned spell is usable without memorizing it. | All spells in battle · Unlimited memory slots |
| [No Sanity Loss](scripts/NoSanityLoss.rb) | Sanity doesn't drop, except where the story depends on it. | From events & enemies · Spread Madness cost · Item costs |

### Exploring

| Script | What it does | Menu options |
|---|---|---|
| [Stealth Mode](scripts/StealthMode.rb) · F4 | Enemies don't notice you (the game's own stealth, with no time limit). Tiles where the game always reveals you still do. Blood puddles don't stagger you or break stealth. | Game's sneaking state · Enemies can't bump into you · Ignore blood puddles · On/off banner |
| [Freeze Enemies](scripts/FreezeEnemies.rb) · Shift+F4 | Enemies on the map stop moving entirely. Walking into one still starts the fight; cutscenes still move them. | — |
| [Auto-Lantern](scripts/AutoLantern.rb) | In the 12 dark areas where the lantern works, fire-fearing enemies always flinch and can't start a fight. No lantern or D press needed. | Hide the flinch animation |
| [Flower Basket Teleport](scripts/BasketTeleport.rb) · F11 | Travel to any flower basket you've unlocked, from anywhere. Runs the game's own fast-travel steps, so music, weather, overlays and the sanity display reset just as they would via the world map. | — |
| [Item Giver](scripts/ItemGiver.rb) · F3 | Give yourself any item, sorted by type. Boss souls have their own tab (nothing in the story checks for them). Other story-critical and key items are excluded so they can't break the game. | Boss souls |
| [Soul Editor](scripts/SoulEditor.rb) · Shift+F11 | Add, remove or set your souls by any amount. Type the number or change it digit by digit; a preview shows the result first. Capped at the game's maximum of 9,999,999. | — |
| [Equipment Loadouts](scripts/EquipmentLoadouts.rb) · O | Save up to 6 gear sets (weapon, off-hand, head, body, gloves, accessories, outerwear and your memorized spells) and switch to one in one go. Also in the game's menu, below Equip. Anything no longer in your bag stays as it is and is listed as missing; your HP and MP don't drop from the swap. Kept in your save. | Switch spells too · In the game menu · Number of loadouts (4/6/8/10) |

### Battle info

| Script | What it does | Menu options |
|---|---|---|
| [Enemy HP Display](scripts/EnemyHPDisplay.rb) | HP numbers inside enemy HP bars and on the boss bar. Numbers shrink or shorten to fit; in boss fights the other bars move clear of the boss bar. | Number style · Boss bar number · Boss bar number style · Show bars the game hides · Keep clear of the boss bar |
| [Enemy Weakness Display](scripts/EnemyWeakness.rb) | While targeting, shows what the enemy is weak to, resists and is immune to, its physical/magic damage reduction, and its status immunities. | — |
| [Charge Warning](scripts/ChargeWarning.rb) | When an enemy winds up (gold action gauge), names the windup and the attack coming, e.g. *Powerful Windup: Gunfire Barrage*. | Also show spells being cast |
| [Damage Log](scripts/DamageLog.rb) | Lists your last hits: damage (★ = critical), skill, target, damage type, and the weakness/resistance multiplier the game applied. | Include hits you take · Hits shown (4/6/8/10) |
| [Turn Order](scripts/TurnOrder.rb) | A panel in battle: who acts next and how soon (worked out from everyone's action gauge and speed, with spells being cast marked), and every status and buff with its turns left. It never covers an enemy, the boss HP bar or the battle menu (it moves beside them, and hides if there's no room). | Next actions · Status turns · Actions shown (4/6/8) |
| [Item Effects](scripts/ItemEffects.rb) · Shift | On any item, weapon or armour (menus, shops, equipment, battle items), Shift switches the help box from the description to the exact effects: heals and damage worked out for you, statuses with how long they last, buff sizes, resistances, immunities and the hidden effects in the game's notes. Shift again for the next page or back to the description. | Shift hint |

### Trackers

| Script | What it does |
|---|---|
| [Boss Tracker](scripts/BossTracker.rb) · Shift+F3 | All 71 main bosses plus 3 optional ones, by stage, with room and nearest flower basket. Ticked from the game's own records, so bosses beaten before installing count. A few bosses respawn and the game doesn't record them (Father of Absolution, most Mobile Execution Devices); the tracker remembers those wins itself from when it's installed. Shows the soul each boss drops; press Enter on a boss to see its other drops (reward and battle drops with chances). Shift hides beaten bosses. Bosses that only appear after the madness spreads stay hidden until you beat the Fly Hospitaller (`HIDE_UNTIL_MADNESS` in the script turns this off). |
| [Ending Tracker](scripts/EndingTracker.rb) · Shift+F7 | Which ending you can choose right now, and a checklist of what Day and Dusk still need, with your current Soul Sludge and boss-win count. |
| [Fang Yu Tracker](scripts/FangYuTracker.rb) · Shift+F8 | Where Fang Yu is now, the next step of her questline, and a 6-step checklist. Tells you where to find the Reading List she needs before her questline moves on. |
| [Questline Tracker](scripts/QuestlineTracker.rb) · J | The side questlines (Charred Skeleton, Raggy Vagrant, Arboress Witch, the ratmen, Lonely Moongazer, Raven of the Blade, Union Gunblade, Song Ziniao, the white-haired boy, the blue-haired girl, the poet, Luo-Qian and Fang Yu): where each one is now, the next step, and a checklist. Also lists the other people you can meet and whether you've met them. |
| [Collection Tracker](scripts/CollectionTracker.rb) · I | Weapons, catalysts, armor sets, clothing, accessories, off-hand items, spells and key items: which ones you have, and where to get the rest. Left/Right changes tab. |
| [Ally Finder](scripts/AllyFinder.rb) · U | Every boss fight with a White Sign summon: the ally, whether you've unlocked them, and what's still needed if not. |
| [Map Secrets](scripts/MapSecrets.rb) · H | What's still waiting on the current map: unopened chests, items, bodies to search, hidden passages and people with something new to say, nearest first. Enter marks the spot with an arrow. |
| [Route Finder](scripts/RouteFinder.rb) · R | The way to any boss, room or flower basket, room by room, from where you are and from the nearest unlocked basket. Doors are read from the game's events and checked against your save, so locked ones are avoided or named (missing key, boss not beaten, shortcut not opened). Enter puts an arrow over the next door until you arrive. |
| [Bestiary](scripts/Bestiary.rb) · B | Every enemy you've fought: battle picture, HP, souls, weaknesses and resistances, drops with chances, the rooms it's fought in, and how many you've defeated. Bosses beaten before installing count. Left/Right switches between bosses and enemies. |
| [Message Backlog](scripts/MessageBacklog.rb) · L | Read back the last 300 messages, with the speaker's face and name and the choices you picked. Opens even in the middle of a conversation. Kept in your save. |

### Bug fixes

| Script | What it does |
|---|---|
| [Elevator Sound Fix](scripts/ElevatorSoundFix.rb) | Fixes a bug in the game: two elevators (Basement Left Room going up, Specimen Tomb going down) never stop their rumbling sound, so it loops forever after the ride. Now it fades out when you arrive. No switch, since it only fixes a bug. |

### Mod Menu

| Script | What it does |
|---|---|
| [Mod Menu](scripts/ModMenu.rb) · M | One screen to switch every installed mod and its options, and open the tools. Shows each mod's hotkey. Install it last. |

---

## Ending requirements

These are the conditions the game itself checks (common event 250); the Ending Tracker shows your progress on each.

| Ending | Requirements |
|---|---|
| **Day** | Fang Yu found · Miriam's Humanity · Primordial Humanity · Primordial Abyss · the meridians destroyed (Inverted Room "Dark Room", Seaside Fortress Basement) · Soul Sludge 100+ |
| **Dusk** | Fang Yu never found · 60+ boss wins · Smoldering Petal \| Fang Yu defeated · Soul Sludge 200+ |
| **Night** | The default: open whenever Dusk isn't. |

Day and Dusk shut each other out: whichever you earn first stays. You choose your ending at the Common Factor, Beneath the Spiral of The End, after defeating the Beacon of The End.

---

## Configuring without the menu

Every script starts with a settings block you can edit in the Script Editor:

```ruby
module FreeCosts
  ENABLED = true
  FREE_SHOP_PRICES = true
  FREE_CRAFTING = true
  ...
```

- `ENABLED = false` turns a script off without removing it.
- Hotkeys are set by `TOGGLE_KEY` / `OPEN_KEY` (Windows virtual-key codes); set one to `nil` to remove that hotkey.
- When the Mod Menu is installed, anything changed in the menu takes priority over these values.

---

## Developer tools

> [!CAUTION]
> **These tools can be dangerous. They can BREAK YOUR SAVE or BREAK THE GAME ITSELF** (softlocks, skipped story events, quests that can no longer finish, crashes). **Only use them if you know what you are doing**, and back up your save files first.

The [`dev/`](dev) folder holds a separate developer menu for poking at the game while modding it. It isn't part of the script pack or `Scripts.rvdata2`, and it doesn't touch the Mod Menu or `ModToggles.dat` (its settings go in `DevToggles.dat`).

**Install:** add each file from [`dev/`](dev) as its own slot, below the other mods and directly above **Main**, in any order. `DevCore.rb` is required: without it the other files do nothing. Set `ENABLED = false` in `DevCore.rb` to switch it all off.

**Open:** **Num 0** (or **Shift+M** without a numpad). The first time each session, a warning asks you to confirm. Num Lock must be on.

| Key | Tool | Key | Tool |
|---|---|---|---|
| Num 1 | Event inspector | Num 7 | Take a snapshot |
| Num 2 | Tile info | Num 8 | Compare with the snapshot |
| Num 3 | Walk through walls | Num 9 | Event ids |
| Num 4 | Map warp (unused maps too) | Num + / − | Game speed up / down |
| Num 5 | Switch & variable browser | Num * | Pause |
| Num 6 | Watch list | Num / | Error log |
| Num . | Battler inspector (battle), reload changed mods (map) | | |

The menu also has: back to where you were, change log, start a battle (with its own music and background, leaving the story as it was, optionally with no rewards), run a common event, give anything, stats, statuses, meters, learn every skill, passability and region grids, performance panel, error catcher, reload mods and a Ruby console.

---

## Kuroha (katana)

A standalone mod in the [`modded-weapons/`](modded-weapons) folder: an endgame katana with Sekiro-style arts. It isn't part of the script pack or `Scripts.rvdata2`.

**Install:** copy `modded-weapons\Graphics` into the game folder (it only adds the katana's icons; its arts use the game's own animation pictures and sounds), then add `modded-weapons\Katana.rb` as its own slot directly above **Main**. It doesn't need the pack or the Mod Menu.

**Getting it:** Raven of the Blade (the invasion boss in the Damp Ruins, Nightglow Mines) always drops it. If you've already beaten that boss, it's in your bag the next time you load.

| Art | What it does |
|---|---|
| Ichimonji | Heavy overhead strike. High chance to Stagger, and steadies you (clears your Stagger and Stun, immune to both until your next action). |
| Ichimonji: Double | A harder first strike, then a full Ichimonji on the same enemy. |
| Ashina Cross | From the sheath, a cross-shaped cut. Always hits, always critical. |
| Dragon Flash | A draw-cut and its shockwaves: 4 hits on one enemy, through Guard. |
| Mikiri Counter | A stance: physical hits do half damage, and the first one is answered with a cut that inflicts Bleed (3 turns) and Stagger+. |
| One Mind | A cut, the click of the sheath, then 5 hits on every enemy, through Guard. |
| Floating Passage | Flowing slashes on every enemy: two, two more, then a heavier last cut. Cheaper and a little weaker than One Mind, and gives some TP back. |
| Shadowrush | A long lunging thrust into one enemy: Light Bleed (3 turns), 50% more damage to a bleeding enemy, and you vault off it (much harder to hit until your next action). |
| Shadowfall | Only while airborne after Shadowrush: a spinning drop onto every enemy, twice. 50% more damage to bleeding enemies; lands you. |
| Sakura Dance | Very expensive. Three wide slashes on every enemy, each stronger than the last, with a high Stagger chance; the last inflicts Lacerated (2 turns). |
| Whirlwind Slash | Spins through every enemy twice, through Guard. 60% more damage to Guard Broken enemies, and interrupts most spells being charged. |
| Mortal Draw | Costs 30% of your current HP (never fatal) and MP, plus 40 TP. One devastating cut that always hits and ignores Guard, adding half the HP it took; moderate Stun chance. |
| Spiral Passage | Very expensive. Floating Passage as shockwaves: 4, 3, then 4 hits on every enemy, through Guard. Each hit a little weaker, far more in total. |

**Uninstall:** just remove the script; saves still load, and the katana is simply gone. One in the bag comes back if you reinstall, an equipped one doesn't, so unequip it first if you might reinstall.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| A hotkey does nothing | Make sure the game window is focused and the script is installed. In the Mod Menu, check **Hotkeys** is ON. Screens don't open during cutscenes or conversations. |
| Teleport buzzes and doesn't open | The game isn't allowing it right now: you're on the world map, in a cutscene, the game has the menu disabled, an invasion is in progress, you're frozen in place, or you're in a story sequence where the sanity display is hidden (dreams, endings, the final areas). Or you haven't unlocked any flower baskets yet. |
| A mod seems stuck on or off | Check it in the Mod Menu, or delete `ModToggles.dat` to reset all settings. |
| Error when the game starts | Check every script was pasted completely and that `ModMenu` is the last slot above **Main**. |
| An elevator rumble keeps looping | A bug in the game; install `ElevatorSoundFix.rb`. If it's already looping (even in a save), walk into any area with its own ambient sound. |
| Bars or labels overlap in a battle | In the Mod Menu, turn off **Keep clear of the boss bar** or **Show bars the game hides** under Enemy HP Display, and open an issue saying which fight it was. |

---

## Notes

- Scripts hook into the game's existing code without replacing it, so the game's own features keep working.
- This is a fan project and isn't affiliated with the developers of Cradle of Nightmare. The repository contains only these scripts, not any game files.

## License

[MIT](LICENSE) © 2026 Rim Kyung-Mi