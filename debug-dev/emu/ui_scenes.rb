require_relative 'load_all'
DataManager.load_database
DataManager.create_game_objects
which = ARGV[1]
def reset_windows; $WINDOWS.each(&:dispose); end
case which
when 'weak'
  w = Window_EnemyWeakness.new
  w.show_enemy(Game_Enemy.new(0, (ARGV[2] || 78).to_i))
  w.openness = 255
  dump_windows(File.join(Cfg::OUT, 'ui_weak.json'), 'map')
when 'menu'
  GodMode.set(true) rescue nil
  sc = Scene_ModMenu.new
  sc.start
  list = sc.instance_variable_get(:@list)
  list.select(4); list.update_help
  dump_windows(File.join(Cfg::OUT, 'ui_menu.json'), 'map')
when 'menu_missing'
  [:KeepSouls, :FreeCosts, :ItemGiver].each { |c| Object.send(:remove_const, c) }
  sc = Scene_ModMenu.new
  sc.start
  list = sc.instance_variable_get(:@list)
  list.select(ModMenu.entries.index { |e| e.label == 'Keep Souls' }); list.update_help
  dump_windows(File.join(Cfg::OUT, 'ui_menu_missing.json'), 'map')
when 'souls'
  $game_party.gain_gold(48210)
  sc = Scene_SoulEditor.new
  sc.start
  cmd = sc.instance_variable_get(:@command); amt = sc.instance_variable_get(:@amount)
  cmd.select(0); sc.on_command; amt.openness = 255
  amt.send(:set_number, 1500)
  dump_windows(File.join(Cfg::OUT, 'ui_souls.json'), 'map')
when 'teleport'
  w = load_data("Data/Map023.rvdata2")
  w.events.each { |id, e| e.pages.each { |pg| c = pg.condition
    $game_switches[c.switch1_id] = true if c.switch1_valid; $game_switches[c.switch2_id] = true if c.switch2_valid
    $game_variables[c.variable_id] = 9999 if c.variable_valid
    $game_self_switches[[23, id, c.self_switch_ch]] = true if c.self_switch_valid
    $game_party.gain_item($data_items[c.item_id], 1) if c.item_valid } }

  dests = BasketTeleport.destinations
  sc = Scene_BasketTeleport.new; sc.prepare(dests); sc.start
  dump_windows(File.join(Cfg::OUT, 'ui_tp.json'), 'map')
when 'giversouls'
  sc = Scene_ItemGiver.new; sc.start
  cw = sc.instance_variable_get(:@category_window)
  cw.select(ItemGiver.categories.index { |_, sym| sym == :souls }); cw.update rescue nil
  lw = sc.instance_variable_get(:@list_window); lw.category = :souls rescue nil
  dump_windows(File.join(Cfg::OUT, 'ui_giversouls.json'), 'map')
when 'tracker'
  [119, 32, 64, 91, 201, 65].each { |s| $game_switches[s] = true }
  [[20, 1, 'A'], [99, 21, 'B'], [64, 23, 'B'], [158, 51, 'B'], [100, 34, 'B'], [97, 115, 'B']].each { |k| $game_self_switches[k] = true }
  sc = Scene_BossTracker.new
  sc.start
  dump_windows(File.join(Cfg::OUT, 'ui_tracker.json'), 'map')
when 'bossdrops'
  [119, 32, 64].each { |s| $game_switches[s] = true }
  [[99, 21, 'C']].each { |k| $game_self_switches[k] = true }
  sc = Scene_BossTracker.new
  sc.start
  list = sc.instance_variable_get(:@list)
  list.select(list.instance_variable_get(:@rows).index { |r| r[0] == :boss && r[1][1] == "Sway Misa" })
  sc.on_ok
  d = sc.instance_variable_get(:@drops); d.openness = 255
  dump_windows(File.join(Cfg::OUT, 'ui_bossdrops.json'), 'map')
end
puts "dumped #{which}"
