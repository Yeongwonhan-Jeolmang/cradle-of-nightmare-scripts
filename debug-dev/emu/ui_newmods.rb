# Screens of the three new mods with a believable save, for the renderer.
#   SCENE=backlog (or route, route_rooms, bestiary) ruby ui_newmods.rb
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
end
dump_windows(out, 'map')
puts "wrote #{out}"
