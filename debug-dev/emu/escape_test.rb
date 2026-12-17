# Always Escape, through the game's own escape code (BattleManager and the
# escape script on top of it): escapes always work where the game lets you
# run, and nothing changes where it doesn't.
require_relative '../config'
ARGV.replace(%w[AlwaysEscape ModMenu].map { |m| Cfg.mod(m) }) if ARGV.empty?
require_relative 'harness'
menu = defined?(ModSettings)
File.delete('ModToggles.dat') if File.exist?('ModToggles.dat')
set = lambda do |v|
  if menu then ModSettings.set_opt(AlwaysEscape, :ENABLED, v)
  else AlwaysEscape.send(:remove_const, :ENABLED); AlwaysEscape.const_set(:ENABLED, v)
  end
end
check "off until switched on in the Mod Menu (it's a cheat)", !AlwaysEscape.opt(:ENABLED) if menu

# The worst case: enemies much faster than you (the lowest chance the game
# allows, 40%), and a roll of 0.95, so a normal escape fails.
troop = $data_troops.index { |t| t && !t.members.empty? }
$game_troop.define_singleton_method(:esc_agi) { 999 }
def rand(*a); a.empty? ? 0.95 : super; end
BattleManager.singleton_class.send(:define_method, :rand) { |*a| a.empty? ? 0.95 : Kernel.rand(*a) }
SceneManager.define_singleton_method(:return) { }   # stay out of the scene stack
try = lambda do |can_escape|
  BattleManager.setup(troop, can_escape, false)
  BattleManager.save_bgm_and_bgs   # as the game does when a battle starts
  $game_switches[291] = false
  ok = BattleManager.process_escape
  [ok, $game_switches[291]]
end

set.(false)
check "off: a slow party's escape fails, like the normal game", try.(true) == [false, false]
set.(true)
check "on: the same escape works (and counts as an escape for the events after it)", try.(true) == [true, true]
check "on: it works every time", 5.times.all? { try.(true)[0] }

# Fights the game doesn't let you run from stay that way
BattleManager.setup(troop, false, false)
check "story/boss fight (Escape greyed out): still can't escape", !BattleManager.can_escape?
check "...and the chance isn't touched there", (BattleManager.make_escape_ratio; BattleManager.instance_variable_get(:@escape_ratio) < 1.0)
a = $game_party.members[0]
a.add_state(15)
BattleManager.setup(troop, true, false)
check "the \"No retreat\" status still blocks escaping", !BattleManager.can_escape? && !AlwaysEscape.active?
a.remove_state(15)
check "...and escaping works again once it's gone", BattleManager.can_escape? && try.(true)[0]

# Switching it off mid-fight takes effect on the next try
BattleManager.setup(troop, true, false)
BattleManager.save_bgm_and_bgs
set.(false)
check "off mid-fight: the next try uses the normal chance again", BattleManager.process_escape == false
set.(true)
finish
