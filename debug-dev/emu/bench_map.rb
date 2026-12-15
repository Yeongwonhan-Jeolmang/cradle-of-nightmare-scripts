# How much time the mods add to each map frame (game logic only, no drawing).
#
#   ruby emu/bench_map.rb          -> all mods
#   ruby emu/bench_map.rb --none   -> no mods, for comparison
#   ON=1 ruby emu/bench_map.rb     -> with Freeze Enemies and Stealth Mode switched on
#
# Runs 600 frames on five busy maps. Compare the two runs: the difference is
# what the mods cost. Times are for modern Ruby; the game's own is slower,
# so look at the difference, not the numbers themselves.
if ARGV == ['--none']
  require 'tmpdir'
  none = File.join(Dir.tmpdir, 'con_no_mods.rb'); File.write(none, "")
  ARGV.replace([none])
end
require_relative 'harness'
class Tone   # the stub has no Tone; the map's tint commands need one
  attr_accessor :red, :green, :blue, :gray
  def initialize(r = 0, g = 0, b = 0, gr = 0); @red, @green, @blue, @gray = r, g, b, gr; end
  def set(*a); a[0].is_a?(Tone) ? (@red, @green, @blue, @gray = a[0].red, a[0].green, a[0].blue, a[0].gray) : (@red, @green, @blue, @gray = a[0], a[1], a[2], a[3] || 0); self; end
  def self._load(str); t = allocate; t.red, t.green, t.blue, t.gray = str.unpack("E4"); t; end
end

MAPS = [7, 143, 91, 34, 136]
def bench(frames = 600)
  out = {}
  MAPS.each do |id|
    $game_map.setup(id); $game_player.moveto($game_map.width / 2, $game_map.height / 2)
    sc = map_scene
    hooks = Scene_Map.instance_methods.grep(/_check_open\z|check_godmode|_update_arrow/) rescue []
    $game_map.events.each_value { |e| e.animation_id = 0 }
    step = lambda do
      Input.update
      $game_map.refresh if $game_map.need_refresh
      $game_map.events.each_value { |e| (e.update rescue nil) }
      $game_map.instance_variable_get(:@common_events).each { |c| (c.update rescue nil) } rescue nil
      ($game_map.send(:update_interpreter) rescue nil)
      $game_player.update rescue nil
      $game_map.screen.update rescue nil
    end
    60.times { step.call }
    t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    frames.times do
      step.call
      hooks.each { |h| sc.send(h) rescue nil }
    end
    out[id] = [(Process.clock_gettime(Process::CLOCK_MONOTONIC) - t) * 1000.0 / frames, $game_map.events.size]
  end
  out
end
if ENV['ON']
  FreezeEnemies.set(true) rescue nil
  StealthMode.set(true) rescue (StealthMode.instance_variable_set(:@enabled, true) rescue nil)
end
r = bench
puts "RESULT " + r.map { |id, (ms, n)| "M#{id}(#{n} events)=#{'%.3f' % ms}ms" }.join("  ")
