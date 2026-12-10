require_relative 'harness'
# Charge Warning labels: their own layer above the battle screen, on screen,
# never on top of each other, the boss HP bar or an open menu window.
$game_party.instance_variable_set(:@in_battle, true)
Fake = Struct.new(:battler, :x, :y)
def overlap?(a, b); a[0] < b[0] + b[2] && b[0] < a[0] + a[2] && a[1] < b[1] + b[3] && b[1] < a[1] + a[3]; end
def rect(l); [l.x, l.y, l.bitmap.width, l.bitmap.height]; end
def charging(i); e = Game_Enemy.new(i, 78); e.add_state(48); e; end
ss = Spriteset_Battle.allocate
scene = Scene_Battle.allocate
SceneManager.instance_variable_set(:@scene, scene)
# three enemies close together, one at the very top, one at the screen's right edge
ss.instance_variable_set(:@enemy_sprites, [Fake.new(charging(0), 300, 200), Fake.new(charging(1), 320, 205), Fake.new(charging(2), 310, 12), Fake.new(charging(3), Graphics.width - 5, 220), Fake.new(Game_Enemy.new(4, 78), 100, 200)])
ss.chargewarning_update_labels
labels = ss.instance_variable_get(:@chargewarning).values
shown = labels.select(&:visible)
vp = ss.instance_variable_get(:@chargewarning_viewport)
check "labels have their own layer above battle menus (z #{vp.z}) and below message boxes", vp.z > 100 && vp.z < 200 && labels.all? { |l| l.viewport == vp }
check "only charging enemies get a label (#{shown.size} of #{labels.size})", shown.size == 4
check "labels stay fully on screen", shown.all? { |l| l.x >= 0 && l.y >= 0 && l.x + l.bitmap.width <= Graphics.width && l.y + l.bitmap.height <= Graphics.height }
check "labels never cover each other", shown.combination(2).none? { |a, b| overlap?(rect(a), rect(b)) }
check "the label text isn't cut off (widest #{shown.map { |l| l.bitmap.width }.max}px)", shown.all? { |l| l.bitmap.width > 150 }
# an open skill window over the enemies
w = Window_Base.new(200, 150, 300, 120)
scene.instance_variable_set(:@skill_window, w)
ss.chargewarning_update_labels
check "labels move off an open menu window", shown.none? { |l| overlap?(rect(l), [200, 150, 300, 120]) }
check "  ...and still don't cover each other", shown.combination(2).none? { |a, b| overlap?(rect(a), rect(b)) }
w.openness = 0
ss.chargewarning_update_labels
check "a closed window doesn't push them around", shown.any? { |l| overlap?(rect(l), [200, 150, 300, 120]) }
# the Damage Log panel (frameless, but its text is drawn above the labels)
dl = Window_Base.new(Graphics.width - 360, 0, 360, 130); dl.opacity = 0
scene.instance_variable_set(:@damagelog_window, dl)
ss.chargewarning_update_labels
check "labels stay off the Damage Log panel", shown.none? { |l| overlap?(rect(l), [Graphics.width - 360, 0, 360, 130]) }
scene.remove_instance_variable(:@damagelog_window)
# the boss HP bar
bhp = Object.new; lay = Sprite.new; lay.bitmap = Bitmap.new(340, 50); lay.x = 165; lay.y = 160
bhp.instance_variable_set(:@layout, lay); ss.instance_variable_set(:@boss_hp_meter, bhp)
ss.chargewarning_update_labels
check "labels stay off the boss HP bar and its name", shown.none? { |l| overlap?(rect(l), [165, 134, 340, 76]) }
ChargeWarning.send(:remove_const, :ENABLED); ChargeWarning.const_set(:ENABLED, false)
ss.chargewarning_update_labels
check "switched off: no labels", labels.none?(&:visible)
ss.instance_variable_set(:@chargewarning_dispose_called, true)
class Spriteset_Battle; def chargewarning_dispose; end; end
ss.dispose
check "dispose cleans up the labels and their layer", ss.instance_variable_get(:@chargewarning).nil? && ss.instance_variable_get(:@chargewarning_viewport).nil? && labels.all?(&:disposed?)
finish
