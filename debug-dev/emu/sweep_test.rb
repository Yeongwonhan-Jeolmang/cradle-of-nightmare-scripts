# Checks from the bug and performance sweep: work that used to run every
# frame or draw everything at once now only happens when it's needed.
require_relative 'harness'
[:F5, :F6, :ALT].each { |k| Input.const_set(k, k) unless Input.const_defined?(k) }   # keys the stub lacks (the game's resolution script reads them)

if has('RouteFinder')
  $game_map.setup(15)
  RouteFinder.instance_variable_set(:@links, nil)
  check "doors are kept while none of their conditions change", RouteFinder.links_now.equal?(RouteFinder.links_now)
  door_sw = RouteFinder.door_conds.find { |c| c[0] == :sw }[1]
  other = (1..5000).find { |i| RouteFinder.door_conds.none? { |c| (c[0] == :sw || c[0] == :swoff) && c[1] == i } }
  a = RouteFinder.links_now
  $game_switches[door_sw] = !$game_switches[door_sw]
  check "...and built again when a door's switch changes", !RouteFinder.links_now.equal?(a)
  $game_switches[door_sw] = !$game_switches[door_sw]

  # Guide to a far room, then let time pass with an unrelated switch flipping
  far = RouteFinder::BOSSES.map { |b| b[1] }.find { |m| m != 15 && RouteFinder::ROOMS[m] }
  RouteFinder.guide = [far, "test"]
  Graphics.frame_count = 1000
  RouteFinder.guide_point
  built = 0
  class << RouteFinder; alias sw_links links; def links; $built += 1; sw_links; end; end
  $built = 0
  10.times { |i| $game_switches[other] = !$game_switches[other]; Graphics.frame_count += 61; RouteFinder.guide_point }
  check "guide arrow: a switch no door uses doesn't rebuild the doors (was every second)", $built == 0
  $game_switches[door_sw] = !$game_switches[door_sw]; Graphics.frame_count += 61; RouteFinder.guide_point
  check "guide arrow: a door's switch changing does", $built == 1
  $game_switches[door_sw] = !$game_switches[door_sw]
  RouteFinder.guide = nil
end

if has('ChargeWarning')
  e = Game_Enemy.new(0, 78); e.add_state(48)
  t1 = ChargeWarning.text_for(e); t2 = ChargeWarning.text_for(e)
  check "charge warning: same label handed back each frame (no new strings)", t1 && t1.equal?(t2) && t1[0].start_with?("Powerful Windup")
  e.remove_state(48)
  check "charge warning: gone when the windup ends", ChargeWarning.text_for(e).nil?
end

if has('BossTracker')
  map_scene; SceneManager.call(Scene_BossTracker); bs = SceneManager.scene; bs.start
  l = bs.instance_variable_get(:@list)
  check "boss list: only the visible rows are drawn (window-sized picture)", l.contents.height <= l.height && l.item_max > 40
  l.select(l.item_max - 1)
  check "boss list: moving to the last boss scrolls to it", l.top_row > 0 && l.item_rect(l.item_max - 1).y >= 0 && l.item_rect(l.item_max - 1).y < l.contents.height
  check "boss list: the selected row is the right boss", l.current_boss.nil? || BossTracker::BOSSES.include?(l.current_boss)
  before = l.item_max; l.toggle_hide
  check "boss list: hiding beaten bosses starts again at the top", l.top_row == 0 && l.index == 0
  l.toggle_hide
  check "boss list: and showing them again restores the full list", l.item_max == before
end

if has('MessageBacklog') && has('RouteFinder')
  sc = map_scene
  MessageBacklog.add(:say, nil, ["hello"])
  press_here(0x4C); sc.send(:backlog_check_open)
  check "backlog opens on L", sc.instance_variable_get(:@backlog_window)
  $KEYS_DOWN = [0x52]; sc.send(:backlog_overlay_update); $KEYS_DOWN = []
  check "while the backlog is open, R doesn't queue the Route Finder", !RouteFinder.requested?
  $KEYS_DOWN = [0x4C]; sc.send(:backlog_overlay_update); $KEYS_DOWN = []
  check "L closes it again", sc.instance_variable_get(:@backlog_window).nil?
end
finish
