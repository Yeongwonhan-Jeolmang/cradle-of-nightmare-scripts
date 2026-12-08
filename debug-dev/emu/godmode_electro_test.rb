# God Mode vs. the Corridor electrocution (map 49), with "block scripted deaths" on.
#   God Mode ON : the electrocution never fires and you can move again.
#   God Mode OFF: the game's own electrocution still happens (the mod stays out of the way).
require_relative 'harness'
class Tone   # the stub has no Tone; the map's tint commands need one
  attr_accessor :red, :green, :blue, :gray
  def initialize(r = 0, g = 0, b = 0, gr = 0); @red, @green, @blue, @gray = r, g, b, gr; end
  def set(*a); a[0].is_a?(Tone) ? (@red, @green, @blue, @gray = a[0].red, a[0].green, a[0].blue, a[0].gray) : (@red, @green, @blue, @gray = a[0], a[1], a[2], a[3] || 0); self; end
  def self._load(str); t = allocate; t.red, t.green, t.blue, t.gray = str.unpack("E4"); t; end
end
module GodMode
  class << self
    alias t_opt opt
    def opt(name); name == :BLOCK_SCRIPTED_DEATHS ? true : t_opt(name); end
  end
end

# Stands the player on a live tile for 10 seconds (600 frames).
# Returns [frames the electrocution switch was on, frames spent in autorun].
def run_corridor(god_mode)
  GodMode.instance_variable_set(:@enabled, god_mode)
  [117, 118, 52].each { |s| $game_switches[s] = false }
  $game_party.leader.recover_all
  $game_map.setup(49)
  $game_player.moveto(9, 8)             # standing on an electrified tile
  $game_switches[117] = true            # the current is on
  $game_map.refresh
  shocked = autorun = 0
  600.times do
    $game_map.refresh if $game_map.need_refresh
    $game_player.animation_id = 0; $game_map.events.each_value { |e| e.animation_id = 0 }   # no screen: animations end at once
    $game_map.events.each_value do |e|
      it = e.instance_variable_get(:@interpreter)
      next unless it
      it.setup(e.instance_variable_get(:@list), e.id) unless it.running?
      it.update
    end
    $game_map.send(:update_interpreter)
    shocked += 1 if $game_switches[118]
    $game_map.screen.update
    autorun += 1 if $game_map.interpreter.running?
  end
  [shocked, autorun]
end

puts "God Mode ON"
shocked, autorun = run_corridor(true)
check "electrocution never triggers", shocked == 0
check "autorun ends, so you can move again (#{autorun}/600 frames)", !$game_map.interpreter.running? && autorun < 600
check "player not left frozen (switch 52 off)", !$game_switches[52]
check "still alive", $game_party.leader.hp > 0

puts "God Mode OFF"
shocked, autorun = run_corridor(false)
check "the game's electrocution happens as normal (#{shocked} frames)", shocked > 0
finish
