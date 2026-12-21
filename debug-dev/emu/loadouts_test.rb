# Equipment Loadouts: save gear sets and memorized spells, switch between
# them, nothing gets lost or duplicated, and the menu/hotkey open it.
require_relative 'harness'
L = EquipmentLoadouts
a = $game_party.leader
W = lambda { |i| $data_weapons[i] }
A = lambda { |i| $data_armors[i] }
# Slots: 0 Main Hand, 1 Off-hand, 2 Head, 3 Body, 4 Gloves, 5 Accessory(4), 6-9 Accessories, 10 Outerwear
[W[6], W[7], A[68], A[71], A[36], A[184], A[35], A[137], A[138], A[31], A[1], A[2], A[202]].each { |x| $game_party.gain_item(x, 1) }
def total(x); $game_party.item_number(x) + $game_party.leader.equips.count { |o| o == x }; end
ALL = [W[6], W[7], A[68], A[71], A[36], A[184], A[35], A[137], A[138], A[31], A[1], A[2], A[202]]
before = ALL.map { |x| total(x) }

wear = lambda { |set| set.each { |i, x| a.change_equip(i, x) } }
wear.([[0, W[6]], [1, A[68]], [2, A[36]], [3, A[35]], [4, A[138]], [6, A[31]], [7, A[1]], [10, A[202]]])
$game_switches[43] = true
[269, 273, 275, 277, 16].each { |id| a.learn_skill(id) }   # Magic spells, and Battle Breath (a skill, never memorized)
a.equip_skill(0, 269); a.equip_skill(1, 273)
set1 = a.equips.dup; spells1 = a.equip_skills.dup
a.loadouts[0] = L.snapshot(a)

a.change_equip(3, nil); a.change_equip(10, nil)
wear.([[0, W[7]], [1, A[71]], [2, A[184]], [3, A[137]], [6, A[2]], [7, A[31]]])   # the +100 HP ring moves to another slot
a.equip_skill(0, 275); a.equip_skill(1, 277); a.equip_skill(2, 269)
set2 = a.equips.dup; spells2 = a.equip_skills.dup
a.loadouts[1] = L.snapshot(a)
check "two different sets saved", set1 != set2 && spells1 != spells2

a.recover_all
hp = a.hp
done, missing, locked, sp = L.apply(a, a.loadouts[0])
check "loadout 1 back on, every slot (#{done} changed)", a.equips == set1 && missing.empty? && locked == 0
check "its memorized spells back", a.equip_skills == spells1 && sp
check "HP not cut by swapping (#{a.hp}/#{hp}, max now #{a.mhp})", a.hp == [hp, a.mhp].min
L.apply(a, a.loadouts[1])
check "loadout 2 on", a.equips == set2 && a.equip_skills == spells2
check "nothing lost or duplicated", ALL.map { |x| total(x) } == before
done, missing, = L.apply(a, a.loadouts[1])
check "equipping the set you wear changes nothing", done == 0 && missing.empty? && a.equips == set2

# moving a +100 HP ring to another slot: HP stays full
wear.([[7, nil], [6, A[31]]]); a.recover_all
lo = L.snapshot(a); lo[:gear][6][1, 2] = [nil, 0]; lo[:gear][7][1, 2] = [:a, 31]
full = a.hp
L.apply(a, lo)
check "HP stays full when the +HP ring moves slots (#{a.hp}/#{full})", a.equips[7] == A[31] && a.equips[6].nil? && a.hp == full && a.hp == a.mhp
L.apply(a, a.loadouts[1])

# an item you no longer have: that slot keeps what you're wearing
$game_party.lose_item(A[36], 1)
done, missing, = L.apply(a, a.loadouts[0])
check "missing item reported (#{missing.inspect})", missing == ["Protective Mask"]
check "...its slot keeps what you wore, the rest switched", a.equips[2] == A[184] && a.equips[0] == W[6] && a.equips[3] == A[35]
row = L.plan(a, a.loadouts[0]).find { |i, _, _| i == 2 }
check "...and the details show it as missing", row[2] == :missing
$game_party.gain_item(A[36], 1)

# spells you haven't learned any more are skipped, the rest still set
a.forget_skill(273)
L.apply(a, a.loadouts[1]); L.apply(a, a.loadouts[0])
check "unlearned spell skipped", a.equip_skills[0] == 269 && !a.equip_skills.include?(273)
a.learn_skill(273)

# skills that are always usable (Battle Breath) are never memorized by a loadout
lo = L.snapshot(a); lo[:spells] = [16, 275] + [0] * 18
L.apply(a, lo)
check "skills aren't put in memory slots, spells are", !a.equip_skills.include?(16) && a.equip_skills.include?(275)
L.apply(a, a.loadouts[0])

# switching spells off in the settings
class << L; alias t_opt opt; def opt(n); n == :APPLY_SPELLS ? false : t_opt(n); end; end
cur = a.equip_skills.dup
L.apply(a, a.loadouts[1])
check "with 'Switch spells too' off, spells stay", a.equip_skills == cur && a.equips == set2
class << L; alias opt t_opt; end

# saved with the game
d = Marshal.load(Marshal.dump(a))
check "loadouts kept in the save", d.loadouts[0][:gear] == a.loadouts[0][:gear] && d.loadouts[1][:spells] == spells2

# the game's menu: "Loadouts" right below Equip
Window_MenuCommand.init_command_position
w = Window_MenuCommand.new
syms = w.instance_variable_get(:@list).map { |c| c[:symbol] }
check "menu has Loadouts below Equip (#{syms.inspect})", syms.index(:loadouts) == syms.index(:equip) + 1
w.dispose

# the screen: save into an empty slot, equip, clear
SceneManager.instance_variable_set(:@scene, Scene_Loadouts.new)
sc = SceneManager.scene; sc.start
list = sc.instance_variable_get(:@list)
list.select(2); sc.update_detail
sc.on_list_ok; sc.on_save
check "Save from the screen fills loadout 3", !L.empty?(a.loadouts[2]) && a.loadouts[2][:gear] == L.snapshot(a)[:gear]
list.select(0); sc.on_list_ok; sc.on_equip
check "Equip from the screen", a.equips[0] == W[6]
list.select(2); sc.on_list_ok; sc.on_clear
check "Clear from the screen", L.empty?(a.loadouts[2])
check "list shows the main-hand weapon's name", L.title(a.loadouts[0])[1] == W[6].name

press_vk(0x4F)
check "O opens it on the map", opened_by(:loadouts_check_open) == Scene_Loadouts
finish
