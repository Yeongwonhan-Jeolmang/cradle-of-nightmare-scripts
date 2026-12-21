# Where things are. Every path can be overridden with an environment variable.
#
#   CON_GAME  the game folder (the one with Game.exe, Data\ and Graphics\)
#             default: the "game" folder next to this file
#   CON_MODS  the folder with the mod .rb files
#             default: the repo's "scripts" folder
#   CON_DEV   the folder with the developer tools (DevCore.rb ...)
#             default: the repo's "dev" folder
#   CON_ORIG  the game's own Scripts.rvdata2 to load before the mods
#             default: <game>\Data\Scripts.rvdata2 (mods already in it are skipped by name)
module Cfg
  ROOT  = File.expand_path(__dir__)
  GAME  = File.expand_path(ENV['CON_GAME'] || File.join(ROOT, 'game'))
  MODS  = File.expand_path(ENV['CON_MODS'] || File.join(ROOT, '..', 'scripts'))
  DEV   = File.expand_path(ENV['CON_DEV'] || File.join(ROOT, '..', 'dev'))   # the developer tools (not part of the pack)
  KATANA = File.expand_path(ENV['CON_KATANA'] || File.join(ROOT, '..', 'modded-weapons', 'Katana.rb'))   # the katana mod (not part of the pack)
  DATA  = File.join(GAME, 'Data')
  ORIG  = File.expand_path(ENV['CON_ORIG'] || File.join(DATA, 'Scripts.rvdata2'))
  GFX   = File.join(GAME, 'Graphics')
  WORK  = File.expand_path(ENV['CON_WORK'] || File.join(ROOT, 'work'))   # the tests run in here, so your game folder is never written to
  DATA_COPY = File.join(ROOT, 'work', 'Data')   # one copy of the game's Data that every test reads (run_all gives each parallel worker its own WORK)
  WORLD = File.join(ROOT, 'data', 'worldmap.json')
  OUT   = File.join(ROOT, 'out')             # tool output, screenshots

  # The mod slot names, in install order (Mod Menu last). Slots with these
  # names in the game's own Scripts.rvdata2 are skipped, so a copy of the
  # game that already has the mods installed works too.
  SLOTS = [
    ['OneHitKill', 'OneHitKill'], ['God Mode', 'GodMode'], ['Item Giver', 'ItemGiver'], ['Spell Memory', 'SpellMemory'],
    ['Stealth Mode', 'StealthMode'], ['Basket Teleport', 'BasketTeleport'], ['Enemy HP Display', 'EnemyHPDisplay'],
    ['No Sanity Loss', 'NoSanityLoss'], ['Keep Souls', 'KeepSouls'], ['Always Escape', 'AlwaysEscape'], ['Free Skills', 'FreeSkills'], ['Free Costs', 'FreeCosts'],
    ['Infinite Items', 'InfiniteItems'], ['Infinite Flasks', 'InfiniteFlasks'], ['Auto Lantern', 'AutoLantern'],
    ['Freeze Enemies', 'FreezeEnemies'], ['Boss Tracker', 'BossTracker'], ['Enemy Weakness', 'EnemyWeakness'],
    ['Charge Warning', 'ChargeWarning'], ['Damage Log', 'DamageLog'], ['Ending Tracker', 'EndingTracker'],
    ['Fang Yu Tracker', 'FangYuTracker'], ['Soul Editor', 'SoulEditor'], ['Elevator Sound Fix', 'ElevatorSoundFix'],
    ['Questline Tracker', 'QuestlineTracker'], ['Collection Tracker', 'CollectionTracker'], ['Ally Finder', 'AllyFinder'],
    ['Map Secrets', 'MapSecrets'], ['Message Backlog', 'MessageBacklog'], ['Route Finder', 'RouteFinder'], ['Bestiary', 'Bestiary'], ['Item Effects', 'ItemEffects'], ['Turn Order', 'TurnOrder'], ['Equipment Loadouts', 'EquipmentLoadouts'], ['Mod Menu', 'ModMenu'],
  ]
  SLOT_NAMES = SLOTS.map(&:first)

  Dir.mkdir(OUT) unless File.directory?(OUT)

  def self.mod(name); File.join(MODS, name + '.rb'); end
  # The developer tools in install order (DevCore first).
  DEV_FILES = %w[DevCore DevInspect DevVariables DevWarp DevSpawn DevPlayer DevSpeed DevOverlays DevErrors DevConsole]
  def self.dev_files; DEV_FILES.map { |n| File.join(DEV, n + '.rb') }.select { |f| File.exist?(f) }; end

  # Copy the game's Data folder into work\ the first time (and when it changes).
  def self.prepare_work
    require 'fileutils'
    raise "Game folder not found: #{GAME}\nSet CON_GAME to your Cradle of Nightmare folder (see README)." unless File.directory?(DATA)
    dst = DATA_COPY
    FileUtils.mkdir_p(dst)
    FileUtils.mkdir_p(WORK)
    Dir[File.join(DATA, '*.rvdata2')].each do |f|
      t = File.join(dst, File.basename(f))
      FileUtils.cp(f, t) if !File.exist?(t) || File.mtime(t) < File.mtime(f) || File.size(t) != File.size(f)
    end
    FileUtils.mkdir_p(OUT)
  end
end
