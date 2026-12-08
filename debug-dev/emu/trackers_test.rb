require_relative 'harness'
find = ->(n) { BossTracker::BOSSES.find { |b| b[1] == n } }
# --- bosses whose event ends with B off, C on (after the fade-out page)
$game_self_switches[[99, 21, "B"]] = false; $game_self_switches[[99, 21, "C"]] = true
check "Neck Lover: counted after its clean-up page (C on, B off)", BossTracker.beaten?(find.("Neck Lover")[4])
$game_self_switches[[100, 34, "D"]] = true
check "Polluted Asteroid: final state D counted", BossTracker.beaten?(find.("Polluted Asteroid")[4])
check "unbeaten boss still unticked", !BossTracker.beaten?(find.("Night Owl")[4])
$game_switches[354] = true
check "Champion's Faithful: switch 354 counted", BossTracker.beaten?(find.("Champion's Faithful | The Black Crow")[4])
$game_switches[287] = true
check "Smoldering Petal: switch 287 counted", BossTracker.beaten?(find.("Smoldering Petal | Fang Yu")[4])
# --- respawning boss: remembered by the tracker
fa = find.("Father of Absolution")[4]
check "Father of Absolution unticked before", !BossTracker.beaten?(fa)
$game_map.setup(199)
it = Game_Interpreter.new; it.setup([RPG::EventCommand.new(301, 0, [0, 298, true, true]), RPG::EventCommand.new(0, 0, [])], 124)
(it.update rescue nil)
check "battle start remembers which boss event", BossTracker.instance_variable_get(:@battle_source) == [199, 124]
BossTracker.on_victory
check "win recorded -> Father of Absolution ticked", BossTracker.beaten?(fa)
check "win saved in Game_System (goes into the save)", $game_system.bosstracker_wins.include?([199, 124])
BossTracker.battle_source = [199, 50]; BossTracker.on_victory
check "non-boss events aren't recorded", !$game_system.bosstracker_wins.include?([199, 50])
BossTracker.battle_source = [362, 13]; BattleManager.process_defeat rescue nil
check "a loss clears the pending fight", BossTracker.instance_variable_get(:@battle_source).nil?
# --- Fang Yu
$game_switches[287] = false
$game_variables[121] = 1
l = FangYuTracker.lines.map { |x| x[2].to_s }.join(" ")
check "step 2 now says Give her the Reading List", l.include?("Learn, then Chat")
check "hint says where the Reading List is (none in bag)", l.include?("Mass Disposal Area")
$game_party.gain_item($data_items[222], 1)
l = FangYuTracker.lines.map { |x| x[2].to_s }.join(" ")
check "hint changes once you have it", l.include?("You have the Reading List") && !l.include?("Mass Disposal")
$game_switches[350] = true
l = FangYuTracker.lines.map { |x| x[2].to_s }.join(" ")
check "notes the Red-Clad Giant win only counts after giving the list", l.include?("only counts after")
$game_variables[121] = 2
l = FangYuTracker.lines.map { |x| x[2].to_s }.join(" ")
check "at step 2 with the Giant beaten: go back into the house", l.include?("just go back into the House")
done = FangYuTracker.lines.select { |x| x[1] == true }.size
check "checklist ticks match progress 2 (2 done)", done == 2

# --- souls and drops
check "every boss has a drops entry", BossTracker::BOSSES.all? { |b| BossTracker::DROPS.key?(b[1]) }
check "Centipedal Cyst's soul is Lamenting Soul", BossTracker.souls("Centipedal Cyst").map(&:name) == ["Lamenting Soul"]
check "Neck Lover has no soul (drops a ring)", BossTracker.souls("Neck Lover").empty?
check "generic souls aren't counted as boss souls", BossTracker.souls("Night Owl").empty?
od = BossTracker.other_drops("Centipedal Cyst").map { |d| BossTracker.drop_object(d).name }
check "other drops exclude the soul (#{od.join(', ')})", !od.include?("Lamenting Soul") && od.include?("Cradlesong")
check "Black Moth and Poison Wasp: both souls", BossTracker.souls("Black Moth and Poison Wasp").size == 2
sc = Scene_BossTracker.new; sc.start
list = sc.instance_variable_get(:@list); rows = list.instance_variable_get(:@rows); drops = sc.instance_variable_get(:@drops)
list.select(rows.index { |r| r[0] == :boss && r[1][1] == "Sway Misa" }); list.deactivate; sc.on_ok
check "Enter on a boss opens its drops", drops.open? || drops.instance_variable_get(:@opening)
drops.openness = 255; Input.instance_variable_set(:@trig, [:B]) rescue nil
list.select(0); drops.close; drops.openness = 0; list.deactivate; sc.on_ok
check "Enter on a section heading: no box", list.active && !(drops.instance_variable_get(:@opening))
list.select(rows.index { |r| r[0] == :boss && r[1][1] == "Beacon of The End" }); list.deactivate; sc.on_ok
check "boss with no drops: no box", list.active && !(drops.instance_variable_get(:@opening))
finish
