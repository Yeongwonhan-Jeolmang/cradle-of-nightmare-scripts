# Mod Menu with only some mods installed: the missing ones still show (marked
# not installed) and can't be switched on; the installed ones still work.
# Defaults to God Mode + Auto-Lantern + Mod Menu when run with no arguments.
require_relative '../config'
ARGV.replace(%w[GodMode AutoLantern ModMenu].map { |m| Cfg.mod(m) }) if ARGV.empty?
require_relative 'harness'
ents = ModMenu.entries
check "all 34 entries listed even when partly installed", ents.size == 34
miss = ents.reject(&:available?)
check "missing ones are the uninstalled mods", miss.map(&:missing).sort ==
  %w[AllyFinder BasketTeleport BossTracker ChargeWarning CollectionTracker DamageLog EndingTracker EnemyHPDisplay EnemyWeakness FangYuTracker
     FreeCosts FreeSkills FreezeEnemies InfiniteFlasks InfiniteItems ItemGiver KeepSouls MapSecrets NoSanityLoss OneHitKill
     QuestlineTracker SoulEditor SpellMemory StealthMode MessageBacklog RouteFinder Bestiary ItemEffects TurnOrder AlwaysEscape EquipmentLoadouts].map { |n| n + ".rb" }.sort
check "installed GodMode/AutoLantern available", %w[God\ Mode Auto-Lantern].all? { |l| ents.find { |e| e.label == l }.available? }
File.delete('ModToggles.dat') if File.exist?('ModToggles.dat')
sc = Scene_ModMenu.new; SceneManager.instance_variable_set(:@scene, sc); sc.start
list = sc.instance_variable_get(:@list)
i = ents.index { |e| e.label == "Keep Souls" }
list.select(i)
check "missing entry disabled in window", !list.current_item_enabled?
check "help names the file", sc.instance_variable_get(:@help_window).instance_variable_get(:@text).to_s.include?("KeepSouls.rb")
sc.on_entry
check "on_entry on missing writes nothing", !File.exist?('ModToggles.dat')
sc.on_options
check "options don't open for missing", !sc.instance_variable_get(:@options).active
j = ents.index { |e| e.label == "Item Giver" }; list.select(j); sc.on_entry
check "missing tool doesn't change scene", SceneManager.scene.equal?(sc)
k = ents.index { |e| e.label == "Auto-Lantern" }; list.select(k)
before = ents[k].get.call; sc.on_entry
check "installed entry still toggles", ents[k].get.call != before
finish
