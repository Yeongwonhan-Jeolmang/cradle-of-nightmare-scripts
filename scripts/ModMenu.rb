#==============================================================================
# ** Mod Menu                                  Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Press M on the map to open one menu for every mod.
#
#    - Every mod is listed; ones you haven't installed are greyed out
#      ("not installed") and can't be switched or saved.
#    - Everything is remembered in ModToggles.dat (game folder), across
#      saves.
#    - "Hotkeys" turns the other mods' hotkeys on or off (F3 Item Giver,
#      F4 Stealth, F7 God Mode, F8 One-Hit Kill, F11 Teleport, Shift+F3
#      Boss Tracker, Shift+F4 Freeze Enemies, Shift+F7 Ending Tracker,
#      Shift+F8 Fang Yu Tracker, Shift+F11 Soul Editor, J Questlines,
#      I Collection, U Ally Finder, H Map Secrets, L Message Backlog,
#      R Route Finder, B Bestiary).
#
#  CONTROLS
#      Enter       switch the selected mod on/off (or open it, for tools)
#      → / Shift   open that mod's options (mods marked "›")
#      Esc         back / close
#
#  INSTALL
#    Insert a new slot ABOVE "Main" and BELOW all the other mods (it must
#    be the last mod in the list).
#
#==============================================================================

#==============================================================================
# ** ModSettings - one place where every mod's settings live
#------------------------------------------------------------------------------
#  Each mod asks ModSettings.opt(self, :NAME); if the player never changed
#  that setting, the value written at the top of that mod's script is used.
#==============================================================================
module ModSettings
  FILE = "ModToggles.dat"

  # Mods that start OFF until switched on in the menu (they weren't in the
  # script list installed before the menu existed).
  DEFAULT_OFF = [:KeepSouls, :AlwaysEscape, :FreeSkills, :FreeCosts, :InfiniteItems, :InfiniteFlasks]

  @keys = {}

  def self.load_file
    d = File.exist?(FILE) ? load_data(FILE) : {}
    d.is_a?(Hash) ? d : {}
  rescue
    {}
  end

  def self.data
    @data ||= load_file
  end

  def self.get(key, default = nil)
    data.key?(key) ? data[key] : default
  end

  # Read-modify-write, so values other scripts saved are never lost.
  def self.set(key, value)
    d = load_file
    d[key] = value
    save_data(d, FILE)
    @data = d
  rescue
    (@data ||= {})[key] = value
  end

  def self.key_for(mod, name)
    (@keys[mod] ||= {})[name] ||= :"mm_#{mod.name}_#{name}"
  end

  def self.opt(mod, name)
    k = key_for(mod, name)
    return data[k] if data.key?(k)
    return false if name == :ENABLED && DEFAULT_OFF.include?(mod.name.to_sym)
    mod.const_get(name)
  end

  def self.set_opt(mod, name, value)
    set(key_for(mod, name), value)
  end
end

#==============================================================================
# ** ModMenu - what the menu lists
#==============================================================================
module ModMenu
  #============================================================================
  # SETTINGS
  #============================================================================

  OPEN_KEY = 0x4D  # key that opens the menu (Windows key code); 0x4D = M

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # label, help, get, set, options, action, missing (file name when the
  # script isn't installed: the entry is then greyed out and does nothing),
  # key (its hotkey as text, shown on its row)
  Entry  = Struct.new(:label, :help, :get, :set, :options, :action, :missing, :key) do
    def available?; missing.nil?; end
  end
  # label, help, kind (:bool / :cycle), get, set, values {value => text}
  Option = Struct.new(:label, :help, :kind, :get, :set, :values)

  def self.mod(name)
    Object.const_defined?(name) ? Object.const_get(name) : nil
  end

  # A greyed-out placeholder for a mod whose script isn't installed.
  # It has no get/set/action, so it can't change or save anything.
  def self.missing(list, label, name)
    list << Entry.new(label, "Not installed: add scripts/#{name}.rb above Mod Menu.",
                      nil, nil, [], nil, "#{name}.rb")
  end

  #--------------------------------------------------------------------------
  # * F-key shortcuts of the other mods
  #--------------------------------------------------------------------------
  def self.hotkeys?
    ModSettings.get(:mm_hotkeys, true)
  end

  def self.hotkeys=(on)
    ModSettings.set(:mm_hotkeys, !!on)
  end

  #--------------------------------------------------------------------------
  # * Builders
  #--------------------------------------------------------------------------
  def self.bool(m, const, label, help, &after)
    return nil unless m.const_defined?(const)
    Option.new(label, help, :bool,
               lambda { !!ModSettings.opt(m, const) },
               lambda { |v| ModSettings.set_opt(m, const, v); after.call(v) if after })
  end

  def self.cycle(m, const, label, help, values)
    return nil unless m.const_defined?(const)
    Option.new(label, help, :cycle,
               lambda { ModSettings.opt(m, const) },
               lambda { |v| ModSettings.set_opt(m, const, v) }, values)
  end

  # A mod switched by its ENABLED setting.
  def self.setting_mod(list, name, label, help, &opts)
    m = mod(name)
    return missing(list, label, name) unless m && m.const_defined?(:ENABLED)
    on = bool(m, :ENABLED, label, help)
    options = opts ? opts.call(m).compact : []
    list << Entry.new(label, help, on.get, on.set, options, nil)
  end

  # A mod with its own enabled?/set (God Mode, One-Hit Kill, Stealth, Freeze).
  def self.switch_mod(list, name, label, help, &opts)
    m = mod(name)
    return missing(list, label, name) unless m && m.respond_to?(:set) && m.respond_to?(:enabled?)
    options = opts ? opts.call(m).compact : []
    list << Entry.new(label, help, lambda { m.enabled? }, lambda { |v| m.set(v) }, options, nil)
  end

  FORMATS = { :current_max => "1234/5000", :current => "1234", :percent => "25%" }

  #--------------------------------------------------------------------------
  # * Each mod's hotkey, shown on its row: [mod, setting, needs Shift].
  #   Read from the mod's own setting, so a changed key shows as changed.
  #--------------------------------------------------------------------------
  HOTKEYS = {
    "God Mode"               => [:GodMode,           :TOGGLE_KEY, false],
    "One-Hit Kill"           => [:OneHitKill,        :TOGGLE_KEY, false],
    "Stealth Mode"           => [:StealthMode,       :TOGGLE_KEY, false],
    "Freeze Enemies"         => [:FreezeEnemies,     :TOGGLE_KEY, true],
    "Item Giver"             => [:ItemGiver,         :OPEN_KEY,   false],
    "Soul Editor"            => [:SoulEditor,        :OPEN_KEY,   true],
    "Flower Basket Teleport" => [:BasketTeleport,    :OPEN_KEY,   false],
    "Ending Tracker"         => [:EndingTracker,     :OPEN_KEY,   true],
    "Fang Yu Tracker"        => [:FangYuTracker,     :OPEN_KEY,   true],
    "Boss Tracker"           => [:BossTracker,       :OPEN_KEY,   true],
    "Questline Tracker"      => [:QuestlineTracker,  :OPEN_KEY,   false],
    "Ally Finder"            => [:AllyFinder,        :OPEN_KEY,   false],
    "Collection Tracker"     => [:CollectionTracker, :OPEN_KEY,   false],
    "Map Secrets"            => [:MapSecrets,        :OPEN_KEY,   false],
    "Message Backlog"        => [:MessageBacklog,    :OPEN_KEY,   false],
    "Route Finder"           => [:RouteFinder,       :OPEN_KEY,   false],
    "Bestiary"               => [:Bestiary,          :OPEN_KEY,   false],
  }

  # A key as text: F1-F12, A-Z, 0-9, or the symbol's name (:F7).
  def self.key_name(k)
    return k.to_s if k.is_a?(Symbol)
    return nil unless k.is_a?(Integer)
    return "F#{k - 0x6F}" if k.between?(0x70, 0x7B)
    return k.chr if k.between?(0x30, 0x39) || k.between?(0x41, 0x5A)
    sprintf("key %02X", k)
  end

  def self.hotkey_text(label)
    name, const, shift = HOTKEYS[label]
    m = name && mod(name)
    return nil unless m && m.const_defined?(const)
    k = (m.respond_to?(:opt) ? m.opt(const) : m.const_get(const)) rescue m.const_get(const)
    t = key_name(k)
    t && (shift ? "Shift+" + t : t)
  end

  def self.entries
    l = []
    switch_mod(l, :GodMode, "God Mode", "No damage and no harmful statuses.") do |m| [
      bool(m, :BLOCK_MP_DAMAGE, "Block MP damage", "Enemies can't drain or damage your MP."),
      bool(m, :BLOCK_TP_DAMAGE, "Block TP damage", "Enemies can't drain or damage your TP."),
      bool(m, :BLOCK_HORROR, "No horror build-up",
           "The Horror bar never fills, so no horror stagger or death."),
      bool(m, :BLOCK_BLIGHT, "No blight build-up",
           "The Blight bar never fills, so it can't knock you back."),
      bool(m, :BLOCK_STUMBLE, "No stumbling",
           "The Stumble bar never fills, so you can't slip or fall off."),
      bool(m, :BLOCK_SCRIPTED_DEATHS, "Survive trap & horror deaths",
           "Also block instant deaths from traps and the horror meter."),
      bool(m, :SHOW_BANNER, "On/off banner", "Show a banner when it's switched.")] end

    switch_mod(l, :OneHitKill, "One-Hit Kill", "Your attacks defeat enemies in one hit.") do |m| [
      bool(m, :ALWAYS_HIT, "Never miss", "Your attacks can't miss, be evaded or countered."),
      bool(m, :SHOW_BANNER, "On/off banner", "Show a banner when it's switched.")] end

    switch_mod(l, :StealthMode, "Stealth Mode", "Enemies don't notice you (the game's own stealth).") do |m| [
      bool(m, :NATIVE_SNEAK, "Game's sneaking state",
           "Backstab on contact, sensors ignore you, Stealth icon.") { |v|
             m.remove_sneak if !v && m.enabled? && $game_party rescue nil },
      bool(m, :NO_ENEMY_BUMPS, "Enemies can't bump into you", "Map enemies can't start fights by touching you."),
      bool(m, :IGNORE_BLOOD, "Ignore blood puddles", "Blood on the floor doesn't stagger you or break stealth."),
      bool(m, :SHOW_BANNER, "On/off banner", "Show a banner when it's switched.")] end

    switch_mod(l, :FreezeEnemies, "Freeze Enemies", "Enemies on the map stop moving entirely.")

    setting_mod(l, :AutoLantern, "Auto-Lantern", "Fire-fearing enemies always flinch in lantern areas.") do |m| [
      bool(m, :QUIET, "Hide flinch animation", "Don't loop the flinch animation on scared enemies.")] end

    setting_mod(l, :KeepSouls, "Keep Souls", "Don't drop souls when you die.")

    setting_mod(l, :AlwaysEscape, "Always Escape", "Escaping a battle always works (where the game lets you run).")

    setting_mod(l, :FreeSkills, "Free Skills", "Skills and spells cost nothing.") do |m| [
      bool(m, :FREE_MP, "No MP cost", "Skills and spells cost no MP."),
      bool(m, :FREE_TP, "No TP cost", "Skills and spells cost no TP.")] end

    setting_mod(l, :FreeCosts, "Free Costs", "Shops, crafting and soul costs are free.") do |m| [
      bool(m, :FREE_SHOP_PRICES, "Free shops", "Everything in shops costs 0 souls."),
      bool(m, :FREE_CRAFTING, "Free crafting", "Crafting needs no materials or souls."),
      bool(m, :FREE_EVENT_SOUL_COSTS, "Free soul costs in events", "Doors, tolls and NPCs that take souls are free.")] end

    setting_mod(l, :InfiniteItems, "Infinite Items", "Items aren't used up.") do |m| [
      bool(m, :INFINITE_USABLE_ITEMS, "Usable items", "Using an item from the menu or in battle keeps it."),
      bool(m, :INFINITE_AMMO, "Ammo", "Skills that use ammo don't use it up.")] end

    setting_mod(l, :InfiniteFlasks, "Infinite Flasks", "Cordyceps flasks are never used up.")

    setting_mod(l, :SpellMemory, "Spell Memory", "Learned spells are usable without memorizing.") do |m| [
      bool(m, :ALL_SPELLS_IN_BATTLE, "All spells in battle", "Every learned spell shows up in battle."),
      bool(m, :UNLIMITED_SLOTS, "Unlimited memory slots", "Enough memory slots for every spell.")] end

    setting_mod(l, :NoSanityLoss, "No Sanity Loss", "Sanity doesn't drop (except where the story needs it).") do |m| [
      bool(m, :BLOCK_EVENT_LOSS, "From events & enemies", "Scares, traps and enemies don't lower sanity."),
      bool(m, :BLOCK_SPREAD_MADNESS_COST, "Spread Madness cost", "Spread Madness costs no sanity."),
      bool(m, :BLOCK_ITEM_COST, "Item costs", "Items that cost sanity don't.")] end

    setting_mod(l, :EnemyHPDisplay, "Enemy HP Display", "HP numbers on enemy bars and the boss bar.") do |m| [
      cycle(m, :FORMAT, "Enemy bar numbers", "How HP is written on the small bars.", FORMATS),
      bool(m, :SHOW_BOSS_NUMBERS, "Boss bar number", "Show HP on the big boss bar."),
      cycle(m, :BOSS_FORMAT, "Boss bar numbers", "How HP is written on the boss bar.", FORMATS),
      bool(m, :SHOW_HIDDEN_ENEMIES, "Show hidden bars", "Bars for statues and props the game hides."),
      bool(m, :LIFT_ABOVE_BOSS_BAR, "Keep clear of boss bar", "Move other bars above the boss bar in boss fights.")] end

    setting_mod(l, :EnemyWeakness, "Enemy Weakness Display", "Weaknesses and resistances while targeting.")

    setting_mod(l, :ChargeWarning, "Charge Warning", "Names the heavy attack an enemy is winding up.") do |m| [
      bool(m, :SHOW_CASTING, "Show spells being cast", "Also name the spell when the gauge is blue.")] end

    setting_mod(l, :DamageLog, "Damage Log", "Recent hits: damage, type, weakness or resistance.") do |m| [
      bool(m, :SHOW_HITS_TAKEN, "Include hits you take", "Also list damage the party takes."),
      cycle(m, :LINES, "Hits shown", "How many recent hits to list.", { 4 => "4", 6 => "6", 8 => "8", 10 => "10" })] end

    setting_mod(l, :ItemEffects, "Item Effects", "Shift on an item or piece of gear shows its exact effects.") do |m| [
      bool(m, :SHOW_HINT, "Shift hint", "Show the small \"Shift: effects\" note in the corner.")] end

    setting_mod(l, :TurnOrder, "Turn Order", "In battle: who acts next, and turns left on statuses.") do |m| [
      bool(m, :SHOW_ORDER, "Next actions", "List who acts next and when."),
      bool(m, :SHOW_EFFECTS, "Status turns", "List statuses and buffs with turns left."),
      cycle(m, :ORDER_COUNT, "Actions shown", "How many upcoming actions to list.", { 4 => "4", 6 => "6", 8 => "8" })] end

    l << Entry.new("Hotkeys", "Keep the mods' hotkeys working (F3 F4 F7 F8 F11, Shift+F3/F4/F7/F8/F11, J I U H L R B).",
                   lambda { ModMenu.hotkeys? }, lambda { |v| ModMenu.hotkeys = v }, [], nil)

    if mod(:ItemGiver) && defined?(Scene_ItemGiver)
      ig = mod(:ItemGiver)
      l << Entry.new("Item Giver", "Give yourself items.", nil, nil,
                     [bool(ig, :ALLOW_BOSS_SOULS, "Boss souls", "Show the bosses' souls in their own tab.")].compact,
                     lambda { ModMenu.open_item_giver })
    else
      missing(l, "Item Giver", "ItemGiver")
    end

    if mod(:SoulEditor) && defined?(Scene_SoulEditor)
      l << Entry.new("Soul Editor", "Add, remove or set your souls by any amount.",
                     nil, nil, [], lambda { SceneManager.goto(Scene_SoulEditor); true })
    else
      missing(l, "Soul Editor", "SoulEditor")
    end

    if mod(:BasketTeleport) && defined?(Scene_BasketTeleport)
      l << Entry.new("Flower Basket Teleport", "Travel to any flower basket you've unlocked.",
                     nil, nil, [], lambda { ModMenu.open_teleport })
    else
      missing(l, "Flower Basket Teleport", "BasketTeleport")
    end

    if mod(:EndingTracker) && defined?(Scene_EndingTracker)
      l << Entry.new("Ending Tracker", "Which ending you can get and what each still needs.",
                     nil, nil, [], lambda { SceneManager.goto(Scene_EndingTracker); true })
    else
      missing(l, "Ending Tracker", "EndingTracker")
    end

    if mod(:FangYuTracker) && defined?(Scene_FangYuTracker)
      l << Entry.new("Fang Yu Tracker", "Where Fang Yu is and the next step of her questline.",
                     nil, nil, [], lambda { SceneManager.goto(Scene_FangYuTracker); true })
    else
      missing(l, "Fang Yu Tracker", "FangYuTracker")
    end

    if mod(:BossTracker) && defined?(Scene_BossTracker)
      l << Entry.new("Boss Tracker", "Which bosses you've beaten and which are left.",
                     nil, nil, [], lambda { ModMenu.open_boss_tracker })
    else
      missing(l, "Boss Tracker", "BossTracker")
    end

    if mod(:QuestlineTracker) && defined?(Scene_QuestlineTracker)
      q = mod(:QuestlineTracker)
      l << Entry.new("Questline Tracker", "Where each side character is and what to do next.", nil, nil,
                     [bool(q, :HIDE_DONE, "Hide finished", "Leave finished questlines out of the list.")].compact,
                     lambda { SceneManager.goto(Scene_QuestlineTracker); true })
    else
      missing(l, "Questline Tracker", "QuestlineTracker")
    end

    if mod(:AllyFinder) && defined?(Scene_AllyFinder)
      a = mod(:AllyFinder)
      l << Entry.new("Ally Finder", "Boss fights with a summonable ally, and how to unlock each.", nil, nil,
                     [bool(a, :HIDE_BEATEN, "Hide beaten bosses", "Leave fights you've already won out of the list.")].compact,
                     lambda { SceneManager.goto(Scene_AllyFinder); true })
    else
      missing(l, "Ally Finder", "AllyFinder")
    end

    if mod(:CollectionTracker) && defined?(Scene_CollectionTracker)
      c = mod(:CollectionTracker)
      l << Entry.new("Collection Tracker", "Weapons, armor, spells and key items: have / missing / where.", nil, nil,
                     [bool(c, :HIDE_OWNED, "Only missing", "Only list what you don't have yet.")].compact,
                     lambda { SceneManager.goto(Scene_CollectionTracker); true })
    else
      missing(l, "Collection Tracker", "CollectionTracker")
    end

    if mod(:MapSecrets) && defined?(Scene_MapSecrets)
      ms = mod(:MapSecrets)
      l << Entry.new("Map Secrets", "Chests, items, hidden ways and people still waiting on this map.", nil, nil,
                     [bool(ms, :SHOW_PEOPLE, "List people", "Also list people with something new to say."),
                      bool(ms, :SHOW_EXITS, "List plain exits", "Also list exits with no visible door."),
                      bool(ms, :SHOW_MARKER, "Map arrow", "Enter marks the chosen spot with an arrow.")].compact,
                     lambda { SceneManager.goto(Scene_MapSecrets); true })
    else
      missing(l, "Map Secrets", "MapSecrets")
    end

    if mod(:MessageBacklog) && defined?(Scene_MessageBacklog)
      mb = mod(:MessageBacklog)
      l << Entry.new("Message Backlog", "Read back recent dialogue (L on the map, even mid-conversation).", nil, nil,
                     [bool(mb, :ENABLED, "Record dialogue", "Keep new messages in the log."),
                      bool(mb, :LOG_BATTLE, "Battle messages", "Also keep messages shown during battles."),
                      bool(mb, :SHOW_FACES, "Faces", "Show the speaker's face picture next to their lines.")].compact,
                     lambda { SceneManager.goto(Scene_MessageBacklog); true })
    else
      missing(l, "Message Backlog", "MessageBacklog")
    end

    if mod(:RouteFinder) && defined?(Scene_RouteFinder)
      rf = mod(:RouteFinder)
      l << Entry.new("Route Finder", "The way to any boss, room or flower basket, room by room.", nil, nil,
                     [bool(rf, :SHOW_ARROW, "Guide arrow", "Enter puts an arrow over the next door until you arrive.")].compact,
                     lambda { SceneManager.goto(Scene_RouteFinder); true })
    else
      missing(l, "Route Finder", "RouteFinder")
    end

    if mod(:Bestiary) && defined?(Scene_Bestiary)
      be = mod(:Bestiary)
      l << Entry.new("Bestiary", "Enemies you've fought: HP, weaknesses, drops and where they are.", nil, nil,
                     [bool(be, :SHOW_UNSEEN, "Show unfought", "Also list enemies you haven't fought yet (greyed out).")].compact,
                     lambda { SceneManager.goto(Scene_Bestiary); true })
    else
      missing(l, "Bestiary", "Bestiary")
    end
    l.each { |e| e.key = hotkey_text(e.label) if e.available? }
    l
  end

  #--------------------------------------------------------------------------
  # * Tools (the menu replaces itself with the chosen screen, which then
  #   returns straight to the map)
  #--------------------------------------------------------------------------
  def self.open_item_giver
    SceneManager.goto(Scene_ItemGiver)
    true
  end

  def self.open_teleport
    return false if BasketTeleport.blocked?
    dest = BasketTeleport.destinations
    return false if dest.empty?
    SceneManager.goto(Scene_BasketTeleport)
    SceneManager.scene.prepare(dest)
    true
  end

  def self.open_boss_tracker
    SceneManager.goto(Scene_BossTracker)
    true
  end

  #--------------------------------------------------------------------------
  # * Hotkey (only while the game window is focused)
  #--------------------------------------------------------------------------
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

  def self.poll_key
    down = (GetAsyncKeyState.call(OPEN_KEY) & 0x8000) != 0
    down &&= (GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end

  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

#==============================================================================
# ** Let the menu switch the old F-key shortcuts off
#==============================================================================
[:GodMode, :OneHitKill, :StealthMode].each do |mn|
  m = ModMenu.mod(mn)
  next unless m && m.respond_to?(:toggle)
  m.singleton_class.class_eval do
    alias_method :modmenu_toggle, :toggle
    define_method(:toggle) { modmenu_toggle if ModMenu.hotkeys? }
  end
end
[:ItemGiver, :SoulEditor, :BasketTeleport, :FreezeEnemies, :BossTracker, :EndingTracker, :FangYuTracker].each do |mn|
  m = ModMenu.mod(mn)
  next unless m && m.respond_to?(:poll_key)
  m.singleton_class.class_eval do
    alias_method :modmenu_poll_key, :poll_key
    define_method(:poll_key) { modmenu_poll_key if ModMenu.hotkeys? }
  end
end

#==============================================================================
# ** Shared drawing for both lists
#==============================================================================
module ModMenuDraw
  ON_COLOR  = Color.new(120, 230, 120)
  OFF_COLOR = Color.new(170, 170, 170)

  def draw_state(rect, value, kind = :bool, values = nil, suffix = "")
    if kind == :cycle
      change_color(system_color)
      draw_text(rect, (values[value] || value.to_s) + suffix, 2)
    else
      change_color(value ? ON_COLOR : OFF_COLOR)
      draw_text(rect, (value ? "ON" : "OFF") + suffix, 2)
    end
    change_color(normal_color)
  end
end

#==============================================================================
# ** Window_ModMenu - the mods
#==============================================================================
class Window_ModMenu < Window_Command
  include ModMenuDraw

  def initialize(entries)
    @entries = entries
    super(0, 0)
    self.x = (Graphics.width - width) / 2
  end

  def window_width;        500; end
  def visible_line_number; [[@entries.size, 1].max, 15].min; end   # scrolls past 15

  KEY_RIGHT = 74   # the hotkey column ends this far from the right edge (before ON/OFF)

  def make_command_list
    @entries.each_with_index { |e, i| add_command(e.label, :entry, e.available?, i) }
  end

  def entry
    @entries[current_ext] if current_data
  end

  def draw_item(index)
    e = @entries[@list[index][:ext]]
    rect = item_rect_for_text(index)
    unless e.available?
      change_color(normal_color, false)
      draw_text(rect, e.label)
      draw_text(rect, "not installed  ", 2)
      change_color(normal_color)
      return
    end
    change_color(normal_color)
    draw_text(rect, e.label)
    draw_hotkey(rect, e.key) if e.key
    if e.action
      change_color(system_color)
      draw_text(rect, e.options.empty? ? "Open" : "Open ›", 2)
      change_color(normal_color)
    else
      draw_state(rect, (e.get.call rescue false), :bool, nil, e.options.empty? ? "  " : " ›")
    end
  end

  # The hotkey, smaller and dimmed; fainter still while hotkeys are off.
  def draw_hotkey(rect, key)
    contents.font.size = 18
    change_color(system_color, ModMenu.hotkeys?)
    contents.font.color.alpha = ModMenu.hotkeys? ? 200 : 90
    draw_text(rect.x, rect.y, rect.width - KEY_RIGHT, rect.height, key, 2)
    contents.font.size = Font.default_size
    change_color(normal_color)
  end

  def update_help
    e = entry
    return @help_window.set_text("") unless e
    extra = (!e.available? || e.options.empty?) ? "" : "   (→ options)"
    @help_window.set_text(e.help + extra)
  end

  # → or Shift opens the options of the selected mod
  def process_handling
    return unless open? && active
    if entry && entry.available? && !entry.options.empty? && (Input.trigger?(:RIGHT) || Input.trigger?(:A))
      Sound.play_ok
      deactivate
      call_handler(:options)
      return
    end
    super
  end

  def cursor_right(wrap = false); end   # → is used for options
end

#==============================================================================
# ** Window_ModOptions - one mod's options
#==============================================================================
class Window_ModOptions < Window_Command
  include ModMenuDraw

  def initialize(x, y)
    @options = []
    super(x, y)
    self.openness = 0
    deactivate
  end

  def window_width;        400; end
  def visible_line_number; [[@options.size, 1].max, 8].min; end

  def setup(entry)
    @options = entry.options
    self.height = window_height
    refresh
    select(0)
    open
    activate
  end

  def make_command_list
    @options.each_with_index { |o, i| add_command(o.label, :option, true, i) }
  end

  def option
    @options[current_ext] if current_data
  end

  def draw_item(index)
    o = @options[@list[index][:ext]]
    rect = item_rect_for_text(index)
    change_color(normal_color)
    draw_text(rect, o.label)
    draw_state(rect, (o.get.call rescue nil), o.kind, o.values)
  end

  def update_help
    @help_window.set_text(option ? option.help : "")
  end

  def cursor_left(wrap = false); end
end

#==============================================================================
# ** Scene_ModMenu
#==============================================================================
class Scene_ModMenu < Scene_MenuBase
  def start
    super
    @help_window = Window_Help.new(1)
    @help_window.height = @help_window.fitting_height(1)   # other scripts enlarge it
    @help_window.create_contents
    @help_window.viewport = @viewport
    @help_window.y = Graphics.height - @help_window.height
    @title = Window_Base.new(0, 0, Graphics.width, 48)
    @title.draw_text(0, 0, @title.contents.width, @title.line_height,
                     "Mod Menu (M)    Enter: on/off    →: options    Esc: close", 1)
    @list = Window_ModMenu.new(ModMenu.entries)
    space = @help_window.y - @title.height
    @list.y = @title.height + [(space - @list.height) / 2, 0].max
    @list.height = [@list.height, space].min
    @list.help_window = @help_window
    @list.set_handler(:entry,   method(:on_entry))
    @list.set_handler(:options, method(:on_options))
    @list.set_handler(:cancel,  method(:return_scene))
    @options = Window_ModOptions.new(0, 0)
    @options.help_window = @help_window
    @options.set_handler(:option, method(:on_option))
    @options.set_handler(:cancel, method(:on_options_close))
  end

  def terminate
    super
    @title.dispose
  end

  def on_entry
    e = @list.entry
    unless e && e.available?          # not installed: never touch settings
      Sound.play_buzzer
      return @list.activate
    end
    if e.action
      ok = e.action.call
      unless ok
        Sound.play_buzzer
        @list.activate
      end
    else
      e.set.call(!(e.get.call rescue false))
      $game_map.need_refresh = true if $game_map
      e.label == "Hotkeys" ? @list.refresh : @list.redraw_current_item   # every row's key dims or brightens
      @list.activate
    end
  end

  def on_options
    e = @list.entry
    return @list.activate unless e && e.available? && !e.options.empty?
    @options.setup(e)
    @options.x = (Graphics.width - @options.width) / 2
    @options.y = [[@list.y + @list.cursor_rect.y + 24, @help_window.y - @options.height].min, @title.height].max
    @options.z = @list.z + 10
  end

  def on_option
    o = @options.option
    if o.kind == :cycle
      keys = o.values.keys
      cur = o.get.call
      o.set.call(keys[(keys.index(cur).to_i + 1) % keys.size])
    else
      o.set.call(!o.get.call)
    end
    $game_map.need_refresh = true if $game_map
    @options.redraw_current_item
    @options.activate
  end

  def on_options_close
    @options.close
    @options.deactivate
    @list.redraw_current_item
    @list.activate
    @list.update_help
  end
end

#==============================================================================
# ** Hooks: poll the key, open the menu on the map
#==============================================================================
class << Input
  alias modmenu_input_update update
  def update
    modmenu_input_update
    ModMenu.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias modmenu_update update
  def update
    modmenu_update
    modmenu_check_open
  end

  def modmenu_check_open
    return unless ModMenu.requested?
    return if scene_changing?
    if $game_map.interpreter.running? || $game_message.busy?
      ModMenu.clear_request          # not during cutscenes / events
      return
    end
    return if $game_player.moving?   # wait until the step finishes
    ModMenu.clear_request
    Sound.play_ok
    SceneManager.call(Scene_ModMenu)
  end
end
