$KEYS_DOWN = []
$NO_EXIT = true
require_relative 'standalone'   # loads game + mods from ARGV, runs its checks quietly
which = ENV['SCENE']
$WINDOWS.each(&:dispose); $SPRITES.each(&:dispose)
def find_skill(elem); $data_skills.compact.find { |s| s.damage && s.damage.element_id == elem && s.damage.type == 1 && s.id > 10 }; end
case which
when 'battle'
  $game_party.instance_variable_set(:@in_battle, true)
  OneHitKill.set(false) rescue nil
  a = $game_party.members[0]
  dev = Game_Enemy.new(0, 78); crow = Game_Enemy.new(1, 232)
  srand(3)
  [[dev, 14], [dev, 28], [dev, 21], [dev, 19], [crow, 3]].each do |tgt, el|
    sk = find_skill(el) or next
    tgt.item_apply(a, sk)
  end
  dev.item_apply(a, $data_skills[a.attack_skill_id])
  DamageLog.instance_variable_get(:@entries).each_with_index { |e, i| e[:crit] = true if i == 2 }
  DamageLog.instance_variable_set(:@version, DamageLog.version + 1)
  w = Window_DamageLog.new; w.update
  # charge label over the boss (render.py battle stand-in puts it at 333,280)
  dev.add_state(48)
  es = Struct.new(:battler, :x, :y).new(dev, 333, 280)
  lab = Sprite_ChargeWarning.new(nil, es); lab.update
  crow2 = Game_Enemy.new(2, 232)
  dump_windows(File.join(Cfg::OUT, 'ui_battle.json'), 'map')
when 'ending'
  [306, 309].each { |i| $game_party.gain_item($data_items[i], 1) }
  $game_variables[121] = 4; $game_variables[297] = 140; $game_variables[318] = 37
  $game_switches[360] = true; $game_switches[940] = true
  sc = Scene_EndingTracker.new; sc.start
  dump_windows(File.join(Cfg::OUT, 'ui_ending.json'), 'map')
when 'fang'
  $game_variables[121] = 4
  sc = Scene_FangYuTracker.new; sc.start
  dump_windows(File.join(Cfg::OUT, 'ui_fang.json'), 'map')
end
