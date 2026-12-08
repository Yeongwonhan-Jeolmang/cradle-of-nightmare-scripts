require_relative 'harness'
class Tone
  attr_accessor :red, :green, :blue, :gray
  def initialize(r = 0, g = 0, b = 0, gr = 0); @red, @green, @blue, @gray = r, g, b, gr; end
  def set(*a); a[0].is_a?(Tone) ? (@red, @green, @blue, @gray = a[0].red, a[0].green, a[0].blue, a[0].gray) : (@red, @green, @blue, @gray = a[0], a[1], a[2], a[3] || 0); self; end
  def self._load(str); t = allocate; t.red, t.green, t.blue, t.gray = str.unpack("E4"); t; end
end
module GodMode
  class << self
    alias t_opt opt
    def opt(name); name == :BLOCK_SCRIPTED_DEATHS ? $block : t_opt(name); end
  end
end
def run_map(frames)
  routes = 0; frozen = 0
  frames.times do
    $game_map.refresh if $game_map.need_refresh
    $game_player.animation_id = 0; $game_map.events.each_value { |e| e.animation_id = 0 }
    $game_map.events.each_value { |e| it = e.instance_variable_get(:@interpreter); if it; it.setup(e.instance_variable_get(:@list), e.id) unless it.running?; it.update rescue nil; end }
    $game_map.events.each_value { |e| e.send(:check_event_trigger_auto) rescue nil }
    $game_map.send(:update_interpreter) rescue nil
    mr = $game_player.instance_variable_get(:@move_route)
    routes += 1 if $game_player.instance_variable_get(:@move_route_forcing) && mr && mr.list.first && mr.list.first.code == 12
    frozen += 1 if $game_switches[133] || $game_switches[371]
    $game_player.instance_variable_set(:@move_route_forcing, false)
    $game_map.screen.update
  end
  [routes, frozen]
end
def blight_case(god)
  GodMode.instance_variable_set(:@enabled, god); $block = false
  $game_map.setup(70); $game_player.moveto(10, 10)
  $game_variables[30] = 100        # the Blighted bar fills (written the way the game's bar does)
  r, f = run_map(120)
  [ $game_variables[30], r ]
end
def horror_case(god, block)
  GodMode.instance_variable_set(:@enabled, god); $block = block
  $game_map.setup(317); $game_player.moveto(10, 10)
  $game_variables[31] = 100        # the Horror bar fills
  $game_switches[461] = true if $game_variables[31] >= 100   # what CE192 does next
  $game_map.refresh
  active = [317, 330].any? { |mid| $game_map.setup(mid); $game_map.refresh
    ev = $game_map.events.values.find { |e| e.instance_variable_get(:@page) && e.instance_variable_get(:@page).condition.switch1_valid && e.instance_variable_get(:@page).condition.switch1_id == 461 }
    !ev.nil? }
  v = $game_variables[31]; $game_switches[461] = false
  [ v, active ? 1 : 0 ]
end
v, r = blight_case(true)
check "Blight bar with God Mode: resets instead of filling (V30=#{v})", v == 0
check "Blight with God Mode: no knock-back (forced steps: #{r})", r == 0
v, r = blight_case(false)
check "Blight without God Mode: normal knock-back (forced steps: #{r})", r > 0
v, f = horror_case(true, true)
check "Horror bar with God Mode + blocked deaths: resets (V31=#{v})", v == 0
check "Horror with God Mode + blocked deaths: stagger event never starts", f == 0
v, f = horror_case(true, false)
check "Horror with God Mode but deaths NOT blocked: stagger as normal", v == 100 && f > 0
v, f = horror_case(false, true)
check "Horror without God Mode: stagger event starts as normal", f > 0
finish
