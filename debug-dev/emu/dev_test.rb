# The developer tools (dev\ folder, not part of the pack): menu, warning,
# keys, and every tool. Loads only the dev tools unless mod files are given.
#   ruby dev_test.rb                 -> game + dev tools
#   ruby dev_test.rb all             -> game + every mod + dev tools
require_relative '../config'
#   ruby dev_test.rb core_last       -> the tool files above DevCore.rb
#   ruby dev_test.rb no_core         -> the tool files without DevCore.rb
with_mods = ARGV.delete('all')
core_last = ARGV.delete('core_last')
no_core = ARGV.delete('no_core')
if ARGV.empty?
  dev = Cfg.dev_files
  core = dev.select { |f| File.basename(f) == 'DevCore.rb' }
  dev = (dev - core) + (no_core ? [] : core) if core_last || no_core
  ARGV.replace((with_mods ? Cfg::SLOTS.map { |_, f| Cfg.mod(f) }.select { |f| File.exist?(f) } : []) + dev)
end
require_relative 'harness'
if no_core
  check "without DevCore.rb the tool files load and do nothing", !defined?(DevMenu) && !defined?(DevWarp) && $dev_addons.size == Cfg.dev_files.size - 1
  $game_map.setup(15); $game_player.moveto(10, 8)
  check "...and the map still starts", map_scene.is_a?(Scene_Map)
  finish
  exit
end
[:F5, :F6, :ALT].each { |k| Input.const_set(k, k) unless Input.const_defined?(k) }   # keys the stub lacks
File.delete(DevMenu::SAVE_FILE) if File.exist?(DevMenu::SAVE_FILE)
DevMenu.instance_variable_set(:@data, nil)
$game_map.setup(15); $game_player.moveto(10, 8)

# One frame with these keys held, then one with nothing held
def dev_press(*vks)
  $KEYS_DOWN = vks
  Graphics.update; Input.update
  yield if block_given?
  $KEYS_DOWN = []
  Graphics.update; Input.update
end

sc = map_scene
check "35 tools in 6 sections", DevMenu.tools.size == 35 && DevMenu.tools.map(&:section).uniq.size == 6

# ---- Warning first, separate menu, separate settings
dev_press(0x61) { sc.send(:dev_hotkeys_now) rescue DevMenu.hotkeys(:map) }
check "before the warning is accepted, a tool key opens the warning", SceneManager.scene.is_a?(Scene_DevWarning) || $last_call == Scene_DevWarning || (SceneManager.instance_variable_get(:@scene).class == Scene_DevWarning)
w = Scene_DevWarning.new; w.start
check "the warning says it can break the save or the game", DevMenu::WARNING_LINES.join(" ").include?("BREAK YOUR SAVE OR BREAK THE GAME") && DevMenu::WARNING_LINES.join(" ").include?("know what you are doing")
w.on_ok
check "accepting opens the developer menu", DevMenu.accepted && SceneManager.scene.is_a?(Scene_DevMenu)
m = Scene_DevMenu.new; m.start
rows = m.instance_variable_get(:@list).shown
check "the menu lists every tool under its section", rows.count { |r| r[0].start_with?("—") } == 6 && rows.size == 35 + 6
check "the title warns on every screen", m.instance_variable_get(:@title).contents.instance_variable_get(:@ops).any? { |o| o[0] == 'text' && o[5].include?("can break your save") }
check "it's not the Mod Menu: its own scene and settings file", !Scene_DevMenu.ancestors.map(&:to_s).include?("Scene_ModMenu") && DevMenu::SAVE_FILE == "DevToggles.dat"
DevMenu.set(:tile_info, true)
check "settings go to DevToggles.dat, never ModToggles.dat", File.exist?("DevToggles.dat") && !File.exist?("ModToggles.dat")
DevMenu.set(:tile_info, false)
SceneManager.goto(Scene_Map)

# Num 0 is also the game's Menu key: it must open only the developer menu
sc = map_scene
$KEYS_DOWN = [0x60]; Graphics.update; Input.update
Input.push(:B)
called = []
sc.define_singleton_method(:call_menu) { called << :game_menu }
sc.send(:update_call_menu)
check "Num 0 doesn't also open the game's menu", called.empty? && !sc.instance_variable_get(:@menu_calling)
$KEYS_DOWN = []; Graphics.update; Input.update
Input.push(:B)
sc.send(:update_call_menu)
check "...while Esc/X still do", called == [:game_menu]
SceneManager.goto(Scene_Map)

# ---- Keys
DevKeys.typing = true
dev_press(0x10, 0x48) { $typed = DevKeys.typed }
check "typing: Shift+H gives H", $typed == ["H"]
dev_press(0x31) { $typed = DevKeys.typed }
check "typing: 1 gives 1", $typed == ["1"]
DevKeys.typing = false

# ---- Inspect
ev = $game_map.events.values.first
$game_player.moveto(ev.x, ev.y + 1); $game_player.set_direction(8)
check "event inspector picks the event you're facing", DevInspect.target_event.equal?(ev)
lines = DevInspect.event_lines(ev).map { |l| l[0] }
check "event inspector: id, active page, each page's conditions", lines[0].include?("Event #{ev.id}") && lines.any? { |l| l.start_with?("Active page") } && lines.any? { |l| l =~ /\APage \d+/ }
pg = ev.instance_variable_get(:@event).pages.find { |p| p.condition.switch1_valid }
if pg
  sw = pg.condition.switch1_id
  $game_switches[sw] = false
  check "a condition shows whether it holds right now", DevInspect.cond_lines(ev, pg).any? { |t, c| t.include?("Switch #{sw}") && t.include?("now OFF") && c == DevInspect::NO }
end
check "tile info: map, x/y, region, where you can walk", (t = DevInspect.tile_lines.map(&:first)) && t[1].include?("x #{$game_player.x}") && t[2].include?("Region") && t[3].include?("Can walk")

# ---- Switches & variables
DevVariables.log.clear
$game_switches[5] = !$game_switches[5]
check "change log records a switch change", DevVariables.log[0][1] == :s && DevVariables.log[0][2] == 5
interp = Game_Interpreter.new
interp.setup([RPG::EventCommand.new(122, 0, [77, 77, 0, 0, 42]), RPG::EventCommand.new(0, 0, [])], ev.id)
interp.update while interp.running?
check "...and which event made it", DevVariables.log[0][2] == 77 && DevVariables.log[0][5] == [:ev, ev.id, $game_map.map_id] && DevVariables.log_lines[0].include?("event #{ev.id}")
n = DevVariables.log.size
DevMenu.set(:log_changes, false)
$game_variables[77] = 43
check "with the log off nothing is recorded", DevVariables.log.size == n
DevMenu.set(:log_changes, true)
DevVariables.take_snapshot
$game_variables[88] = 5; $game_switches[9] = !$game_switches[9]; $game_party.gain_gold(123)
cmp = DevVariables.compare_lines.map(&:first)
check "compare lists what changed since the snapshot", cmp.any? { |l| l.start_with?("Variable 88") } && cmp.any? { |l| l.start_with?("Switch 9") } && cmp.any? { |l| l.start_with?("Souls") }
DevVariables.toggle_watch([:v, 88])
DevMenu.set(:watch_on, true)
DevVariables.watch_lines
$game_variables[88] = 6
wl = DevVariables.watch_lines
check "watch list shows pinned values and lights up a change", wl[0][0].include?("V88") && wl[0][0].include?("6") && wl[0][1] == DevVariables::FLASH
DevVariables.browser
pk = Scene_DevPicker.new; pk.start
check "browser lists every switch and variable", pk.list.item_max == ($data_system.switches.size - 1) + ($data_system.variables.size - 1)
pk.list.search = "v0088"
check "browser search finds a variable by number", pk.list.item_max == 1 && pk.list.current_row[4] == [:v, 88]
pk.on_right
check "Right adds 1 to a variable", $game_variables[88] == 7
pk.list.search = "s0009"
before = $game_switches[9]; pk.on_ok
check "Enter flips a switch", $game_switches[9] == !before
pk.terminate
SceneManager.goto(Scene_Map)

# ---- Warp and walk through walls
$game_map.setup(15); $game_player.moveto(10, 8)
DevWarp.go(20)
$game_player.perform_transfer
check "warp lands on the map, on a walkable tile with no event on it", $game_map.map_id == 20 && DevWarp.good_tile?($game_player.x, $game_player.y)
DevWarp.back
DevMenu.run_queue
$game_player.perform_transfer
check "back returns to the exact spot", $game_map.map_id == 15 && $game_player.x == 10 && $game_player.y == 8
check "warp list has every map and marks unused ones", DevWarp.rows.size == $data_mapinfos.size && DevWarp.rows.any? { |r| r[1] == "unused" }
DevWarp.toggle_noclip
check "walk through walls uses the game's own pass-through check", $game_player.debug_through? && $game_player.passable?($game_player.x, $game_player.y, 2) || !$game_map.valid?($game_player.x, $game_player.y + 1)
DevWarp.toggle_noclip
check "...and turns off", !DevWarp.noclip?

# ---- Spawn
troop = DevSpawn.troop_rows.first[4]
DevSpawn.dev_battle = true
DevSpawn.run_commands([[301, [0, troop, true, true]]])
3.times { DevSpawn.update }
check "start a battle runs the game's own battle command", $game_troop.instance_variable_get(:@troop_id) == troop && SceneManager.scene.is_a?(Scene_Battle)
gold = $game_party.gold
BattleManager.gain_gold
check "no rewards: a dev battle gives no souls", $game_party.gold == gold
BattleManager.battle_end(0) rescue nil
check "the dev-battle flag clears when the battle ends", !DevSpawn.dev_battle
# their own music and background
SceneManager.goto(Scene_Map)
h = DevSpawn.homes[320]
check "Raven of the Blade is found where the game fights it, with its music and background (#{DevSpawn.home_name(320)})", h && h[:map] == 324 && h[:bgm] && h[:bgm].name =~ /TheHungryOne/ && h[:bb] && !h[:bb][0].empty?
check "a map's background set by its entry event counts (troop 19: #{DevSpawn.homes[19][:bb].inspect})", DevSpawn.homes[19][:bb] == ["Cobblestones3", "绘卷主人3"]
check "test maps don't count when the game fights a troop elsewhere", DevSpawn.homes.values.count { |x| x[:unused] } < 10 && DevSpawn.homes[8][:map] != 1
bgm0 = $game_system.instance_variable_get(:@battle_bgm); bb0 = [$game_map.battleback1_name, $game_map.battleback2_name]
DevSpawn.prepare(320)
check "...and a battle started here plays them", $game_system.battle_bgm.name == h[:bgm].name && $game_map.battleback1_name == h[:bb][0] && $game_map.battleback2_name == h[:bb][1]
DevSpawn.dev_battle = true
BattleManager.battle_end(0) rescue nil
check "...then your music and background come back", $game_system.instance_variable_get(:@battle_bgm) == bgm0 && [$game_map.battleback1_name, $game_map.battleback2_name] == bb0
plain = DevSpawn.homes.find { |_, x| !x[:bb] && x[:map] && x[:map] != $game_map.map_id }
DevSpawn.prepare(plain[0])
check "a fight on a map without a battle background gets that map's view (troop #{plain[0]}, map #{plain[1][:map]})", $game_map.battleback1_name.nil? && DevSpawn.instance_variable_get(:@render)
snapped = false
SceneManager.snapshot_for_background
check "...drawn for the background snapshot, and cleaned up", !DevSpawn.instance_variable_get(:@render) && SceneManager.background_bitmap
DevSpawn.dev_battle = true
BattleManager.battle_end(0) rescue nil
# keep the story as it was
key = $data_items.find { |it| it && it.key_item? }
use = $data_items.find { |it| it && !it.key_item? && it.consumable }
$game_party.gain_item(use, 3)
sw0, var0, ss0, act0, key0, use0 = $game_switches[50], $game_variables[50], $game_self_switches[[324, 14, "B"]], $game_party.instance_variable_get(:@actors).dup, $game_party.item_number(key), $game_party.item_number(use)
DevSpawn.save_story
$game_switches[50] = !sw0; $game_variables[50] = 12345; $game_self_switches[[324, 14, "B"]] = !ss0
$game_party.add_actor(($data_actors.compact.map(&:id) - act0).first)
$game_party.gain_item(key, 1); $game_party.lose_item(use, 2)
$game_temp.reserve_common_event(25)
DevSpawn.dev_battle = true
BattleManager.battle_end(0) rescue nil
check "beating a boss here leaves the story as it was: switches, variables, self switches, party, key items", $game_switches[50] == sw0 && $game_variables[50] == var0 && $game_self_switches[[324, 14, "B"]] == ss0 && $game_party.instance_variable_get(:@actors) == act0 && $game_party.item_number(key) == key0
check "...nothing it queued runs afterwards, and items used up stay used", !$game_temp.common_event_reserved? && $game_party.item_number(use) == use0 - 2
DevMenu.set(:keep_story, false)
DevSpawn.save_story
$game_switches[50] = !sw0
DevSpawn.dev_battle = true
BattleManager.battle_end(0) rescue nil
check "turned off: the fight's changes stay", $game_switches[50] == !sw0
$game_switches[50] = sw0
DevMenu.set(:keep_story, true)
DevMenu.set(:own_setting, false)
DevSpawn.prepare(320)
check "turned off: the current music and background stay", $game_system.instance_variable_get(:@battle_bgm) == bgm0 && $game_map.battleback1_name == bb0[0]
DevMenu.set(:own_setting, true)
$game_temp.clear_common_event rescue nil
DevSpawn.ce_rows
DevMenu.later { $game_temp.reserve_common_event(5) }
DevMenu.run_queue
check "run a common event reserves it on the map", $game_temp.common_event_reserved? && $game_temp.reserved_common_event.id == 5
$game_temp.clear_common_event
key = $data_items.find { |i| i && i.key_item? && !i.name.strip.empty? }
row = DevSpawn.give_rows.find { |r| r[4][1].equal?(key) }
DevSpawn.give(row, 2)
check "give anything includes key items", row && $game_party.item_number(key) >= 1
g = $game_party.gold; DevSpawn.give(DevSpawn.give_rows[0], 500)
check "give souls", $game_party.gold == g + 500

# ---- Player
a = DevPlayer.actor
DevPlayer.set_value([:param, 2], a.param(2) + 50)
atk = a.param(2)
check "stats: setting ATK changes it by exactly that", (DevPlayer.set_value([:param, 2], atk - 7); a.param(2) == atk - 7)
DevPlayer.set_value([:level], 5)
check "level", a.level == 5
sid = $data_states.index { |s| s && s.id > 1 && !s.name.strip.empty? }
DevPlayer.states
ps = Scene_DevPicker.new; ps.start
ps.list.search = "%03d" % sid
ps.on_ok
check "statuses: Enter adds a status (forced)", a.state?(sid)
ps.on_ok
check "...and removes it", !a.state?(sid)
ps.terminate
SceneManager.goto(Scene_Map)
check "meters are Sanity, Horror, Blight, Stumble on their variables", DevPlayer.meter_rows.map { |r| [r[0], r[4]] } == [["Sanity", 23], ["Horror", 31], ["Blight", 30], ["Stumble", 33]]
n0 = a.skills.size; DevPlayer.learn_all
check "learn every skill", a.skills.size > n0

# ---- Speed
real = 0
Graphics.singleton_class.send(:define_method, :devspeed_update) { real += 1; @frame_count += 1 }
DevSpeed.change(1); DevSpeed.change(1)
f0 = Graphics.frame_count
8.times { Graphics.update }
check "speed ×4: game time runs 8 frames, 2 are shown", DevSpeed.speed == 4 && Graphics.frame_count - f0 == 8 && real == 2
DevSpeed.change(-5)
check "back to ×1", DevSpeed.speed == 1

# ---- Overlays: cheap while off, redraw only on new tiles
vp = Viewport.new
grid = Sprite_DevGrid.new(vp)
fills = 0
grid.bitmap.define_singleton_method(:fill_rect) { |*x| fills += 1 }
DevMenu.set(:pass_grid, true)
grid.update
first = fills
fills = 0
5.times { grid.update }
check "passability grid draws once, then not again while the view stays (#{first} then #{fills})", first > 0 && fills == 0
$game_map.instance_variable_set(:@display_x, $game_map.display_x + 1)
grid.update
check "...and redraws when the view moves a tile", fills > 0
DevMenu.set(:pass_grid, false)
grid.update
check "off: hidden and not drawing", !grid.visible
lbl = Sprite_DevEventId.new(vp, ev)
check "event id label shows the id and active page", lbl.instance_variable_get(:@shown) =~ /\A##{ev.id} (p\d+|off)\z/
next_frame = lambda { $dev_perf_timing = DevOverlays.timing? }   # what the map does at the start of each frame
DevMenu.set(:perf, false); next_frame.call
ev.update
check "events aren't timed while the performance panel is off", DevOverlays.ev_time.empty?
DevMenu.set(:perf, true); next_frame.call
ev.update
check "...and are while it's on", DevOverlays.ev_time.key?(ev.id)
DevMenu.set(:perf, false)

# ---- Errors
check "error lines name the script", ($RGSS_SCRIPTS = [[0, "God Mode", "", ""]]; DevErrors.where("{0000}:45:in `update'") == "God Mode line 45 (update)")
begin; raise "test failure"; rescue => e; DevErrors.record(e); end
check "errors go to DevErrors.txt and the error log", File.read("DevErrors.txt").include?("test failure") && DevErrors.log_lines.any? { |l| l[0].include?("test failure") }
# The catcher around the whole game: an error mid-game
calls = 0
SceneManager.singleton_class.send(:alias_method, :dev_test_real_run, :deverrors_run)
SceneManager.singleton_class.send(:define_method, :deverrors_run) { calls += 1; raise ArgumentError, "boom" }
class Scene_Map; alias dev_test_main main; def main; SceneManager.instance_variable_set(:@scene, nil); end; end
DevMenu.set(:keep_running, true)
SceneManager.run
check "keep running: an error is logged and the game goes back to the map", calls == 1 && DevErrors.last[0].include?("boom")
DevMenu.set(:keep_running, false)
raised = (SceneManager.run; false) rescue true
check "keep running off: the error still closes the game, as without the catcher", raised && calls == 2
SceneManager.singleton_class.send(:alias_method, :deverrors_run, :dev_test_real_run)
class Scene_Map; alias main dev_test_main; end

code = "class DevReloadTest; def update; :orig; end; end\nclass DevReloadTest\n  alias mod_update update   # hook\n  def update; [mod_update, :mod]; end\nend\n"
eval(code, TOPLEVEL_BINDING)
eval(DevErrors.guard_aliases(code), TOPLEVEL_BINDING)
check "reloading a mod keeps its hook on the original method (no endless loop)", DevReloadTest.new.update == [:orig, :mod]

# ---- Console
DevConsole.run("dev_x = 20")
DevConsole.run("dev_x + 1")
check "console runs Ruby and keeps variables", DevConsole.lines.last[0] == "=> 21"
DevConsole.run("nosuchthing!")
check "console shows errors instead of crashing", DevConsole.lines.last[0].start_with?("!! NoMethodError")

# ---- Nothing heavy every frame while everything is off
DevMenu.set(:tile_info, false); DevMenu.set(:watch_on, false)
ops = 0
DevMenu.panels.each { |p| sp = Sprite_DevPanel.new(p); sp.bitmap.define_singleton_method(:draw_text) { |*x| ops += 1 }; 30.times { sp.update } }
check "panels draw nothing while off", ops == 0
DevMenu.set(:tile_info, true)
sp = Sprite_DevPanel.new(DevMenu.panels.find { |p| p.name == :tile })
draws = 0
sp.bitmap.define_singleton_method(:draw_text) { |*x| draws += 1 }
60.times { sp.update }
check "a panel redraws only when its text changes (#{draws} draws in 60 frames standing still)", draws > 0 && draws <= 6
DevMenu.set(:tile_info, false)

finish
