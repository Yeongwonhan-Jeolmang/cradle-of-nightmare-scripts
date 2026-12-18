# Screens of the newer mods with a believable save, for the renderer.
#   SCENE=backlog (or route, route_rooms, bestiary, effects, turnorder, turnorder_menu) ruby ui_newmods.rb
$KEYS_DOWN = []
$NO_EXIT = true
require_relative 'standalone'
$WINDOWS.each(&:dispose); $SPRITES.each(&:dispose)
which = ENV['SCENE']
out = File.join(Cfg::OUT, "ui_#{which}.json")
case which
when 'backlog'
  say = lambda { |face, *lines| MessageBacklog.add(:say, MessageBacklog.speaker(face), lines, face, 0) }
  say.("宋 惊讶", "Ahh!", "Don't sneak up on me like that!")
  say.("乐晴 头像3", "Sorry, sorry. I didn't mean to scare you.")
  say.("宋 开朗", "...You're that girl from before, right? The one who keeps coming back with souls.", "I kneaded some more soul bait. It's a bit lumpy this time, but it works.")
  MessageBacklog.add(:choice, nil, ["Entrust souls"])
  say.("宋 开朗", "Okay, I'll keep these safe for you. I'll always be here, waiting for you to come back.", "So... you're not allowed to leave me here and run off somewhere else, okay?")
  say.("乐晴 头像3微笑", "I'll be back. Promise.")
  say.("", "Song Ziniao waves until you turn the corner.")
  w = Window_MessageBacklog.new
when 'route', 'route_rooms'
  $game_map.setup(15)      # Upper Hallway (home)
  $game_switches[32] = true
  [64, 65].each { |s| $game_switches[s] = true }
  RouteFinder.guide = nil
  sc = Scene_RouteFinder.new; sc.start
  if which == 'route_rooms'
    sc.instance_variable_set(:@tab, 1); sc.reload
    i = sc.rows.index { |r| r[0] =~ /Nightglow Mines/ && r[1] == :head }
    sc.instance_variable_get(:@list).select(i + 2); sc.update_detail
  else
    i = sc.rows.index { |r| r[0] =~ /Corpse Collector/ }
    sc.instance_variable_get(:@list).select(i); sc.update_detail
    RouteFinder.guide = [sc.rows[i][3][1], sc.rows[i][3][2]]; sc.reload; sc.instance_variable_get(:@list).select(i); sc.update_detail
  end
when 'bestiary'
  %w[Unfaithful\ Hound Rust\ Golem Drowned\ Infant Stained\ Echo\ of\ the\ Void].each do |n|
    e = Bestiary::ENEMIES.find { |x| x[0] == n }
    Bestiary.see(e[4][0][0]); Bestiary.defeat(e[4][0][0])
  end
  sc = Scene_Bestiary.new; sc.start
  i = sc.rows.index { |r| r[0] == "Unfaithful Hound" }
  sc.instance_variable_get(:@list).select(i); sc.update_detail
when 'effects'
  # Item Effects: a description and three effects pages, stacked
  [[$data_items[13], 0], [$data_items[13], 1], [$data_items[38], 1], [$data_armors.compact.find { |a| a.name == "Beasthide Cloak" }, 1]].each_with_index do |(item, page), i|
    w = Window_Help.new
    w.y = i * w.height
    ItemEffects.page = 0
    w.set_item(item)
    page.times { ItemEffects.page += 1; w.ie_show }
  end
when 'turnorder', 'turnorder_menu'
  $game_troop.setup(1)
  $game_troop.members.each(&:appear)
  $game_party.instance_variable_set(:@in_battle, true)
  ($game_party.battle_members + $game_troop.members).each { |b| b.on_battle_start rescue nil; b.make_start_ap(0) }
  $game_party.battle_members[0].add_buff(2, 3)
  $game_troop.members[0].add_state(8)
  e = $game_troop.members[1]
  e.instance_variable_set(:@chant_type, 1); e.instance_variable_set(:@chant_count, 0); e.instance_variable_set(:@max_chant_count, 900)
  menu = nil
  if which == 'turnorder_menu'   # the battle menu where the game puts it (bottom edge at y 320)
    menu = Class.new(Window_Command) {
      def window_width; 120; end
      def make_command_list; %w[Attack Skill Guard Item Escape].each { |c| add_command(c, :ok) }; end
    }.new(0, 0)
    menu.y = 320 - menu.height
  end
  w = Window_TurnOrder.new(367, [menu].compact)
  w.update   # it starts hidden until its first update
end
dump_windows(out, 'map')
puts "wrote #{out}"
