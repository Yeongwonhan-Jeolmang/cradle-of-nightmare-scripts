# The whole game as Game.exe loads it (the mods inserted above Main, or a built Scripts.rvdata2 given as the argument):
# Mod Menu contents, options, saving/restoring settings, hotkeys.
require_relative 'load_all'
File.delete('ModToggles.dat') if File.exist?('ModToggles.dat')
$fail = 0
def check(name, cond); puts "#{cond ? 'PASS' : 'FAIL'}  #{name}"; $fail += 1 unless cond; end
DataManager.load_database
module Cache; def self.light(k); Bitmap.new(32, 32); end; end
Light_Bitcore.initialize
DataManager.create_game_objects
$game_party.setup_starting_members
actor = $game_party.members[0]
check "scripts loaded with only the known version-file error", $LOAD_ERRORS.map(&:first) == [141]

puts "== Menu contents"
ents = ModMenu.entries
by = Hash[ents.map { |e| [e.label, e] }]
puts "   " + ents.map { |e| e.options.empty? ? e.label : "#{e.label} (#{e.options.size} options)" }.join(' | ')
check "30 entries", ents.size == 30
%w[God\ Mode One-Hit\ Kill Stealth\ Mode Freeze\ Enemies Auto-Lantern Keep\ Souls Free\ Skills Free\ Costs Infinite\ Items Infinite\ Flasks Spell\ Memory No\ Sanity\ Loss Enemy\ HP\ Display Enemy\ Weakness\ Display Charge\ Warning Damage\ Log Hotkeys Item\ Giver Soul\ Editor Flower\ Basket\ Teleport Ending\ Tracker Fang\ Yu\ Tracker Boss\ Tracker Questline\ Tracker Ally\ Finder Collection\ Tracker Map\ Secrets Message\ Backlog Route\ Finder Bestiary].each do |l|
  check "menu lists #{l}", by.key?(l)
end
check "God Mode has 7 options", by['God Mode'].options.size == 7
check "God Mode lists the No stumbling, horror and blight options", ["No stumbling", "No horror build-up", "No blight build-up"].all? { |l| by['God Mode'].options.any? { |x| x.label == l } }
check "Enemy HP Display has 5 options", by['Enemy HP Display'].options.size == 5
keys = { 'God Mode' => 'F7', 'One-Hit Kill' => 'F8', 'Stealth Mode' => 'F4', 'Freeze Enemies' => 'Shift+F4', 'Item Giver' => 'F3', 'Soul Editor' => 'Shift+F11', 'Flower Basket Teleport' => 'F11', 'Boss Tracker' => 'Shift+F3', 'Ending Tracker' => 'Shift+F7', 'Fang Yu Tracker' => 'Shift+F8', 'Questline Tracker' => 'J', 'Collection Tracker' => 'I', 'Ally Finder' => 'U', 'Map Secrets' => 'H', 'Message Backlog' => 'L', 'Route Finder' => 'R', 'Bestiary' => 'B' }
wrong = keys.reject { |l, k| by[l] && by[l].key == k }.keys
check "menu shows each mod's hotkey on its row#{wrong.empty? ? '' : " (wrong: #{wrong.join(', ')})"}", wrong.empty?
check "mods without a hotkey show none", by['Auto-Lantern'].key.nil? && by['Hotkeys'].key.nil?

puts "== Shared settings"
check "Free Costs starts OFF", by['Free Costs'].get.call == false && !FreeCosts.opt(:ENABLED)
by['Free Costs'].set.call(true)
ModSettings.instance_variable_set(:@data, nil)        # as if the game restarted
check "Free Costs ON survives a restart", FreeCosts.opt(:ENABLED) == true
check "God Mode keeps your 'scripted deaths: off' default", GodMode.opt(:BLOCK_SCRIPTED_DEATHS) == false
o = by['God Mode'].options.find { |x| x.label =~ /trap/ }
o.set.call(true)
check "God Mode option switched from the menu", GodMode.opt(:BLOCK_SCRIPTED_DEATHS) == true
o.set.call(false)
GodMode.set(true)
ModSettings.set(:mm_test, 1)
check "God Mode's own on/off survives other settings being saved", load_data('ModToggles.dat')[:god_mode] == true

puts "== Options really change behaviour"
by['Free Skills'].set.call(true)
sk = $data_skills.compact.find { |s| s.mp_cost > 0 && s.tp_cost > 0 } || $data_skills.compact.find { |s| s.mp_cost > 0 }
check "Free Skills ON: #{sk.name} costs 0 MP", actor.skill_mp_cost(sk) == 0
by['Free Skills'].options.find { |x| x.label == 'No MP cost' }.set.call(false)
check "'No MP cost' OFF: MP cost back (#{actor.skill_mp_cost(sk)})", actor.skill_mp_cost(sk) > 0
by['Infinite Flasks'].set.call(true)
flask = $data_items[1]; $game_party.gain_item(flask, 3); $game_party.consume_item(flask)
check "Infinite Flasks ON: flask not used up", $game_party.item_number(flask) == 3
by['Infinite Flasks'].set.call(false); $game_party.consume_item(flask)
check "Infinite Flasks OFF: flask used up", $game_party.item_number(flask) == 2
fmt = by['Enemy HP Display'].options.find { |x| x.label == 'Enemy bar numbers' }
fmt.set.call(:percent)
check "HP number format switched to percent", EnemyHPDisplay.fallbacks == [:percent]
fmt.set.call(:current_max)

puts "== Stealth option clean-up"
StealthMode.set(true)
$game_map.setup(20); $game_player.moveto(10, 10)
StealthMode.maintain
had = actor.state?(StealthMode::STEALTH_STATE)
by['Stealth Mode'].options.find { |x| x.label =~ /sneaking/ }.set.call(false)
check "turning off 'game's sneaking' removes the sneak state (was #{had})", had && !actor.state?(StealthMode::STEALTH_STATE)
StealthMode.set(false)

puts "== Hotkeys"
ModMenu.hotkeys = false; b = GodMode.enabled?; GodMode.toggle
check "F7 ignored with shortcuts off", GodMode.enabled? == b
ModMenu.hotkeys = true; GodMode.toggle
check "F7 works with shortcuts on", GodMode.enabled? != b

puts "== Auto-Lantern / Freeze still work"
$game_map.setup(40)
check "Auto-Lantern active in Hidden Passage", $game_switches[130]
by['Auto-Lantern'].set.call(false); $game_map.refresh
check "Auto-Lantern switched off from the menu", !$game_switches[130]
by['Auto-Lantern'].set.call(true)
FreezeEnemies.set(true)
check "Freeze Enemies on/off from the menu", by['Freeze Enemies'].get.call == true
FreezeEnemies.set(false)

puts "== Menu screen"
sc = Scene_ModMenu.new; sc.start
list = sc.instance_variable_get(:@list); opts = sc.instance_variable_get(:@options)
list.select(0); sc.on_options; 8.times { opts.update }
check "options window opens for God Mode", opts.active && opts.openness == 255 && opts.item_max == 7
opts.select(5); sc.on_option   # "Survive trap & horror deaths"
check "toggling an option in the window works", GodMode.opt(:BLOCK_SCRIPTED_DEATHS) == true
sc.on_option
dump_windows(File.join(Cfg::OUT, 'ui_menu2.json'), 'map')
puts($fail == 0 ? "  => ALL PASSED" : "  => #{$fail} FAILED")
exit($fail == 0 ? 0 : 1)
