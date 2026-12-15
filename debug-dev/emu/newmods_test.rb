# Message Backlog, Route Finder and Bestiary on the real game data.
require_relative 'harness'

[:F5, :F6, :ALT].each { |k| Input.const_set(k, k) unless Input.const_defined?(k) }
class << Input; def repeat?(k); trigger?(k); end; end   # the test stub has no key repeat
puts "Message Backlog"
wm = Window_Message.new
def wm.backlog_process_all_text; end          # skip drawing; only the recording part runs
$game_message.clear
$game_message.face_name = "宋 惊讶"
$game_message.add("Ah! You scared me!")
$game_message.add("\\C[10]Don't sneak\\C[0] up on me like that, \\N[1]!")
map_scene; wm.process_all_text
e = MessageBacklog.log.last
check "a message is kept with its speaker from the face (Song)", e && e[1] == "Song"
check "  ...colour codes are removed and \\N[1] becomes the name", e && e[2] == ["Ah! You scared me!", "Don't sneak up on me like that, #{$game_actors[1].name}!"]
check "  ...and its face picture is kept with it", e && e[3] == "宋 惊讶" && e[4] == 0
$game_message.clear; $game_message.face_name = ""; $game_message.add("The door is locked.")
wm.process_all_text
check "a message with no face has no speaker", MessageBacklog.log.last[1].nil?
$game_message.clear; $game_message.face_name = "罗-白疑惑"; $game_message.add("My name is...")
wm.process_all_text
check "longest face prefix wins (罗-白 → Bai Hua)", MessageBacklog.log.last[1] == "Bai Hua"
n = MessageBacklog.log.size
$game_message.clear; $game_message.add("Hidden"); ModSettings.set_opt(MessageBacklog, :ENABLED, false) rescue nil
wm.process_all_text
check "nothing recorded while it's switched off", MessageBacklog.log.size == n
ModSettings.set_opt(MessageBacklog, :ENABLED, true) rescue nil
cl = Window_ChoiceList.new(wm)
$game_message.clear; $game_message.choices.push("Invade", "Never mind"); $game_message.choice_proc = Proc.new { |i| $picked = i }
cl.start
cl.select(0)
cl.call_ok_handler rescue nil
check "the picked choice is kept (» Invade)", MessageBacklog.log.last[0] == :choice && MessageBacklog.log.last[2] == ["Invade"]
400.times { |i| MessageBacklog.add(:say, nil, ["line #{i}"]) }
check "only the last 300 messages are kept", MessageBacklog.log.size == 300 && MessageBacklog.log.last[2] == ["line 399"]
sc = map_scene
press_here(0x4C); sc.send(:backlog_check_open)
check "L on the map opens the backlog over the map", sc.instance_variable_get(:@backlog_window).is_a?(Window_MessageBacklog)
w = sc.instance_variable_get(:@backlog_window)
check "  ...scrolled to the newest message", w.instance_variable_get(:@top) == w.max_top && w.max_top > 0
MessageBacklog.log.clear
MessageBacklog.add(:say, "Song", ["Hi."], "宋 惊讶", 0); MessageBacklog.add(:say, nil, ["The door is locked."])
fw = Window_MessageBacklog.new
rows = fw.instance_variable_get(:@rows)
check "a line with a face gets the picture beside it, and room for it", rows[0][3] == ["宋 惊讶", 0] && rows[0][1] == Window_MessageBacklog::TEXT_X && rows.take_while { |r| r[2] != "The door is locked." }.size >= 5
check "  ...a line without a face has none", rows.last[3].nil? && rows.last[1] == 16
check "  ...the picture really is drawn (the game's face file), in a frame", fw.contents.ops.any? { |o| o[0] == 'sblt' } && fw.contents.ops.count { |o| o[0] == 'fill' && o[5] == Window_MessageBacklog::FRAME_COLOR.to_a } >= 4
check "  ...and messages are split by a thin line", rows.any? { |r| r[0] == :sep }
MessageBacklog.add(:choice, nil, ["Leave"])
fw2 = Window_MessageBacklog.new
check "  ...a choice lines up under the conversation it answered", fw2.instance_variable_get(:@rows).last[1] == 16 && fw2.instance_variable_get(:@rows)[-2][0] != :sep
fw2.dispose
rows_before = fw2.instance_variable_get(:@rows)
fw3 = Window_MessageBacklog.new
check "opening it again gives the same rows (kept wrapping, choice still in place)", fw3.instance_variable_get(:@rows) == rows_before
fw3.dispose
MessageBacklog.add(:say, "Yue", ["Hm."], "乐晴 头像3思考", 0); MessageBacklog.add(:say, "Yue", ["Ha!"], "乐晴 头像3微笑", 0)
check "each message keeps the face (expression) it was shown with", MessageBacklog.log[-2][3] == "乐晴 头像3思考" && MessageBacklog.log[-1][3] == "乐晴 头像3微笑"
sw = Window_ScrollText.new rescue nil
if sw
  $game_message.clear; $game_message.add("Long ago, the White Light came."); def sw.backlog_start_message; end
  sw.start_message
  check "scrolling story text is kept too", MessageBacklog.log.last[2] == ["Long ago, the White Light came."]
  $game_message.clear
end
fw.dispose
400.times { |i| MessageBacklog.add(:say, nil, ["line #{i}"]) }
press_sym(:UP); w.handle_input
check "  ...Up scrolls back a line", w.instance_variable_get(:@top) == w.max_top - 1
press_here(0x4C); sc.backlog_overlay_update
check "  ...and L closes it again", sc.instance_variable_get(:@backlog_window).nil?
check "the log is saved with the game", Marshal.load(Marshal.dump($game_system)).instance_variable_get(:@message_backlog).size == 300
MessageBacklog.log.clear
$game_message.clear

puts "Route Finder"
check "every boss is placed in a room on the route map", RouteFinder::BOSSES.all? { |b| RouteFinder::ROOMS[b[2]] }
check "every flower basket's room is on the route map", RouteFinder::BASKETS.all? { |b| RouteFinder::ROOMS[b[2]] }
check "new game: only the Ashen Ballroom basket is open", RouteFinder.open_baskets.map { |b| b[1] } == ["Ashen Ballroom"]
$game_map.setup(20)
s0 = RouteFinder.search({ 20 => 0 })
check "every room can be reached from the Ballroom, through locked doors if needed", RouteFinder::ROOMS.keys.all? { |k| s0[0][k] || RouteFinder::BASKETS.any? { |b| b[2] == k } }
# a door that needs an item: locked without it, open with it
door = nil
RouteFinder::DOORS.each { |m, e, x, y, pages| pages.each { |pc, trs| trs.each { |d, cc| c = (pc + cc).find { |q| q[0] == :item }; door ||= [m, d, c] if c && (pc + cc).size == 1 && pages.size == 1 } } }
m, d, c = door
before = RouteFinder.links[m][d][1]
$game_party.gain_item($data_items[c[1]], 1)
after = RouteFinder.links[m][d][1]
check "a door that needs #{$data_items[c[1]].name}: says so without it, opens with it", before == "Needs #{RouteFinder.item_name($data_items, c[1])}" && after.nil?
$game_party.lose_item($data_items[c[1]], 1)
# the game's page rule: a later page whose conditions are met wins, even if it has no way through
uniq = lambda { |m, d| RouteFinder::DOORS.count { |a| a[0] == m && a[4].any? { |_, t| t.any? { |dd, _| dd == d } } } == 1 }
ev = RouteFinder::DOORS.find { |m2, e2, x2, y2, pages| pages.size >= 2 && pages[0][1].size == 1 && pages[0][1][0][1].empty? && [:var, :sw].include?((pages[0][0][0] || [])[0]) && pages[0][0].size == 1 &&
  pages[1][1].empty? && pages[1][0].size == 1 && pages[1][0][0][0] == :sw && uniq.call(m2, pages[0][1][0][0]) }
m2, e2, x2, y2, pages = ev
dest = pages[0][1][0][0]
c0 = pages[0][0][0]
c0[0] == :var ? $game_variables[c0[1]] = c0[2] : $game_switches[c0[1]] = true
open_before = RouteFinder.links[m2][dest][1].nil?
$game_switches[pages[1][0][0][1]] = true
closed_after = RouteFinder.links[m2][dest][1] == "Closed for now"
$game_switches[pages[1][0][0][1]] = false
c0[0] == :var ? $game_variables[c0[1]] = 0 : $game_switches[c0[1]] = false
check "a door is closed once a later page without a way through takes over (#{RouteFinder.room_name(m2)})", open_before && closed_after
# locked doors are only used when there's no other way
st = RouteFinder.steps(s0, 197)
check "Ashen Ballroom to Nameless Graves: one step, nothing locked", st && st.size == 2 && st.none? { |_, _, w| w }
# being guided
RouteFinder.guide = [197, "Nameless Graves"]
pt = RouteFinder.guide_point
door1 = RouteFinder.steps(RouteFinder.search({ 20 => 0 }), 197)[0][1]
check "guiding: the arrow sits on the next door in this room", pt && pt == [$game_map.events[door1[0]].x, $game_map.events[door1[0]].y]
$game_map.setup(197); Graphics.instance_variable_set(:@frame_count, Graphics.frame_count + 300)
RouteFinder.guide_point
check "  ...and the guide ends when you arrive", RouteFinder.guide.nil?
RouteFinder.guide = [197, "Nameless Graves"]; $game_map.setup(20)
p1 = RouteFinder.guide_point
v = RouteFinder.version; $game_switches[1] = !$game_switches[1]
check "a switch change marks the doors to be checked again", RouteFinder.version > v
$game_party.gain_item($data_items[1], 1, false, true) rescue $game_party.gain_item($data_items[1], 1)
check "  ...and so does getting an item (works with the game's extra argument)", RouteFinder.version > v + 1
RouteFinder.guide = nil
$game_map.setup(20)
# the screen
sc = map_scene; press_here(0x52); sc.send(:routefinder_check_open)
check "R on the map opens the Route Finder", SceneManager.scene.is_a?(Scene_RouteFinder)
rs = SceneManager.scene; rs.start
tabs_ok = (0..2).all? { |t| rs.instance_variable_set(:@tab, t); rs.reload; rows = rs.rows; rows.size > 10 && rows.reject { |r| r[1] == :head }.all? { |r| rs.detail(r).size > 3 } }
check "all three tabs list targets and every target has a route page", tabs_ok
rs.instance_variable_set(:@tab, 0); rs.reload
row = rs.rows.find { |r| r[1] != :head && r[0] =~ /Unfaithful Hound/ }
txt = rs.detail(row).map { |l| l[2] }
check "a boss page shows the way from where you are", txt.any? { |t| t.start_with?("From where you are") } && txt.any? { |t| t =~ /Leave by the way out|Talk to someone|A scene takes you/ }
rs.on_ok(row)
check "Enter starts guiding to it", RouteFinder.guide && RouteFinder.guide[1] == "Unfaithful Hound" && rs.summary.include?("Unfaithful Hound")
rs.on_ok(rs.rows.find { |r| r[1] != :head && r[0] =~ /Unfaithful Hound/ })
check "  ...and Enter again stops it", RouteFinder.guide.nil?

puts "Bestiary"
hound = Bestiary::ENEMIES.find { |e| e[0] == "Unfaithful Hound" }
check "the Unfaithful Hound is listed as a boss with its drops and room", hound && hound[1] && hound[3].any? { |n, _| n == "Soul Crystal" } && hound[4][0][3].include?(15)
check "every entry has at least one room or is an invasion-only enemy", Bestiary::ENEMIES.all? { |e| e[4].any? { |v| !v[3].empty? } || e[0] == "Maniac Doll" }
check "new game: nothing fought", Bestiary::ENEMIES.none? { |e| Bestiary.seen?(e) }
g0 = Bestiary::ENEMIES.find { |e| e[0] == "Rust Golem" }
$game_troop.setup($data_troops.compact.find { |t| t.members.any? { |m| m.enemy_id == g0[4][0][0] } }.id)
golem = Bestiary::ENEMIES.find { |e| e[0] == "Rust Golem" }
check "an enemy is added when it appears in a battle", Bestiary.seen?(golem) && Bestiary.kills(golem) == 0
$game_troop.members.each { |m| m.add_state(m.death_state_id) if m.enemy_id == golem[4][0][0] }
BattleManager.battle_end(0) rescue nil
check "  ...and its defeat is counted when the battle ends", Bestiary.kills(golem) == 1
$game_switches[32] = true   # the Boss Tracker's record for the Unfaithful Hound
check "a boss beaten before installing counts as fought (game's own record)", Bestiary.seen?(hound)
check "the book is saved with the game", Marshal.load(Marshal.dump($game_system)).instance_variable_get(:@bestiary).key?(golem[4][0][0])
sc = map_scene; press_here(0x42); sc.send(:bestiary_check_open)
check "B on the map opens the Bestiary", SceneManager.scene.is_a?(Scene_Bestiary)
bs = SceneManager.scene; bs.start
names = bs.rows.map { |r| r[0] }
check "Bosses tab: only what you've fought (the Hound), not the others", names.include?("Unfaithful Hound") && !names.include?("Corpse Collector")
d = bs.detail(bs.rows.find { |r| r[0] == "Unfaithful Hound" }).map { |l| l[2] }
check "a page shows HP, souls, weaknesses, drops and rooms", d.any? { |t| t.start_with?("Boss · HP 12,000 · Souls 15,000") } && d.include?("Weaknesses and resistances") && d.any? { |t| t.start_with?("Soul Crystal") } && d.any? { |t| t.start_with?("Upper Hallway") }
ModSettings.set_opt(Bestiary, :SHOW_UNSEEN, true) rescue nil
bs.reload
check "with 'show unfought' on, the rest are listed greyed out", bs.rows.any? { |r| r[0] == "Corpse Collector" && r[2] == ModTrackerUI::GRAY }
ModSettings.set_opt(Bestiary, :SHOW_UNSEEN, false) rescue nil
all_ok = Bestiary::ENEMIES.all? { |e| bs.detail([e[0], nil, nil, e]).size > 8 rescue false }
check "every enemy's page builds", all_ok
# Long lists and pages draw only what's on screen (no stutter on the Rooms tab)
SceneManager.call(Scene_RouteFinder); rf = SceneManager.scene; rf.start
rf.instance_variable_set(:@tab, 1); rf.reload
lst = rf.instance_variable_get(:@list); txt = rf.instance_variable_get(:@text)
check "Rooms list bitmap is window-sized, not one row per room", lst.contents.height <= lst.height && lst.item_max > 300
lst.select(300); lst.update_cursor rescue nil; lst.ensure_cursor_visible
check "moving far down the list scrolls it to keep the cursor in view", lst.top_row > 250 && lst.top_row <= 300 && lst.item_rect(300).y >= 0 && lst.item_rect(300).y < lst.contents.height
rf.update_detail
pg = txt.instance_variable_get(:@lines).size
check "route page bitmap is window-sized and can be scrolled", txt.contents.height <= txt.height && (pg <= txt.visible_lines || (txt.scroll(1); txt.top > 0))
a = rf.detail(lst.current_row); check "a page already built is reused", rf.detail(lst.current_row).equal?(a)
$held_key = true
class << Input; alias nm_press? press?; def press?(k); $held_key && (k == :DOWN) ? true : nm_press?(k); end; end
25.times { rf.update rescue nil }
before = rf.instance_variable_get(:@last); lst.select(301); rf.update
check "while Down is held the page waits for the cursor to stop", rf.instance_variable_get(:@last) == before
$held_key = false; rf.update
check "and shows it as soon as the key is let go", rf.instance_variable_get(:@last) == 301
finish
