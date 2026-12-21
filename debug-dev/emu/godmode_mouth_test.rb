# God Mode vs. the chewing mouths on the floor (Big Public Bathroom, map 99;
# also Room No. 3 and the outhouse): step on one and it eats you, spits you
# out, and calls the death sequence, then fades the screen out.
#   Scripted deaths blocked: you're spat out and carry on, with the screen
#     faded back in (before, it stayed black for good).
#   Not blocked / God Mode off: the game's own death sequence runs as normal.
require_relative 'harness'
class Tone   # the stub has no Tone; the map's tint commands need one
  attr_accessor :red, :green, :blue, :gray
  def initialize(r = 0, g = 0, b = 0, gr = 0); @red, @green, @blue, @gray = r, g, b, gr; end
  def set(*a); a[0].is_a?(Tone) ? (@red, @green, @blue, @gray = a[0].red, a[0].green, a[0].blue, a[0].gray) : (@red, @green, @blue, @gray = a[0], a[1], a[2], a[3] || 0); self; end
  def self._load(str); t = allocate; t.red, t.green, t.blue, t.gray = str.unpack("E4"); t; end
end
$block = true
module GodMode
  class << self
    alias t_opt opt
    def opt(name); name == :BLOCK_SCRIPTED_DEATHS ? $block : t_opt(name); end
  end
end
map_scene

# Steps on the mouth at (19,54) and plays 15 seconds. Returns what's left.
def eaten(god_mode, block)
  GodMode.instance_variable_set(:@enabled, god_mode)
  $block = block
  $game_switches[463] = false
  $game_self_switches[[99, 124, "A"]] = false
  $game_map.setup(99)
  $game_player.moveto(19, 53); $game_player.set_direction(2)
  $game_player.opacity = 255; $game_player.instance_variable_set(:@transparent, false)
  $game_map.screen.start_fadein(1); $game_map.screen.update
  $game_map.refresh
  4.times { $game_player.update }                       # stand a moment: God Mode notes the safe spot
  $game_self_switches[[99, 124, "A"]] = true            # what stepping on it does (its touch page)
  $game_map.refresh
  transfer = nil
  900.times do
    $game_map.refresh if $game_map.need_refresh
    ([$game_player] + $game_map.events.values).each { |c| c.animation_id = 0; c.balloon_id = 0 }
    $game_player.update
    $game_map.events.each_value { |e| (e.update rescue nil) }
    $game_map.send(:update_interpreter)
    $game_map.screen.update
    transfer ||= $game_player.new_map_id if $game_player.transfer?
    $game_player.instance_variable_set(:@transferring, false) if $game_player.transfer?   # stay here to look
    $game_message.clear
  end
  { :bright => $game_map.screen.brightness, :running => $game_map.interpreter.running?, :transfer => transfer,
    :visible => !$game_player.transparent && $game_player.opacity > 0, :death_switch => $game_switches[463], :hp => $game_party.leader.hp }
end

r = eaten(true, true)
puts "God Mode, scripted deaths blocked: #{r.inspect}"
check "you're spat out and the screen comes back (brightness #{r[:bright]})", r[:bright] == 255 && !r[:running] && r[:visible]
check "...no death: no respawn trip, the trap's death switch is off", r[:transfer].nil? && !r[:death_switch] && r[:hp] > 0
check "...and it's ready to bite again next time, like the game's own", !$game_self_switches[[99, 124, "A"]]

r = eaten(true, false)
puts "God Mode, scripted deaths allowed: #{r.inspect}"
check "the game's death sequence runs (respawn trip to map #{r[:transfer].inspect})", !r[:transfer].nil?

r = eaten(false, true)
puts "God Mode off: #{r.inspect}"
check "the game's death sequence runs", !r[:transfer].nil?
finish
