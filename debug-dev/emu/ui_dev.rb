# Screens of the developer tools, for the renderer.
#   SCENE=warning (or menu, inspector, browser, panels) ruby ui_dev.rb
$KEYS_DOWN = []
ARGV.replace(Cfg.dev_files) if defined?(Cfg) && ARGV.empty?
require_relative '../config'
ARGV.replace(Cfg.dev_files) if ARGV.empty?
require_relative 'harness'
[:F5, :F6, :ALT].each { |k| Input.const_set(k, k) unless Input.const_defined?(k) }   # keys the stub lacks
$WINDOWS.each(&:dispose); $SPRITES.each(&:dispose)
which = ENV['SCENE']
out = File.join(Cfg::OUT, "ui_dev_#{which}.json")
$game_map.setup(15); $game_player.moveto(10, 8)
DevVariables.watch.clear rescue nil   # pins saved by earlier runs
case which
when 'warning'
  Scene_DevWarning.new.start
when 'menu'
  DevMenu.accepted = true
  DevMenu.set(:log_changes, true)
  Scene_DevMenu.new.start
when 'inspector'
  ev = $game_map.events.values.max_by { |e| e.instance_variable_get(:@event).pages.size }
  $game_player.moveto(ev.x, ev.y + 1); $game_player.set_direction(8)
  DevInspect.inspect_event
  SceneManager.scene.start
when 'browser'
  DevVariables.toggle_watch([:v, 23])
  DevVariables.browser
  sc = SceneManager.scene; sc.start
  sc.list.search = "v002"; sc.update
when 'panels'
  DevVariables.toggle_watch([:v, 23]); DevVariables.toggle_watch([:v, 31]); DevVariables.toggle_watch([:s, 32])
  %w[tile_info watch_on perf].each { |k| DevMenu.set(k.to_sym, true) }
  DevMenu.panels.each { |p| sp = Sprite_DevPanel.new(p); 31.times { sp.update } }
end
dump_windows(out, 'map')
puts "wrote #{out}"
