require_relative 'harness'
$log = []
class RPG::BGS
  @@cur = nil
  def play(pos = 0); @@cur = self; $log << [:play, name]; end
  def self.last; @@cur || RPG::BGS.new; end
  def self.stop; @@cur = nil; $log << [:stop]; end
  def self.fade(t); @@cur = nil; $log << [:fade, t]; end
end
mk = ->(code, ind, params) { RPG::EventCommand.new(code, ind, params) }
ride = lambda do |map_id, event_id, dest|
  $game_map.setup(map_id); $game_player.moveto(5, 5)
  $log.clear
  list = [mk.(245, 0, [RPG::BGS.new("Quake", 65, 100)]), mk.(201, 0, [0, dest, 5, 5, 2, 2]), mk.(0, 0, [])]
  it = Game_Interpreter.new
  it.setup(list, event_id)
  it.update
  $game_player.perform_transfer if $game_player.transfer?
  6.times { it.update }
  $log
end
check "Basement Left Room Up -> Small Hideout: rumble fades (#{ride.(29, 66, 299).inspect})", $log.include?([:fade, 1000]) && $game_map.map_id == 299
check "Specimen Tomb down -> Transport Elevator Room: fades", ride.(75, 17, 359).include?([:fade, 1000]) && $game_map.map_id == 359
r = ride.(359, 2, 75)
check "ride to a map with its own sound: no extra fade (#{r.inspect})", !r.include?([:fade, 1000])
r = ride.(215, 1, 361)
check "non-elevator transfer carrying Quake: untouched", !r.include?([:fade, 1000])
check "flag cleared", !ElevatorSoundFix.pending?
finish
