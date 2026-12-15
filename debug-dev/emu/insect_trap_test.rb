require_relative 'harness'
# Floor of Bone-Bound Insects lightning: standing on the ledge side when it
# strikes walks you off the ledge (see-through, fading out), then calls the
# death event. With God Mode blocking that death you must end up back on
# the walkway, visible, not stuck in the wall.
class Tone
  attr_accessor :red, :green, :blue, :gray
  def initialize(r = 0, g = 0, b = 0, gr = 0); @red, @green, @blue, @gray = r, g, b, gr; end
  def set(*a); a[0].is_a?(Tone) ? (@red, @green, @blue, @gray = a[0].red, a[0].green, a[0].blue, a[0].gray) : (@red, @green, @blue, @gray = a[0], a[1], a[2], a[3] || 0); self; end
end
module GodMode
  class << self
    alias t_opt opt
    def opt(name); name == :BLOCK_SCRIPTED_DEATHS ? $block : t_opt(name); end
  end
end
$calls = Hash.new(0)
class Game_Interpreter
  alias it_117 command_117
  def command_117; $calls[@params[0]] += 1; it_117; end
end
map_scene
def $fake_set.method_missing(*a); nil; end
def strike(*a); isolated { strike_run(*a) }; end
def strike_run(god, block, region, x = 14, y = 15)
  GodMode.instance_variable_set(:@enabled, god); $block = block; $calls.clear
  GodMode.instance_variable_set(:@safe_spot, nil)
  $game_map.setup(323); $game_player.moveto(x, y); $game_player.set_direction(2)
  $game_player.opacity = 255; $game_player.instance_variable_set(:@through, false)
  GodMode.remember_spot($game_player) if god
  $game_map.events.each_value { |e| e.instance_variable_set(:@interpreter, nil) unless e.id == 43 }
  ev = $game_map.events[43]
  $game_variables[87] = region; done = nil
  900.times do |f|
    ev.update; $game_player.update
    $game_player.animation_id = 0; ev.animation_id = 0
    $game_variables[87] = 0 if $calls[6] + $calls[34] > 0   # one strike only
    done ||= f if $calls[6] + $calls[34] > 0
    break if done && f > done + 60
  end
  p = $game_player
  { x: p.x, y: p.y, opacity: p.opacity, through: p.instance_variable_get(:@through), deaths: $calls[6], roll: $calls[34], stuck: GodMode.stranded?(p) }
end
r = strike(true, true, 6)
check "God Mode blocking deaths: back on the walkway (#{r[:x]},#{r[:y]}), visible, not see-through", r[:x] == 14 && r[:y] == 15 && r[:opacity] == 255 && !r[:through] && !r[:stuck]
r = strike(true, true, 1, 14, 14)
check "God Mode, walkway side: just knocked back a step (#{r[:x]},#{r[:y]}), never stranded", r[:y] == 15 && r[:opacity] == 255 && !r[:stuck]
# the remembered tile only updates while you stand on your own
GodMode.instance_variable_set(:@enabled, true)
$game_map.setup(323); $game_player.moveto(20, 14); GodMode.remember_spot($game_player)
$game_player.instance_variable_set(:@through, true); $game_player.moveto(20, 19); GodMode.remember_spot($game_player)
$game_player.instance_variable_set(:@through, false); $game_player.moveto(22, 14); $game_player.instance_variable_set(:@opacity, 180); GodMode.remember_spot($game_player)
check "a tile reached while dimmed by stealth is still remembered", GodMode.instance_variable_get(:@safe_spot)[1..2] == [22, 14]
$game_player.instance_variable_set(:@opacity, 255); $game_player.moveto(20, 14); GodMode.remember_spot($game_player)
$game_player.instance_variable_set(:@through, true); $game_player.moveto(20, 19); GodMode.remember_spot($game_player)
check "a tile reached while see-through isn't remembered", GodMode.instance_variable_get(:@safe_spot)[1..2] == [20, 14]
$game_player.instance_variable_set(:@through, false)
# a normal blocked death somewhere walkable doesn't move you
$game_player.moveto(18, 14); GodMode.remember_spot($game_player); $game_player.moveto(19, 14)
$block = true; GodMode.after_blocked_death
check "a blocked death while standing on the walkway leaves you where you are", [$game_player.x, $game_player.y] == [19, 14]
# cases where you really die go last (see isolated in harness.rb)
r = strike(false, true, 6)
check "no God Mode, ledge side: the fall kills you (death called #{r[:deaths]}x)", r[:deaths] >= 1
r = strike(true, false, 6)
check "God Mode with deaths allowed: the fall still kills you", r[:deaths] >= 1
finish
