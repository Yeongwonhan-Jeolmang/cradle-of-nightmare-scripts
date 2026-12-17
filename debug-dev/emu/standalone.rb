# Every mod's basics: hotkeys open/toggle the right thing, screens build,
# settings are read. Run it with all mods, or with one mod to test it alone.
require_relative 'harness'
menu = has('ModMenu')
check "Mod Menu absent" , !defined?(ModSettings) unless menu

if has('GodMode')
  b = GodMode.enabled?; press_sym(:F7)
  check "F7 toggles God Mode", GodMode.enabled? != b
end
if has('OneHitKill')
  b = OneHitKill.enabled?; press_sym(:F8)
  check "F8 toggles One-Hit Kill", OneHitKill.enabled? != b
end
if has('StealthMode')
  b = StealthMode.enabled?; press_vk(0x73)
  check "F4 toggles Stealth", StealthMode.enabled? != b
  b = StealthMode.enabled?; press_vk(0x10, 0x73)
  check "Shift+F4 does NOT toggle Stealth", StealthMode.enabled? == b
end
if has('FreezeEnemies')
  b = FreezeEnemies.enabled?; press_vk(0x10, 0x73)
  check "Shift+F4 toggles Freeze Enemies", FreezeEnemies.enabled? != b
  b = FreezeEnemies.enabled?; press_vk(0x73)
  check "plain F4 does NOT toggle Freeze Enemies", FreezeEnemies.enabled? == b
end
if has('ItemGiver')
  press_vk(0x72)
  check "F3 opens the Item Giver", opened_by(:itemgiver_check_open) == Scene_ItemGiver
  SceneManager.scene.start rescue check("Item Giver screen builds (#{$!.message})", false)
  check "Item Giver screen builds", $WINDOWS.any? { |w| w.is_a?(Window_ItemGiverList) }
  press_vk(0x10, 0x72)
  check "Shift+F3 does NOT open the Item Giver", !ItemGiver.requested?
end
if has('BossTracker')
  press_vk(0x10, 0x72)
  check "Shift+F3 opens the Boss Tracker", opened_by(:bosstracker_check_open) == Scene_BossTracker
  SceneManager.scene.start rescue nil
  check "Boss Tracker screen builds", $WINDOWS.any? { |w| w.is_a?(Window_BossTrackerList) }
  press_vk(0x72)
  check "plain F3 does NOT open the Boss Tracker", !BossTracker.requested?
end
if has('BasketTeleport')
  UnlockWarps.call if defined?(UnlockWarps)
  $game_switches[364] = true   # normal play: the sanity display is on
  dest = BasketTeleport.destinations
  press_vk(0x7A)
  sc_class = opened_by(:baskettp_check_open)
  check "F11 opens the Flower Basket Teleport (#{dest.size} unlocked)", dest.size > 0 && sc_class == Scene_BasketTeleport
  SceneManager.scene.prepare(dest) rescue nil
  (SceneManager.scene.start; check "Teleport screen builds", $WINDOWS.any? { |w| w.is_a?(Window_BasketList) }) rescue check("Teleport screen builds (#{$!.message})", false)
end
if has('AlwaysEscape');   check "Always Escape on by its own setting", AlwaysEscape.opt(:ENABLED) == (menu ? false : true); end
if has('KeepSouls');      check "Keep Souls on by its own setting", KeepSouls.opt(:ENABLED) == (menu ? false : true); end
if has('FreeSkills')
  sk = $data_skills.compact.find { |s| s.mp_cost > 0 }
  on = FreeSkills.opt(:ENABLED)
  check "Free Skills follows its setting (#{on ? 'on' : 'off'})", ($game_party.members[0].skill_mp_cost(sk) == 0) == on
end
if has('InfiniteFlasks')
  f = $data_items[1]; $game_party.gain_item(f, 3); $game_party.consume_item(f)
  check "Infinite Flasks follows its setting", ($game_party.item_number(f) == 3) == InfiniteFlasks.opt(:ENABLED)
end
if has('AutoLantern')
  $game_map.setup(40)
  check "Auto-Lantern works", $game_switches[130] == true
  $game_map.setup(20)
end
if has('EnemyWeakness')
  check "Enemy Weakness works", EnemyWeakness.rows(Game_Enemy.new(0, 78)).assoc('Weak to')[2] == ['Blunt 115%']
end
if has('EnemyHPDisplay'); check "Enemy HP Display on", EnemyHPDisplay.opt(:ENABLED) == true; end
if has('NoSanityLoss');   check "No Sanity Loss on", NoSanityLoss.opt(:ENABLED) == true; end
if has('SpellMemory');    check "Spell Memory on", SpellMemory.opt(:ENABLED) == true; end
if has('InfiniteItems');  check "Infinite Items follows its setting", InfiniteItems.opt(:ENABLED) == (menu ? false : true); end
if has('FreeCosts');      check "Free Costs follows its setting", FreeCosts.opt(:ENABLED) == (menu ? false : true); end
if has('GodMode')
  b = GodMode.enabled?; $KEYS_DOWN = [0x10]; press_sym(:F7); $KEYS_DOWN = []
  check "Shift+F7 does NOT toggle God Mode", GodMode.enabled? == b
end
if has('OneHitKill')
  b = OneHitKill.enabled?; $KEYS_DOWN = [0x10]; press_sym(:F8); $KEYS_DOWN = []
  check "Shift+F8 does NOT toggle One-Hit Kill", OneHitKill.enabled? == b
end
if has('EndingTracker')
  press_vk(0x10, 0x76)
  check "Shift+F7 opens the Ending Tracker", opened_by(:endingtracker_check_open) == Scene_EndingTracker
  (SceneManager.scene.start; check "Ending Tracker screen builds", $WINDOWS.any? { |w| w.is_a?(Window_StoryTracker) }) rescue check("Ending Tracker screen builds (#{$!.message})", false)
end
if has('FangYuTracker')
  press_vk(0x10, 0x77)
  check "Shift+F8 opens the Fang Yu Tracker", opened_by(:fangyutracker_check_open) == Scene_FangYuTracker
  (SceneManager.scene.start; check "Fang Yu Tracker screen builds", $WINDOWS.any? { |w| w.is_a?(Window_StoryTracker) }) rescue check("Fang Yu Tracker screen builds (#{$!.message})", false)
end
if has('ChargeWarning')
  e = Game_Enemy.new(0, 78); e.add_state(48)
  t = ChargeWarning.text_for(e)
  check "Charge Warning names the windup attack (#{t && t[0]})", t && t[0].start_with?("Powerful Windup")
end
if has('DamageLog')
  $game_party.instance_variable_set(:@in_battle, true)
  e = Game_Enemy.new(0, 78); a = $game_party.members[0]
  e.item_apply(a, $data_skills[a.attack_skill_id])
  d = DamageLog.entries.first
  check "Damage Log records a hit (#{d.inspect[0, 120]})", d && e.name.start_with?(d[:who].chomp("\u2026"))
  $game_party.instance_variable_set(:@in_battle, false)
end
# The four letter-key screens: the key opens it, Shift+key doesn't, the screen builds.
[['QuestlineTracker', 0x4A, 'J', :questlinetracker_check_open, :Scene_QuestlineTracker],
 ['CollectionTracker', 0x49, 'I', :collectiontracker_check_open, :Scene_CollectionTracker],
 ['AllyFinder', 0x55, 'U', :allyfinder_check_open, :Scene_AllyFinder],
 ['MapSecrets', 0x48, 'H', :mapsecrets_check_open, :Scene_MapSecrets]].each do |mod, vk, key, meth, scene|
  next unless has(mod)
  m = Object.const_get(mod)
  press_vk(vk)
  check "#{key} opens the #{mod}", opened_by(meth) == Object.const_get(scene)
  (SceneManager.scene.start; check "#{mod} screen builds", $WINDOWS.any? { |w| w.is_a?(Window_TrackerList) }) rescue check("#{mod} screen builds (#{$!.message})", false)
  press_vk(0x10, vk)
  check "Shift+#{key} does NOT open the #{mod}", !m.requested?
  m.clear_request
end
# Freeze Enemies and Auto-Lantern remember yes/no answers per map and event
# number; they must not keep the maps' event data alive after you leave.
if has('FreezeEnemies') || has('AutoLantern')
  was = has('FreezeEnemies') && FreezeEnemies.instance_variable_get(:@enabled)
  FreezeEnemies.instance_variable_set(:@enabled, true) if has('FreezeEnemies')
  [7, 143, 34].each do |mid|
    $game_map.setup(mid)
    $game_map.events.each_value { |e| (e.freeze_enemies_frozen? rescue nil) }
    (AutoLantern.lantern_map? rescue nil)
  end
  FreezeEnemies.instance_variable_set(:@enabled, was) if has('FreezeEnemies')
  caches = []
  caches << FreezeEnemies.instance_variable_get(:@cache) if has('FreezeEnemies')
  caches << AutoLantern.instance_variable_get(:@event_cache) if has('AutoLantern')
  check "remembered answers don't hold onto old maps' events", caches.all? { |c| c.keys.all? { |k| k.is_a?(Integer) } } && (!has('FreezeEnemies') || !caches.first.empty?)
end

# A key pressed in another screen (menu, battle, another tool) is not saved up
# and doesn't open its screen later when you're back on the map.
[['ItemGiver', [0x72], :itemgiver_check_open], ['BossTracker', [0x10, 0x72], :bosstracker_check_open],
 ['BasketTeleport', [0x7A], :baskettp_check_open], ['EndingTracker', [0x10, 0x76], :endingtracker_check_open],
 ['FangYuTracker', [0x10, 0x77], :fangyutracker_check_open], ['SoulEditor', [0x10, 0x7A], :souleditor_check_open],
 ['QuestlineTracker', [0x4A], :questlinetracker_check_open], ['CollectionTracker', [0x49], :collectiontracker_check_open],
 ['AllyFinder', [0x55], :allyfinder_check_open], ['MapSecrets', [0x48], :mapsecrets_check_open],
 ['ModMenu', [0x4D], :modmenu_check_open]].each do |mod, keys, meth|
  next unless has(mod)
  Object.const_get(mod).clear_request   # an earlier check's press on the map may still be waiting
  SceneManager.instance_variable_set(:@scene, Scene_Menu.allocate)
  press_here(*keys)
  check "#{mod}: a press outside the map doesn't open it later", opened_by(meth) == Scene_Map
end
if menu
  ModMenu.hotkeys = false
  if has('QuestlineTracker')
    press_vk(0x4A)
    check "with the menu: hotkey switch OFF blocks J", !QuestlineTracker.requested?
  end
  if has('GodMode')
    b = GodMode.enabled?; press_sym(:F7)
    check "with the menu: hotkey switch OFF blocks F7", GodMode.enabled? == b
  end
  if has('FreezeEnemies')
    b = FreezeEnemies.enabled?; press_vk(0x10, 0x73)
    check "with the menu: hotkey switch OFF blocks Shift+F4", FreezeEnemies.enabled? == b
  end
  ModMenu.hotkeys = true
  UnlockWarps.call if defined?(UnlockWarps)
  [['ItemGiver', :open_item_giver, :Scene_ItemGiver], ['BasketTeleport', :open_teleport, :Scene_BasketTeleport], ['BossTracker', :open_boss_tracker, :Scene_BossTracker]].each do |mod, meth, name|
    next unless has(mod)
    klass = Object.const_get(name)
    map_scene; SceneManager.call(Scene_ModMenu)
    ok = ModMenu.send(meth)
    s = SceneManager.scene
    built = (s.start; true) rescue $!.message
    check "menu button #{meth}: opens #{klass} (#{built == true ? 'screen builds' : built})", ok && s.class == klass && built == true
    check "  ...and closing it returns to the map", (s.return_scene; SceneManager.scene.is_a?(Scene_Map))
  end
end
finish
