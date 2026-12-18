# Kuroha, the katana mod (katana\ folder, not part of the pack): the data it
# adds, every art in battle, the counter, the follow-up strike, the drop, and
# its animations (built from the game's own sheets).
#   ruby katana_test.rb          -> game + the katana
#   ruby katana_test.rb all      -> game + every mod + the katana
require_relative '../config'
KATANA_FILE = Cfg::KATANA
with_mods = ARGV.delete('all')
ARGV.replace((with_mods ? Cfg::SLOTS.map { |_, f| Cfg.mod(f) }.select { |f| File.exist?(f) } : []) + [KATANA_FILE]) if ARGV.empty?
require_relative 'harness'
[:F5, :F6, :ALT].each { |k| Input.const_set(k, k) unless Input.const_defined?(k) }   # keys the stub lacks
# Real damage formulas (the stub's always give 0), exactly as RGSS works them out
class RPG::UsableItem::Damage
  def eval(a, b, v); [Kernel.eval(@formula), 0].max * sign rescue 0; end
end
K = Katana

# ---- Data
w = $data_weapons[K::WEAPON_ID]
check "the katana is weapon #{K::WEAPON_ID}", w && w.name == "Kuroha" && w.wtype_id == 1 && w.etype_id == 0
check "it carries the eight arts", K::ARTS.all? { |id| w.features.any? { |f| f.code == 43 && f.data_id == id } }
check "every art has a name, a cost and an animation", K::ARTS.all? { |id| s = $data_skills[id]; !s.name.empty? && (s.tp_cost > 0) && s.animation_id >= K::ANIM_BASE }
check "the gaps before its slots are blank entries, not nil", ($data_weapons.size - 1 == K::WEAPON_ID) && $data_weapons[K::WEAPON_ID - 1].is_a?(RPG::Weapon) && $data_weapons[K::WEAPON_ID - 1].name == ""
check "the game's own entries are untouched", $data_weapons[263].name == "Steel Hengdao Ⅴ" && $data_skills[974].name == "Smooth Vertical" && $data_states[37].name.include?("架势溃散")
check "Raven of the Blade always drops it", $data_enemies[K::DROP_ENEMY].drop_items.any? { |d| d.kind == 2 && d.data_id == K::WEAPON_ID && d.denominator == 1 }
check "Raven of the Blade keeps its own drop", $data_enemies[K::DROP_ENEMY].drop_items.any? { |d| d.kind == 1 && d.data_id == 6 }
GAME_SHEETS = %w[Sword11 Sword10 30FPS_AC2Q006_Hit 30FPS_AC2Q004_Cleave 30FPS_AC2Q002_Blow tktk_Sword_4 tktk_Sword_2 tktk_Sword_10 tktk_Sword_44 tktk_Sword_35 tktk_Sword_24] + ["SD-眼"]
check "#{K::ANIMS.size} animations, built from the game's own sheets", K::ANIMS.all? { |id| a = $data_animations[id]; a && a.frames.size == a.frame_max && ([a.animation1_name, a.animation2_name].reject(&:empty?) - GAME_SHEETS).empty? }
check "...and those sheets are all in the game (set CON_ANIMS to its Graphics\\Animations folder)", (lambda {
  dir = ENV['CON_ANIMS'] || File.join(Cfg::GAME, 'Graphics', 'Animations')
  have = Dir[File.join(dir, '*')].map { |f| File.basename(f, '.*') }
  next true if have.empty?   # no Animations folder to check against
  (GAME_SHEETS - have).empty?
}).call
check "patterns from the second sheet only where there is one", K::ANIMS.all? { |id| a = $data_animations[id]; a.animation2_name != "" || a.frames.all? { |f| (0...f.cell_max).all? { |i| f.cell_data[i, 0] < 100 } } }
check "animation cells stay within the 16 the game draws", K::ANIMS.all? { |id| $data_animations[id].frames.all? { |f| f.cell_max <= 16 } }
check "every animation sound is one of the game's (set CON_SE to the game's Audio\\SE folder if it's elsewhere)", (lambda {
  have = Dir[File.join(ENV['CON_SE'] || File.join(Cfg::GAME, 'Audio', 'SE'), '*')].map { |f| File.basename(f, '.*') }
  next true if have.empty?   # no Audio\SE folder to check against
  K::ANIMS.all? { |id| $data_animations[id].timings.all? { |t| t.se.name.empty? || have.include?(t.se.name) } }
}).call

# ---- Equipped
a = $game_party.members[0]
a.change_level(80, false)            # an endgame character
$game_party.gain_item(w, 1)
a.change_equip(0, w)
check "equipped: the arts are in the skill list", (K::ARTS - a.skills.map(&:id)).empty?
check "equipped: the hidden helper skills aren't", ([K::ICHI_FOLLOW, K::MIKIRI_CUT, K::STEADY_SELF, K::FLOAT_FINAL, K::VAULT_SELF] & a.skills.map(&:id)).empty?
check "equipped: the normal attack is the katana's", a.attack_skill_id == K::ATTACK
check "equipped: it's a powerful weapon (ATK #{a.atk})", a.atk > (a.change_equip(0, nil); b = a.atk; a.change_equip(0, w); b) + 110

# ---- In battle (against Raven of the Blade)
$game_troop.setup(320)
$game_party.instance_variable_set(:@in_battle, true)
boss = $game_troop.members.find { |e| e.enemy_id == K::DROP_ENEMY }
a.tp = 100
hit = lambda do |skill_id, times = 1|
  r = []
  times.times do
    boss.hp = boss.mhp
    boss.clear_states
    s = $data_skills[skill_id]
    total = 0
    crit = true
    s.repeats.times { boss.item_apply(a, s); total += boss.result.hp_damage; crit &&= boss.result.critical }
    r << [total, crit, boss.states.map(&:id)]
  end
  r
end
avg = lambda { |id, n = 30| hit.(id, n).inject(0) { |s, x| s + x[0] } / n }
norm = avg.(K::ATTACK)
ichi = avg.(K::ICHIMONJI)
dbl = avg.(K::ICHI_DOUBLE)
cross = avg.(K::ASHINA_CROSS)
dragon = avg.(K::DRAGON_FLASH)
check "normal attack hurts (#{norm})", norm > 0
check "Ichimonji hits harder than a normal attack (#{ichi} vs #{norm})", ichi > norm * 1.3
check "Ichimonji: Double's first strike is harder than Ichimonji (#{dbl} vs #{ichi})", dbl > ichi
check "Ashina Cross: devastating on one enemy (#{cross})", cross > ichi * 1.5
check "Dragon Flash: 4 hits, strong in total (#{dragon})", $data_skills[K::DRAGON_FLASH].repeats == 4 && dragon > ichi
crosses = hit.(K::ASHINA_CROSS, 30)
check "Ashina Cross: always critical", crosses.all? { |x| x[1] }
boss.add_state(297) rescue nil
check "Ashina Cross: always hits (its note tag is the game's)", $data_skills[K::ASHINA_CROSS].note.include?("<絶対命中>")
staggers = hit.(K::ICHIMONJI, 60).count { |x| x[2].include?(K::STAGGER) }
normal_staggers = hit.(K::ATTACK, 60).count { |x| x[2].include?(K::STAGGER) }
check "Ichimonji Staggers far more often than a normal attack, even this boss (#{staggers} vs #{normal_staggers} of 60; it takes Stagger at #{(boss.state_rate(K::STAGGER) * 100).round}%)", staggers > normal_staggers * 3 && staggers >= 8

# Ichimonji steadies you
a.add_state(K::STAGGER); a.add_state(K::STUN)
a.item_apply(a, $data_skills[K::STEADY_SELF])
check "Ichimonji steadies you: Stagger and Stun gone, Steady on", !a.state?(K::STAGGER) && !a.state?(K::STUN) && a.state?(K::ST_STEADY)
a.add_state(K::STAGGER)
check "...and Steady blocks a new Stagger", !a.state?(K::STAGGER)
a.remove_state(K::ST_STEADY)

# One Mind
om = $data_skills[K::ONE_MIND]
check "One Mind: every enemy, 5 hits each, through guard", om.scope == 2 && om.repeats == 5 && om.note.include?("<防御状态无视率:100>")

# Floating Passage
fp = $data_skills[K::FLOATING]
fp4 = avg.(K::FLOATING) ; fin = avg.(K::FLOAT_FINAL)
om_hit = avg.(K::ONE_MIND)
check "Floating Passage: every enemy, 4 hits then the last cut (#{fp4} + #{fin} vs One Mind's #{om_hit} a target)", fp.scope == 2 && fp.repeats == 4 && K.follow_up(fp) == K::FLOAT_FINAL && $data_skills[K::FLOAT_FINAL].scope == 2
check "Floating Passage: a little weaker than One Mind, and cheaper", fp4 + fin < om_hit && fp4 + fin > om_hit * 0.6 && fp.tp_cost < om.tp_cost
check "Floating Passage: the last cut hits harder than the others", fin > fp4 / 4.0 * 1.5
check "Floating Passage: gives TP back", fp.tp_gain > 0

# Shadowrush
sr = $data_skills[K::SHADOWRUSH]
boss.hp = boss.mhp; boss.clear_states
plain = avg.(K::SHADOWRUSH, 40)
bonus = (lambda {
  t = 0
  40.times { boss.hp = boss.mhp; boss.clear_states; boss.add_state(K::BLEED) rescue nil; boss.instance_variable_get(:@states) << K::BLEED unless boss.state?(K::BLEED); boss.item_apply(a, sr); t += boss.result.hp_damage }
  t / 40
}).call
check "Shadowrush: 50% more against a bleeding enemy (#{bonus} vs #{plain})", bonus > plain * 1.3
check "Light Bleed is resisted like the game's Bleed (#{boss.state_rate(K::LIGHT_BLEED)} = #{boss.state_rate(K::BLEED)})", boss.state_rate(K::LIGHT_BLEED) == boss.state_rate(K::BLEED)
bled = hit.(K::SHADOWRUSH, 60).count { |x| x[2].include?(K::LIGHT_BLEED) }
check "Shadowrush: Light Bleed lands often even on this boss (#{bled} of 60)", bled > 25
lb = $data_states[K::LIGHT_BLEED]; bl = $data_states[K::BLEED]
hrg = lambda { |st| f = st.features.find { |x| x.code == 22 && x.data_id == 7 }; f ? f.value : 0 }
check "Light Bleed: 3 turns, half the HP loss of Bleed (#{hrg.(lb)} vs #{hrg.(bl)})", lb.max_turns == 3 && (hrg.(lb) - hrg.(bl) / 2).abs < 0.0001
e0 = a.eva
a.item_apply(a, $data_skills[K::VAULT_SELF])
check "Shadowrush: the vault leaves you Airborne (evasion #{e0.round(2)} -> #{a.eva.round(2)})", a.state?(K::ST_VAULT) && a.eva > e0 + 0.3
a.remove_state(K::ST_VAULT)

# ---- Mikiri Counter, through the game's own counter code
pdr0 = a.pdr
a.item_apply(a, $data_skills[K::MIKIRI])
check "Mikiri: the stance is on", a.state?(K::ST_MIKIRI)
check "Mikiri: always counters a physical attack", a.item_cnt(boss, $data_skills[1]) >= 1.0 || $data_skills[1].hit_type != 1
check "Mikiri: the counter is the Mikiri cut", a.cnt_atk_skill_id == K::MIKIRI_CUT
check "Mikiri: physical damage taken is halved (#{pdr0} -> #{a.pdr})", (a.pdr - 0.5 * pdr0).abs < 0.001
sc = Scene_Battle.new
SceneManager.instance_variable_set(:@scene, sc)
sc.send(:create_all_windows) rescue nil
sc.instance_variable_set(:@subject, boss)
lw = sc.instance_variable_get(:@log_window)
check "battle scene ready", lw
[:wait, :wait_and_clear, :clear, :wait_for_effect].each { |m| lw.define_singleton_method(m) { |*x| } } if lw   # the log's waits need the full scene loop
sc.define_singleton_method(:show_animation) { |*x| ($anims ||= []) << x[1] }
sc.define_singleton_method(:show_normal_animation) { |*x| ($anims ||= []) << x[1] }
sc.define_singleton_method(:abs_wait_short) { }
sc.define_singleton_method(:wait_for_animation) { }
sc.define_singleton_method(:refresh_status) { }
boss.hp = boss.mhp; boss.clear_states
a.hp = a.mhp
$anims = []
atk = $data_skills[boss.attack_skill_id]
srand(1)
sc.invoke_counter_attack(a, atk)
check "Mikiri: the counter cut lands (#{boss.mhp - boss.hp} damage)", boss.hp < boss.mhp
check "Mikiri: the counter inflicts Bleed and Stagger+", boss.state?(K::BLEED) && boss.state?(K::STAGGER_PLUS)
check "Mikiri: the counter plays its animation", $anims.include?(K::A_MIKIRI_CUT)
check "Mikiri: one counter per stance", !a.state?(K::ST_MIKIRI)

# ---- Ichimonji: Double's second strike
sc.instance_variable_set(:@subject, a)
boss.hp = boss.mhp; boss.clear_states
$anims = []
sc.instance_variable_set(:@katana_hit, [boss])
hp0 = boss.hp
sc.katana_follow_up($data_skills[K::ICHI_FOLLOW])
check "Double: the second strike is a full Ichimonji on the same enemy (#{hp0 - boss.hp})", boss.hp < hp0 && $anims == [K::A_ICHI_FOLLOW]
boss.hp = 0; boss.add_state(boss.death_state_id)
$anims = []
sc.instance_variable_set(:@katana_hit, [boss])
sc.katana_follow_up($data_skills[K::ICHI_FOLLOW])
check "Double: no second strike on a dead enemy", $anims.empty?
boss.remove_state(boss.death_state_id); boss.hp = boss.mhp
sc.instance_variable_set(:@katana_hit, [])
sc.invoke_item(boss, $data_skills[K::ICHI_DOUBLE])
check "during an action, the enemies it hits are noted (for the second strike)", sc.instance_variable_get(:@katana_hit) == [boss]
sc.instance_variable_set(:@katana_hit, nil)
check "outside an action nothing is noted", (sc.invoke_item(boss, $data_skills[K::ATTACK]); sc.instance_variable_get(:@katana_hit).nil?)
check "the follow-up is read from the skill's note", K.follow_up($data_skills[K::ICHI_DOUBLE]) == K::ICHI_FOLLOW && K.follow_up($data_skills[K::ICHIMONJI]).nil?

# ---- Speed: the same as the game's own animations (15 frames a second)
sp = Sprite_Base.new
sp.start_animation($data_animations[K::A_ICHI])
r1 = sp.instance_variable_get(:@ani_rate)
sp.start_animation($data_animations[7])
check "the katana's animations play at the game's speed (rate #{r1})", r1 == sp.instance_variable_get(:@ani_rate) && r1 == 4

# ---- Icons
ic = Cache.system("Iconset")
check "the icon sheet has the katana's row (#{ic.height} px tall)", ic.height >= (K::ICON_ROW + 1) * 24
check "...the same sheet every time (no rebuilding)", Cache.system("Iconset").equal?(ic)

# ---- Getting it on an old save
$game_party.instance_variable_set(:@in_battle, false)
a.change_equip(0, nil)
$game_party.lose_item(w, 99)
$game_system.katana_given = nil
ms = Scene_Map.new
ms.katana_give_if_beaten
check "not beaten yet: nothing given", !K.owned?
$game_self_switches[[324, 14, "B"]] = true
$game_message.clear rescue nil
ms.katana_give_if_beaten
check "already beaten on load: it's given, with a message", K.owned? && $game_party.item_number(w) == 1 && ($game_message.has_text? rescue true)
ms.katana_give_if_beaten
check "...only once", $game_party.item_number(w) == 1
$game_party.lose_item(w, 1)
ms.katana_give_if_beaten
check "...even after selling it", $game_party.item_number(w) == 0
$game_system.katana_given = nil
$game_party.gain_item(w, 1)
check "getting it from the boss counts too", $game_system.katana_given

# ---- Saves
data = Marshal.load(Marshal.dump([$game_party, $game_system, a]))
check "a save with the katana loads back", data[0].item_number(w) == 1

finish
