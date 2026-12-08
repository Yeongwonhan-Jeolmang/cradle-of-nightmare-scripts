require_relative 'harness'
class Tone; attr_reader :v; def self._load(s); t=allocate; t.instance_variable_set(:@v, s.unpack("E4")); t; end; def to_a; @v || [0,0,0,0]; end; end
$snd = {}
class RPG::BGM; def play(pos=0); $snd[:bgm]=name; end; def self.fade(t); $snd[:bgm]=nil; end; def self.stop; $snd[:bgm]=nil; end; end
class RPG::BGS; def play(pos=0); $snd[:bgs]=name; end; def self.fade(t); $snd[:bgs]=nil; end; def self.stop; $snd[:bgs]=nil; end; end
def run(frames=900)
  frames.times do
    $game_map.interpreter.update
    $game_map.screen.update
    $game_player.perform_transfer if $game_player.transfer?
    break unless $game_map.interpreter.running?
  end
end
def setup_start
  $game_map.setup(192); $game_player.moveto(10, 10)
  $game_switches[364] = false; $game_switches[367] = false; $game_switches[555] = true
  $game_map.screen.pictures[90].show("x", 0, 0, 0, 100, 100, 255, 0)
  $game_map.screen.change_weather(:rain, 5, 0)
  $snd = { :bgm => "old", :bgs => "Quake" }
  $game_party.instance_variable_set(:@actors, [1, 7])
end
def state
  s = $game_map.screen
  { map: $game_map.map_id, pos: [$game_player.x, $game_player.y], pic90: s.pictures[90].name, weather: s.weather_type,
    bright: s.brightness, s364: $game_switches[364], s367: $game_switches[367], s555: $game_switches[555], s484: $game_switches[484],
    party: $game_party.instance_variable_get(:@actors).dup, speed: $game_player.move_speed, bgs: $snd[:bgs], bgm: $snd[:bgm], menu: $game_system.menu_disabled }
end
w = load_data("Data/Map023.rvdata2")
dests = BasketTeleport.destinations rescue nil
[[3, "Cemetery of Coffins"], [4, "Ashen Ballroom"], [39, "Stairs (no music)"]].each do |evid, label|
  page = w.events[evid].pages.last
  mv = page.list.find { |c| c.code == 201 }
  # --- real route: go to the world map, its arrival event runs, then pick the destination
  setup_start
  $game_map.setup(23); $game_player.moveto(15, 15)
  $game_map.interpreter.setup(w.events[1].pages[0].list, 1); run
  $game_map.setup(23) if $game_map.map_id != 23
  $game_map.interpreter.setup(page.list, evid); run
  real = state
  # --- teleport
  setup_start
  d = BasketTeleport::Destination.new(label, mv.parameters[1], mv.parameters[2], mv.parameters[3], mv.parameters[4], true, page.list)
  BasketTeleport.travel(d); run
  tp = state
  diff = real.keys.select { |k| real[k] != tp[k] }
  check "#{label}: same result as the world map#{diff.empty? ? '' : ' DIFF ' + diff.map { |k| "#{k}: real=#{real[k].inspect} tp=#{tp[k].inspect}" }.join('; ')}", diff.empty?
  puts "    #{tp.inspect}" if evid == 3
end
$game_switches[364] = false
$game_map.setup(192)
check "blocked while the sanity display is off (story sequence)", BasketTeleport.blocked?
$game_switches[364] = true
check "open in normal play", !BasketTeleport.blocked?
finish
