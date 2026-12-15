require_relative 'harness'
# Any-Sanity Encounters (Scripts/AnySanityEncounters.rb, installed by hand, not part of the pack):
# the Sanity-0-only events show up at any Sanity, nothing else changes.
EXTRA = Cfg.mod('AnySanityEncounters')
(puts "  skipped: #{EXTRA} not found"; exit 0) unless File.exist?(EXTRA)
eval(File.read(EXTRA, encoding: 'UTF-8'), TOPLEVEL_BINDING, 'AnySanityEncounters.rb') unless defined?(AnySanityEncounters)
class Tone
  attr_accessor :red, :green, :blue, :gray
  def initialize(r = 0, g = 0, b = 0, gr = 0); @red, @green, @blue, @gray = r, g, b, gr; end
  def set(*a); a[0].is_a?(Tone) ? (@red, @green, @blue, @gray = a[0].red, a[0].green, a[0].blue, a[0].gray) : (@red, @green, @blue, @gray = a[0], a[1], a[2], a[3] || 0); self; end
end
M = AnySanityEncounters
def set_opts(on); %i[ENABLED VESSEL_BOSS EXTRA_ENEMIES DUCKS GRAVES_CHILDREN].each { |c| M.send(:remove_const, c); M.const_set(c, on) }; end
def page_no(map, ev)
  $game_map.setup(map) unless $game_map.map_id == map
  $game_map.refresh
  e = $game_map.events[ev]; pg = e.instance_variable_get(:@page)
  pg ? e.instance_variable_get(:@event).pages.index(pg) + 1 : 0
end
def shown?(map, ev); $game_map.setup(map) unless $game_map.map_id == map; $game_map.refresh; e = $game_map.events[ev]; !e.character_name.to_s.empty? || e.tile_id > 0; end
# run the map's parallel events for a while; count frames an event had no picture
def blink_frames(map, ids, frames = 120, settle = 0)
  $game_map.setup(map); $game_map.refresh; gone = 0
  (settle + frames).times do |f|
    gone = 0 if f == settle
    $game_map.refresh if $game_map.need_refresh
    $game_map.events.each_value { |e| it = e.instance_variable_get(:@interpreter); if it; it.setup(e.instance_variable_get(:@list), e.id) unless it.running?; it.update; end }
    ids.each { |i| $game_map.events[i].update }                     # move routes the events set on themselves
    ids.each { |i| e = $game_map.events[i]; gone += 1 if e.character_name.to_s.empty? && e.tile_id == 0 }
  end
  gone
end
def selfsw(map, ev, ch, v); $game_self_switches[[map, ev, ch]] = v; end
def reset_vessel; $game_switches[432] = false; $game_switches[353] = false; %w[A B C D].each { |c| selfsw(376, 114, c, false) }; end

map_scene
def $fake_set.method_missing(*a); nil; end
$game_variables[23] = 100
set_opts(false)
reset_vessel; $game_switches[432] = true
check "script off: Nameless One hidden at Sanity 100 (game's own blank page #{page_no(376, 114)})", page_no(376, 114) == 5 && !shown?(376, 114)
check "script off: ducks hidden at Sanity 100", !shown?(18, 54)
check "script off: Deathcaller Angel hidden at Sanity 100", !shown?(230, 3)
$game_variables[23] = 0
check "script off: children gone at Sanity 0", !shown?(197, 42)

set_opts(true)
$game_variables[23] = 100
reset_vessel
check "Nameless One NOT there before Wrapped Agony is beaten", page_no(376, 114) == 0 && !shown?(376, 114)
$game_switches[432] = true
check "Nameless One there after Wrapped Agony (page #{page_no(376, 114)}), at Sanity 100", page_no(376, 114) == 1 && shown?(376, 114)
e = $game_map.events[114]
check "  touching him starts the fight", e.trigger == 2 && e.list.any? { |c| c.code == 301 && c.parameters[1] == 193 }
selfsw(376, 114, 'C', true); $game_switches[353] = true
check "Nameless One gone for good once beaten (page #{page_no(376, 114)})", !shown?(376, 114)
selfsw(376, 114, 'C', false)
check "  even if only the 'beaten' switch is set", !shown?(376, 114)
reset_vessel
[50, 1, 0].each do |m|
  $game_variables[23] = m; $game_switches[432] = true
  check "Nameless One there at Sanity #{m}", shown?(376, 114)
end
$game_variables[23] = 100
[[230, [3, 4, 5, 7], 'Corpse Storage'], [255, [36, 37, 41], 'Slaughter Ground']].each do |map, ids, nm|
  check "#{nm}: all Deathcaller Angels there at Sanity 100", ids.all? { |i| shown?(map, i) }
end
[[18, [54, 55, 56], 'Sewer'], [180, [103, 105, 106], 'City of Unending Rain'], [346, [68, 69, 70, 71, 72], 'river']].each do |map, ids, nm|
  check "#{nm}: ducks there at Sanity 100", ids.all? { |i| shown?(map, i) }
  g = blink_frames(map, ids)
  check "#{nm}: ducks stay put while their events run (frames missing: #{g})", g == 0
end
$game_variables[23] = 0
g = blink_frames(197, [42, 43, 44, 45], 120, 30)
check "Nameless Graves: children there at Sanity 0", [42, 43, 44, 45].all? { |i| e = $game_map.events[i]; !e.character_name.to_s.empty? }
check "Nameless Graves: children don't flicker at Sanity 0 (frames missing: #{g})", g == 0
$game_variables[23] = 60
g = blink_frames(197, [42, 43, 44, 45], 120, 30)
check "Nameless Graves: children as normal at Sanity 60 (frames missing: #{g})", g == 0

# nothing else is touched
check "real Sanity never changed by any of this", $game_variables[23] == 60
$game_variables[23] = 70
$game_map.setup(107); $game_map.refresh
it = Game_Interpreter.new; it.setup([RPG::EventCommand.new(111, 0, [1, 23, 0, 50, 1]), RPG::EventCommand.new(121, 1, [900, 900, 0]), RPG::EventCommand.new(0, 1, []), RPG::EventCommand.new(412, 0, []), RPG::EventCommand.new(0, 0, [])], 23)
it.update
check "other events still see your real Sanity (an invasion's 'Sanity >= 50' check passes at 70)", $game_switches[900] == true
$game_switches[900] = false
it = Game_Interpreter.new; it.setup([RPG::EventCommand.new(111, 0, [1, 23, 0, 1, 2]), RPG::EventCommand.new(121, 1, [901, 901, 0]), RPG::EventCommand.new(0, 1, []), RPG::EventCommand.new(412, 0, []), RPG::EventCommand.new(0, 0, [])], 54)
$game_map.setup(18); it.instance_variable_set(:@map_id, 18); it.update
check "a duck's own 'Sanity < 1' check sees 0", $game_switches[901] == true
dumped = Marshal.load(Marshal.dump($game_variables))
check "save data holds your real Sanity", dumped[23] == 70
$game_switches[432] = true; reset_vessel; $game_switches[432] = true
M.send(:remove_const, :VESSEL_BOSS); M.const_set(:VESSEL_BOSS, false)
check "VESSEL_BOSS = false: back to the game's own rule", !shown?(376, 114)
M.send(:remove_const, :DUCKS); M.const_set(:DUCKS, false)
check "DUCKS = false: back to the game's own rule", !shown?(18, 54)
M.send(:remove_const, :ENABLED); M.const_set(:ENABLED, false)
check "ENABLED = false: nothing shown", !shown?(230, 3)
finish
