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
    def opt(name); return $block if name == :BLOCK_SCRIPTED_DEATHS; $opts.key?(name) ? $opts[name] : t_opt(name); end
  end
end
$opts = {}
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
def blight_case(god, opt = true)
  GodMode.instance_variable_set(:@enabled, god); $block = false; $opts = { :BLOCK_BLIGHT => opt }
  $game_map.setup(70); $game_player.moveto(10, 10)
  $game_variables[30] = 100        # the Blighted bar fills (written the way the game's bar does)
  r, f = run_map(120)
  [ $game_variables[30], r ]
end
def horror_case(god, block, opt = true)
  GodMode.instance_variable_set(:@enabled, god); $block = block; $opts = { :BLOCK_HORROR => opt }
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
# The Stumble bar on the Rubble Pile: stand on the shaky rubble (region 3) to
# fill it, then step onto the edge (region 13) where a full bar means a fatal fall.
def stumble_case(god)
  GodMode.instance_variable_set(:@enabled, god)
  [575, 595, 133].each { |sw| $game_switches[sw] = false }
  $game_variables[33] = 0
  $game_map.setup(252)
  shown = 0; peak = 0
  [[0, 19, 200], [15, 21, 60]].each do |x, y, frames|
    $game_player.moveto(x, y)
    frames.times do
      run_map(1)
      if $game_temp.varbar[3] && $game_temp.varbar[8] == 33   # what the bar window does each time it's shown
        shown += 1
        $game_temp.varbar[3] = false
        $game_variables[33] = [[$game_temp.varbar[1], $game_temp.varbar[2]].min, $game_temp.varbar[9]].max
      end
      peak = [peak, $game_variables[33]].max
    end
  end
  [peak, shown, $game_switches[575]]
end
peak, shown, fell = stumble_case(false)
check "Stumble without God Mode: bar shows and fills (peak #{peak}), you fall", shown > 0 && peak >= 80 && fell
peak, shown, fell = stumble_case(true)
check "Stumble with God Mode: bar never shows (#{shown}) or fills (peak #{peak}), no fall", shown == 0 && peak == 0 && !fell
GodMode.instance_variable_set(:@enabled, true)
$game_variables[33] = 50
check "Stumble with God Mode: anything that sets the bar is turned back to 0", $game_variables[33] == 0
# The leech-jar trap (common event 430): adds Leech Infestation 1-4 and costs HP.
def leech_case(god)
  GodMode.instance_variable_set(:@enabled, god)
  a = $game_actors[1]
  [533, 534, 535, 536].each { |st| a.remove_state(st) }
  a.recover_all
  it = Game_Interpreter.new
  it.setup($data_common_events[430].list)
  it.update while it.running?
  [[533, 534, 535, 536].count { |st| a.state?(st) }, a.hp == a.mhp]
end
n, full = leech_case(false)
check "Leech jar without God Mode: leeches (#{n} stages) and HP lost", n > 0 && !full
n, full = leech_case(true)
check "Leech jar with God Mode: no leeches (#{n}) and no HP lost", n == 0 && full
GodMode.instance_variable_set(:@enabled, false)
$game_actors[1].add_state(534)
GodMode.instance_variable_set(:@enabled, true)
GodMode.cleanse_party
check "turning God Mode on clears leeches you already have", !$game_actors[1].state?(534)
v, r = blight_case(true)
check "Blight bar with God Mode: resets instead of filling (V30=#{v})", v == 0
check "Blight with God Mode: no knock-back (forced steps: #{r})", r == 0
v, r = blight_case(false)
check "Blight without God Mode: normal knock-back (forced steps: #{r})", r > 0
v, r = blight_case(true, false)
check "Blight with God Mode but 'No blight build-up' off: bar fills (V30=#{v}), status still blocked (#{r})", v == 100 && r == 0
v, f = horror_case(true, false)
check "Horror bar with God Mode: resets even with deaths not blocked (V31=#{v})", v == 0
check "Horror with God Mode: stagger event never starts", f == 0
v, f = horror_case(true, true, false)
check "Horror with 'No horror build-up' off + blocked deaths: full bar still resets (V31=#{v})", v == 0 && f == 0
v, f = horror_case(true, false, false)
check "Horror with 'No horror build-up' off and deaths NOT blocked: stagger as normal", v == 100 && f > 0
v, f = horror_case(false, true)
check "Horror without God Mode: stagger event starts as normal", f > 0
$opts = {}
GodMode.instance_variable_set(:@enabled, true)
[[30, "Blight", 1], [31, "Horror", 20]].each do |var, name, bonus|
  $game_variables[var] = 0; $game_temp.varbar[3] = false
  it = Game_Interpreter.new; it.bar_v(var, bonus, 100, 0, name)
  check "#{name} bar with God Mode: never shown, stays 0", !$game_temp.varbar[3] && $game_variables[var] == 0
  $game_variables[var] = 7
  check "#{name} with God Mode: anything that sets the bar is turned back to 0", $game_variables[var] == 0
end
GodMode.instance_variable_set(:@enabled, false)
$game_variables[31] = 0; $game_temp.varbar[3] = false
Game_Interpreter.new.bar_v(31, 20, 100, 0, "Horror")
check "Horror bar without God Mode: shown as normal", $game_temp.varbar[3] && $game_temp.varbar[1] == 20
$game_temp.varbar[3] = false
finish
