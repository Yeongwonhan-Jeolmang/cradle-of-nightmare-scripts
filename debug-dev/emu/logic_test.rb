# Logic tests for Auto-Lantern, Freeze Enemies and Boss Tracker on real game data.
require_relative '../config'
require_relative '../tools/load'
$fail = 0
def check(name, cond); puts "#{cond ? 'PASS' : 'FAIL'}  #{name}"; $fail += 1 unless cond; end
# data objects: expose ivars as methods (like the real RPG:: classes)
module IvarAccess
  def method_missing(n, *a)
    iv = "@#{n.to_s.chomp('?')}"
    instance_variable_defined?(iv) ? instance_variable_get(iv) : super
  end
  def respond_to_missing?(n, p = false); instance_variable_defined?("@#{n.to_s.chomp('?')}") || super; end
end
class Object; include IvarAccess; end
class Color; def initialize(*a); end; end
class Win32API; def initialize(*a); end; def call(*a); 0; end; end
module Input; def self.update; end; end
module Graphics; def self.update; end; end
class Scene_Base; end; class Scene_Map < Scene_Base; def update; end; end

# ---- minimal game classes ----
class Game_Switches
  def initialize; @data = {}; end
  def [](id); !!@data[id]; end
  def []=(id, v); @data[id] = v; end
end
class Game_SelfSwitches
  def initialize; @data = {}; end
  def [](k); !!@data[k]; end
  def []=(k, v); @data[k] = v; end
end
class Game_Character; end
class Game_Event < Game_Character
  attr_accessor :moved, :move_route_forcing, :page
  def initialize(rpg_event); @event = rpg_event; @moved = 0; end
  def conditions_met?(page)
    c = page.condition
    return false if c.switch1_valid && !$game_switches[c.switch1_id]
    return false if c.switch2_valid && !$game_switches[c.switch2_id]
    true
  end
  def find_page; @event.pages.reverse.find { |pg| conditions_met?(pg) }; end
  def update_self_movement; @moved += 1; end
  def update_symbol_reaction; @reacted = true; end
  attr_reader :reacted
end
class Game_Interpreter
  attr_accessor :event_id, :ran
  def command_212; (@ran ||= []) << 212; end
  def command_213; (@ran ||= []) << 213; end
end
class GameMap
  attr_accessor :map_id, :events, :need_refresh
  def load(id)
    @map_id = id
    @map = rload(File.join(Cfg::DATA, "Map%03d.rvdata2" % id))
    @events = {}
    @map.events.each { |eid, ev| @events[eid] = Game_Event.new(ev) }
  end
end
$game_switches = Game_Switches.new
$game_self_switches = Game_SelfSwitches.new
$game_map = GameMap.new

load Cfg.mod('AutoLantern')
load Cfg.mod('FreezeEnemies')
# BossTracker needs window/scene base classes only for its UI part
class Window_Base; end; class Window_Selectable < Window_Base; end; class Scene_MenuBase; end
class Game_Interpreter; def command_301; end; end
module BattleManager; def self.process_victory; end; def self.process_abort; end; def self.process_defeat; end; end
class Game_System; end
load Cfg.mod('BossTracker')

puts "== Auto-Lantern"
$game_map.load(40)   # Hidden Passage: has the lantern event
check "lantern area detected (Hidden Passage)", AutoLantern.lantern_map?
check "switch 130 reads ON in a lantern area", $game_switches[130] == true
ctrl = $game_map.events[4]
check "lantern event 4 is recognised as the controller", AutoLantern.controller?(ctrl.instance_variable_get(:@event))
check "controller still sees the real switch (its 'run out' page stays off)", ctrl.find_page == ctrl.instance_variable_get(:@event).pages[0]
enemy = $game_map.events[8]
pg = enemy.find_page
check "fire-fearing enemy switches to its flinch page", pg == enemy.instance_variable_get(:@event).pages[3]
enemy.page = pg
it = Game_Interpreter.new; it.event_id = 8
it.command_212; it.command_213
check "quiet mode skips the looping flinch animation", it.ran.nil?
AutoLantern.send(:remove_const, :QUIET); AutoLantern.const_set(:QUIET, false)
it.command_212
check "animation plays when QUIET = false", it.ran == [212]
AutoLantern.send(:remove_const, :ENABLED); AutoLantern.const_set(:ENABLED, false)
check "switch reads OFF when the script is turned off", $game_switches[130] == false
AutoLantern.send(:remove_const, :ENABLED); AutoLantern.const_set(:ENABLED, true)
$game_switches[130] = false
$game_map.load(20)   # Ashen Ballroom: no lantern event
check "no effect outside lantern areas (Ashen Ballroom)", $game_switches[130] == false && !AutoLantern.lantern_map?
lantern_maps = Dir[File.join(Cfg::DATA, 'Map[0-9]*.rvdata2')].map { |f| f[/\d+/].to_i }.select { |id| $game_map.load(id); AutoLantern.lantern_map? }
check "12 lantern areas found (#{lantern_maps.inspect})", lantern_maps.size == 12

puts "== Freeze Enemies"
File.delete('ModToggles.dat') if File.exist?('ModToggles.dat')
def save_data(o, f); File.binwrite(f, Marshal.dump(o)); end
def load_data(f); Marshal.load(File.binread(f)); end
$game_map.load(40)
e = $game_map.events[8]; npc = $game_map.events[4]
FreezeEnemies.set(false)
e.update_self_movement
check "enemy moves while freeze is off", e.moved == 1
FreezeEnemies.set(true)
e.update_self_movement; e.update_symbol_reaction
check "enemy doesn't move while frozen", e.moved == 1
check "no 'spotted you' reaction while frozen", !e.reacted
npc.update_self_movement
check "non-enemy event still moves", npc.moved == 1
e.move_route_forcing = true; e.update_self_movement
check "cutscene-forced moves still happen", e.moved == 2
FreezeEnemies.instance_variable_set(:@enabled, nil)
check "setting remembered in ModToggles.dat", FreezeEnemies.enabled? == true
File.delete('ModToggles.dat')

puts "== Boss Tracker"
check "#{BossTracker::BOSSES.size} bosses listed (71 main + 3 optional)", BossTracker::BOSSES.size == 74
cc = BossTracker::BOSSES.find { |b| b[1] == 'Corpse Collector' }
check "nothing beaten on a new game", BossTracker::BOSSES.none? { |b| BossTracker.beaten?(b[4]) }
$game_switches[119] = true
check "Corpse Collector ticked by its kill switch (119)", BossTracker.beaten?(cc[4])
abyss = BossTracker::BOSSES.find { |b| b[1] == 'Corpse Collector of the Abyss' }
check "...but not Corpse Collector of the Abyss", !BossTracker.beaten?(abyss[4])
nl = BossTracker::BOSSES.find { |b| b[1] == 'Neck Lover' }
$game_self_switches[[99, 21, 'B']] = true
check "Neck Lover ticked by its event self-switch", BossTracker.beaten?(nl[4])
beacon = BossTracker::BOSSES.find { |b| b[1] == 'Beacon of The End' }
$game_switches[359] = true
check "Beacon not ticked after phase 2 only", !BossTracker.beaten?(beacon[4])
$game_switches[360] = true
check "Beacon ticked after the final phase", BossTracker.beaten?(beacon[4])
puts($fail == 0 ? "ALL PASSED" : "#{$fail} FAILED")
