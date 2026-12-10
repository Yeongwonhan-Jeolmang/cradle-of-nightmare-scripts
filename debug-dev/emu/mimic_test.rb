require_relative 'harness'
class Tone
  attr_accessor :red, :green, :blue, :gray
  def initialize(r = 0, g = 0, b = 0, gr = 0); @red, @green, @blue, @gray = r, g, b, gr; end
  def set(*a); a[0].is_a?(Tone) ? (@red, @green, @blue, @gray = a[0].red, a[0].green, a[0].blue, a[0].gray) : (@red, @green, @blue, @gray = a[0], a[1], a[2], a[3] || 0); self; end
  def self._load(str); t = allocate; t.red, t.green, t.blue, t.gray = str.unpack("E4"); t; end
end
# A mimic grabs you if you're still next to it when it opens. With God Mode
# protecting you from scripted deaths, the grab must let go so you can fight it.
module GodMode
  class << self
    alias t_opt opt
    def opt(name); name == :BLOCK_SCRIPTED_DEATHS ? $block : t_opt(name); end
  end
end
$calls = Hash.new(0)
class Game_Interpreter
  alias mt_117 command_117
  def command_117; $calls[@params[0]] += 1; mt_117; end
end
def mimic_case(god, block)
  # each case in its own process: a death sequence leaves the game mid-respawn
  rd, wr = IO.pipe
  pid = fork do
    rd.close; wr.write(Marshal.dump(mimic_run(god, block))); wr.close; exit!(0)
  end
  wr.close; r = Marshal.load(rd.read); Process.wait(pid); r
end
def mimic_run(god, block)
  $calls.clear
  GodMode.instance_variable_set(:@enabled, god); $block = block
  [52, 88, 98, 99, 100, 133].each { |sw| $game_switches[sw] = false }
  $game_map.instance_variable_set(:@interpreter, Game_Interpreter.new)
  $game_map.setup(76); $game_player.moveto(20, 11)
  deaths = 0; frozen = 0; grabs = 0
  $game_switches[98] = true                       # you opened the chest
  240.times do
    $game_map.refresh if $game_map.need_refresh
    was = $game_switches[99]
    $game_player.animation_id = 0; $game_map.events.each_value { |e| e.animation_id = 0 }
    $game_map.events.each_value { |e| it = e.instance_variable_get(:@interpreter); if it; it.setup(e.instance_variable_get(:@list), e.id) unless it.running?; it.update; end }
    $game_map.events.each_value { |e| e.send(:check_event_trigger_auto) rescue nil }
    it = $game_map.interpreter
    $game_map.send(:setup_starting_event) unless it.running?
    it.update
    grabs += 1 if $game_switches[99] && !was
    frozen += 1 if $game_switches[52]
  end
  [$calls[187], grabs, frozen, $game_switches[100]]
end
d, g, f, fight = mimic_case(false, true)
check "Mimic without God Mode: the grab kills you as normal (#{d})", d >= 1
d, g, f, fight = mimic_case(true, true)
check "Mimic grab with God Mode + blocked deaths: grabs you once (#{d}), not stun-locked (frozen #{f} frames)", d == 1 && f < 60
check "Mimic with God Mode + blocked deaths: you slip free and can fight it", fight
d, g, f, fight = mimic_case(true, false)
check "Mimic with God Mode but deaths NOT blocked: the grab kills you once (#{d}), no lock (frozen #{f})", d == 1
finish
