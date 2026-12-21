#==============================================================================
# ** God Mode                                  Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    - Protected actors never lose HP to enemies, poison/burn/bleed ticks,
#      magic shield, "Change HP" events, drain and so on. Healing still
#      works.
#    - Enemy MP and TP damage and drain is blocked (your own skill costs
#      still apply).
#    - Debuffs (ATK down, DEF down...) never land.
#    - Every state an enemy tries to put on you is blocked, plus a list of
#      harmful states that can also come from events, map traps (like the
#      leech jars) or build-up meters.
#    - The Horror, Blight and Stumble bars never show or fill, so no
#      horror stagger or horror death, no blight knock-back, and no
#      slipping or falling off (BLOCK_HORROR, BLOCK_BLIGHT, BLOCK_STUMBLE).
#    - Protected actors can never be knocked out.
#
#  SCRIPTED DEATHS (off by default)
#    BLOCK_SCRIPTED_DEATHS also stops deaths that don't go through HP:
#    traps, headshots, mimic chests, electric shocks, the chewing mouths in
#    the floor and the Horror meter.
#    It also stops the max-Horror stagger and trap loops like the
#    Corridor's electricity. A trap that throws you off a ledge first
#    (the lightning on the Floor of Bone-Bound Insects) puts you back
#    where you stood. Some story events kill you on purpose, so it's off
#    unless you turn it on.
#
#  CONTROLS
#    Press F7 anywhere to switch it on or off. A banner shows GOD MODE
#    ENABLED / DISABLED for a couple of seconds. The setting is remembered
#    between sessions (in ModToggles.dat). Turning it on also clears
#    harmful states and debuffs you already have.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module GodMode
  #============================================================================
  # SETTINGS  (the Mod Menu can also change most of these in-game)
  #============================================================================

  TOGGLE_KEY    = :F7   # on/off key (:F7 or :F8); F5, F6 and F9 belong to the game
  START_ENABLED = true  # on or off the very first time; later your choice is kept
  SHOW_BANNER   = true  # show the on/off banner
  ACTOR_IDS     = []    # who's protected; [] = party; 1 Yue Qing, 2 Fang Yu, 7 Glimmer

  # Protection
  BLOCK_MP_DAMAGE       = true   # block enemy MP damage and drain
  BLOCK_TP_DAMAGE       = true   # block enemy TP damage and drain
  ALLOW_HP_COSTS        = true   # skills that cost HP still take it; false = free too
  BLOCK_SCRIPTED_DEATHS = false  # survive traps, Horror, mimics, shocks too (see top)
  BLOCK_HORROR          = true   # the Horror bar never fills: no horror stagger or horror death
  BLOCK_BLIGHT          = true   # the Blight bar never fills: no blight knock-back
  BLOCK_STUMBLE         = true   # the Stumble bar never fills: no slipping or falling off

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # Shift held? (Shift+key combos belong to other mods)
  SHIFT_STATE = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  def self.shift_held?
    (SHIFT_STATE.call(0x10) & 0x8000) != 0
  rescue
    false
  end

  # Harmful states blocked no matter where they come from (enemy skills,
  # events, build-up meters, map traps). Enemy-inflicted states are blocked
  # anyway; this list catches the ones applied by events instead.
  # Remove an ID from this list if something story-related breaks.
  ALWAYS_BLOCK_STATES = [
    2,   # Poison
    3,   # Blind
    4,   # Slowed
    5,   # Confusion
    6,   # Drowsy / Sleep
    8,   # Stun
    11,  # Pre-battle stun (map ambush)
    12,  # Radiation
    27,  # Hemorrhage
    28,  # Bleed
    30,  # Agony
    32,  # Terror
    33,  # Toxic
    34,  # Strong restraint
    36,  # Pharmacological blockage ("feels unwell")
    37,  # Stance broken
    42,  # Stance broken+
    46,  # Restraint
    47,  # Eye peeled
    54,  # Burning
    55,  # Chill / Cold
    56,  # Flash fire
    57,  # Fierce burning
    59,  # Fierce burning+
    69,  # Thin-ice freeze
    88,  # Guard broken
    89,  # Paralysis
    90,  # Paralysis build-up
    94,  # Daze 1
    95,  # Hallucination
    97,  # Daze 2
    98,  # Drowsy+
    100, # Crippled leg
    101, # Can't cast
    107, # Death sentence
    119, # Acid slime
    196, # Weapon deflected (backstabbed on the map)
    198, # Extreme weakness
    202, # Laceration
    211, # Magic stun
    213, # Great Emptiness (low sanity)
    216, # Emptiness (low sanity)
    240, # Weak poison
    245, # Wet (slowed)
    247, # Petrified
    248, # Petrifying
    268, # Terror spread
    272, # Oiled
    278, # Slime
    355, # Toxic smoke
    415, # Decay
    419, # Decay (player)
    471, # Crossbow instant-death mark
    480, # Mark of death
    533, 534, 535, 536, # Leech infestation 1-4 (leech-jar traps)
    540, # Paranoia
    541, # Fire PTSD
    543, # Blood loss
    580, # Spell block
    581, # Spell block (supreme)
    636, 637, 638, 639, 640, 641, 642, 643, 644, 645, # Death chill
    647, # Internal injury
    648, # Acid weak-point exposed
    656, # Black moth swarm (on player)
    769, # Vital damaged
    786, # Scald
    803, # Poisoned marrow
    820, # Drowsy+
    854, # Ring corrosion
  ]

  # Common events that kill the player in this game:
  #   6   ★死亡           the death/respawn sequence everything funnels into
  #   34  ★陷阱 死亡判定  trap death roll (50% chance)
  #   70  ▲骇死成功       Horror meter full -> death
  #   187 宝箱怪          mimic chest death cutscene
  #   188 爆头死          headshot death
  DEATH_EVENTS = [6, 34, 70, 187, 188]

  # Switches that set off death traps and are only cleared by dying:
  #   118  electrocution in the Corridor (Research Lab)
  #   129  various traps (Frozen Blood, Stagnant Street, Craggy Path...)
  #   99   mimic chests / Mass Disposal Area
  #   464  village trap
  #   630  falling in the Dream of Eternal Descent
  #   463  chewed up by a mouth in the floor (Big Public Bathroom, Room No. 3, outhouse)
  TRAP_SWITCHES = [118, 129, 99, 464, 630, 463]

  # Death-only trap switches that are set again every frame while you stand
  # in the trap (e.g. the Corridor's electrified tiles), so clearing them
  # afterwards isn't enough. With scripted deaths blocked, these simply
  # never turn on, and you walk through unharmed.
  #   118  【机关死通用】 mechanism death (electrocution)
  NEVER_TRIGGER = [118]

  # Build-up bars that stagger you when they fill (to 100):
  #   31  【●骇死条】 Horror - freezes you, heartbeat, then the horror death.
  #       Handled when scripted deaths are blocked.
  #   30  【●中毒条】 Blight - knocks you back a step and applies Blight.
  #       God Mode blocks the Blight state, so the game never drains the bar
  #       and the knock-back would repeat; handled whenever God Mode is on.
  # Instead of filling, the bar resets to 0 (as the game does afterwards).
  HORROR_METER = 31
  BLIGHT_METER = 30
  METER_FULL   = 100

  # The Stumble bar (Rubble Pile, mountain village rooftops) fills while you
  # stand on unsteady ground; full means you slide or fall to your death.
  # Its full mark is 60, 80 or 240 depending on the place, so with
  # BLOCK_STUMBLE it's kept at 0 and its bar isn't shown at all.
  STUMBLE_METER = 33

  # Each bar and the option that blocks it. A blocked bar is kept at 0 and
  # never shown, the same way for all three.
  METER_OPTIONS = { HORROR_METER => :BLOCK_HORROR, BLIGHT_METER => :BLOCK_BLIGHT, STUMBLE_METER => :BLOCK_STUMBLE }

  def self.blocks_meter?(var_id)
    option = METER_OPTIONS[var_id]
    option ? enabled? && opt(option) : false
  end

  def self.block_stumble?
    blocks_meter?(STUMBLE_METER)
  end

  def self.meter_reset?(var_id, value)
    return false unless value.is_a?(Integer)
    return true if value > 0 && blocks_meter?(var_id)
    # With "No horror build-up" off, "Survive trap & horror deaths" still
    # empties a full Horror bar so it can't kill you.
    var_id == HORROR_METER && value >= METER_FULL && block_death_event?(70)
  end

  def self.protects?(battler)
    return false unless enabled? && battler && battler.actor?
    ACTOR_IDS.empty? || ACTOR_IDS.include?(battler.id)
  end

  #--------------------------------------------------------------------------
  # * On/off state (saved in ModToggles.dat)
  #--------------------------------------------------------------------------
  SAVE_FILE = "ModToggles.dat"
  SAVE_KEY  = :god_mode

  def self.enabled?
    @enabled = load_setting if @enabled.nil?
    @enabled
  end

  def self.load_setting
    data = File.exist?(SAVE_FILE) ? load_data(SAVE_FILE) : {}
    data.key?(SAVE_KEY) ? data[SAVE_KEY] : START_ENABLED
  rescue
    START_ENABLED
  end

  def self.save_setting
    data = (File.exist?(SAVE_FILE) ? load_data(SAVE_FILE) : {}) rescue {}
    data = {} unless data.is_a?(Hash)
    data[SAVE_KEY] = @enabled
    save_data(data, SAVE_FILE)
  rescue
    # folder not writable: setting just won't be remembered
  end

  def self.set(on)
    @enabled = !!on
    save_setting
    cleanse_party if @enabled
    if GodMode.opt(:SHOW_BANNER)
      GodModeBanner.show(@enabled ? "GOD MODE ENABLED" : "GOD MODE DISABLED",
                         @enabled ? Color.new(255, 211, 77) : Color.new(192, 192, 192))
    end
    Sound.play_ok rescue nil
  end

  def self.toggle
    set(!enabled?)
  end

  # Remove harmful states and debuffs the party already has.
  def self.cleanse_party
    return unless $game_party
    $game_party.members.each do |actor|
      next unless protects?(actor)
      actor.states.each do |st|
        actor.remove_state(st.id) if ALWAYS_BLOCK_STATES.include?(st.id)
      end
      8.times { |i| actor.remove_buff(i) if actor.debuff?(i) }
      actor.refresh
    end
  end

  def self.block_death_event?(id)
    GodMode.opt(:BLOCK_SCRIPTED_DEATHS) && DEATH_EVENTS.include?(id) &&
      $game_party && protects?($game_party.leader)
  end

  # Undo whatever the trap/meter set up before the death call, so the
  # game doesn't stay frozen or black.
  def self.after_blocked_death
    mimic_grab = $game_switches[99]
    $game_switches[371] = false  # ●骇死 (Horror death trigger)
    $game_switches[461] = false  # ●陷阱死开关 (trap death switch)
    $game_switches[52]  = false  # 【禁用/定身】 (player frozen)
    $game_switches[133] = false  # 【死亡演出定身】 (frozen for death scene)
    $game_variables[31] = 0      # 【●骇死条】 Horror meter
    $game_variables[32] = 0      # ●陷阱 死亡判定 trap death roll
    # Trap triggers. Each of these starts autorun events that call the
    # death event, and only the death sequence turns them back off (common
    # event 14). Left on, the trap would restart every frame and freeze you.
    TRAP_SWITCHES.each { |id| $game_switches[id] = false }
    # A mimic that grabbed you lets go as if you'd stepped away in time, so
    # it doesn't grab you again every frame and you can walk up to fight it.
    if mimic_grab
      $game_switches[100] = true   # ●宝箱怪通用3 (mimic dodged, ready to fight)
      $game_switches[88]  = true   # ●宝箱怪通用4
    end
    $game_variables[89] = 0 if $game_variables[89] < 3   # Mass Disposal Area chase (as death does)
    rescue_player
    screen = $game_party.in_battle ? $game_troop.screen : $game_map.screen
    screen.start_fadein(30) if screen.brightness < 255
  end

  # Some traps play a fall before the death call: the player is made
  # see-through, walked off the ledge and faded out (e.g. the lightning on
  # the Floor of Bone-Bound Insects). With the death blocked you'd be left
  # invisible inside the wall, so put them back where they last stood.
  # [map id, x, y, direction] of the last tile you stood on yourself.
  @safe_spot = nil
  def self.remember_spot(p)
    seen = p.instance_variable_get(:@origin_opacity) || p.opacity   # stealth dims the opacity, not this
    return if p.move_route_forcing || p.moving? || seen < 255 || p.instance_variable_get(:@through)
    s = @safe_spot
    return if s && s[0] == $game_map.map_id && s[1] == p.x && s[2] == p.y
    return unless [2, 4, 6, 8].any? { |d| $game_map.passable?(p.x, p.y, d) }
    @safe_spot = [$game_map.map_id, p.x, p.y, p.direction]
  end

  def self.stranded?(p)
    p.opacity == 0 || p.instance_variable_get(:@origin_opacity) == 0 || !$game_map.valid?(p.x, p.y) || [2, 4, 6, 8].none? { |d| $game_map.passable?(p.x, p.y, d) }
  end

  def self.rescue_player
    p = $game_player; s = @safe_spot
    return unless p && $game_map && s && s[0] == $game_map.map_id && !$game_party.in_battle
    return unless stranded?(p)
    p.send(:restore_move_route) if p.move_route_forcing
    p.instance_variable_set(:@through, false)
    p.instance_variable_set(:@direction_fix, false)
    p.opacity = 255
    # the game's symbol-encounter script copies this back into the opacity
    # every frame; the fall route set it to 0
    p.instance_variable_set(:@origin_opacity, 255) if p.instance_variable_defined?(:@origin_opacity)
    p.moveto(s[1], s[2])
    p.set_direction(s[3])
  end
end

#==============================================================================
# ** Game_Battler
#==============================================================================
class Game_Battler < Game_BattlerBase
  #--------------------------------------------------------------------------
  # * Apply an action to us: remember the attacker, and afterwards undo any
  #   HP/MP/TP loss that slipped through (e.g. magic shield edits @hp
  #   directly).
  #--------------------------------------------------------------------------
  alias godmode_item_apply item_apply
  def item_apply(user, item)
    protect = GodMode.protects?(self)
    old_hp, old_mp, old_tp = @hp, @mp, @tp
    @godmode_attacker = user
    godmode_item_apply(user, item)
    if protect
      @hp = old_hp if @hp < old_hp
      if user && user.enemy?
        @mp = old_mp if GodMode.opt(:BLOCK_MP_DAMAGE) && @mp < old_mp
        @tp = old_tp if GodMode.opt(:BLOCK_TP_DAMAGE) && @tp < old_tp
      end
    end
  ensure
    @godmode_attacker = nil
  end
  #--------------------------------------------------------------------------
  # * Zero out incoming damage numbers (healing still works)
  #--------------------------------------------------------------------------
  alias godmode_make_damage_value make_damage_value
  def make_damage_value(user, item)
    godmode_make_damage_value(user, item)
    return unless GodMode.protects?(self)
    if @result.hp_damage > 0
      @result.hp_damage = 0
      @result.hp_drain  = 0
    end
    if GodMode.opt(:BLOCK_MP_DAMAGE) && @result.mp_damage > 0
      @result.mp_damage = 0
      @result.mp_drain  = 0
    end
    if GodMode.opt(:BLOCK_TP_DAMAGE) && @result.tp_damage > 0
      @result.tp_damage = 0
      @result.tp_drain  = 0 if @result.respond_to?(:tp_drain=)
    end
  end
  #--------------------------------------------------------------------------
  # * Slip damage (poison, burn, bleed) shows/does nothing
  #--------------------------------------------------------------------------
  alias godmode_regenerate_hp regenerate_hp
  def regenerate_hp
    godmode_regenerate_hp
    if GodMode.protects?(self) && @result.hp_damage > 0
      @result.hp_damage = 0
    end
  end
  #--------------------------------------------------------------------------
  # * Let skill HP costs through if configured
  #--------------------------------------------------------------------------
  alias godmode_pay_skill_cost pay_skill_cost
  def pay_skill_cost(skill)
    @godmode_paying_cost = GodMode::ALLOW_HP_COSTS
    godmode_pay_skill_cost(skill)
  ensure
    @godmode_paying_cost = false
  end
  #--------------------------------------------------------------------------
  # * Block debuffs
  #--------------------------------------------------------------------------
  alias godmode_add_debuff add_debuff
  def add_debuff(param_id, turns)
    return if GodMode.protects?(self)
    godmode_add_debuff(param_id, turns)
  end
  #--------------------------------------------------------------------------
  # * Block knockout, enemy-inflicted states, and listed harmful states
  #--------------------------------------------------------------------------
  def godmode_block_state?(state_id)
    return false unless GodMode.protects?(self)
    return true if state_id == death_state_id
    return true if GodMode::ALWAYS_BLOCK_STATES.include?(state_id)
    return true if @godmode_attacker && @godmode_attacker.enemy?
    false
  end

  alias godmode_add_state add_state
  def add_state(state_id)
    return if godmode_block_state?(state_id)
    godmode_add_state(state_id)
  end

  alias godmode_add_new_state add_new_state
  def add_new_state(state_id)
    return if godmode_block_state?(state_id)
    godmode_add_new_state(state_id)
  end
end

#==============================================================================
# ** Game_Actor
#==============================================================================
class Game_Actor < Game_Battler
  #--------------------------------------------------------------------------
  # * Catch-all: HP can never go down (events, traps, other scripts)
  #--------------------------------------------------------------------------
  alias godmode_hp_set hp=
  def hp=(value)
    if GodMode.protects?(self) && @hp && value < @hp && !@godmode_paying_cost
      value = @hp
    end
    godmode_hp_set(value)
  end
  #--------------------------------------------------------------------------
  # * No damage-floor damage or screen flash
  #--------------------------------------------------------------------------
  alias godmode_execute_floor_damage execute_floor_damage
  def execute_floor_damage
    return if GodMode.protects?(self)
    godmode_execute_floor_damage
  end
end

#==============================================================================
# ** Game_Variables - Horror / Blight / Stumble bars reset instead of filling
#==============================================================================
class Game_Variables
  alias godmode_set_variable []=
  def []=(variable_id, value)
    value = 0 if GodMode.meter_reset?(variable_id, value)
    godmode_set_variable(variable_id, value)
  end
end

#==============================================================================
# ** Game_Interpreter - don't show a blocked Horror / Blight / Stumble bar
#==============================================================================
class Game_Interpreter
  if method_defined?(:bar_v)
    alias godmode_bar_v bar_v
    def bar_v(var_id, bonus, max, min, text)
      if GodMode.blocks_meter?(var_id)
        $game_variables[var_id] = 0
        return
      end
      godmode_bar_v(var_id, bonus, max, min, text)
    end
  end
end

#==============================================================================
# ** Game_Switches - death-only trap switches never turn on while protected
#==============================================================================
class Game_Switches
  alias godmode_set_switch []=
  def []=(switch_id, value)
    if value && GodMode::NEVER_TRIGGER.include?(switch_id) && GodMode.block_death_event?(6)
      value = false
    end
    godmode_set_switch(switch_id, value)
  end
end

#==============================================================================
# ** Game_Interpreter - skip "Call Common Event" for death events
#==============================================================================
class Game_Interpreter
  alias godmode_command_117 command_117
  def command_117
    if GodMode.block_death_event?(@params[0])
      GodMode.after_blocked_death
      # A trap that fades the screen out right after the death call (the
      # chewing mouths) counts on the respawn to fade it back in: with the
      # death blocked there's no respawn, so skip that fade-out.
      nxt = @list && @list[@index + 1]
      @index += 1 if nxt && nxt.code == 221
      return
    end
    godmode_command_117
  end
end

#==============================================================================
# ** Game_Temp - drop death events queued by skills/items
#==============================================================================
class Game_Temp
  alias godmode_reserve_common_event reserve_common_event
  def reserve_common_event(common_event_id)
    if GodMode.block_death_event?(common_event_id)
      GodMode.after_blocked_death
      return
    end
    godmode_reserve_common_event(common_event_id)
  end
end

#==============================================================================
# ** Game_CommonEvent - stop parallel death events (Horror meter death)
#==============================================================================
class Game_CommonEvent
  alias godmode_active? active?
  def active?
    if @event && GodMode.block_death_event?(@event.id) && godmode_active?
      GodMode.after_blocked_death
      return false
    end
    godmode_active?
  end
end

#==============================================================================
# ** GodModeBanner - pop-up that fades out after ~2.5 seconds
#==============================================================================
module GodModeBanner
  WIDTH  = 420
  HEIGHT = 44
  Y      = 60
  FRAMES = 150

  def self.show(text, color)
    @text, @color, @timer = text, color, FRAMES
    @drawn = false
  end

  def self.update
    return unless @timer && @timer > 0
    if @sprite.nil? || @sprite.disposed?
      @sprite = Sprite.new
      @sprite.bitmap = Bitmap.new(WIDTH, HEIGHT)
      @sprite.z = 10000
      @drawn = false
    end
    unless @drawn
      b = @sprite.bitmap
      b.clear
      b.fill_rect(0, 0, WIDTH, HEIGHT, Color.new(0, 0, 0, 180))
      b.font.size = 26
      b.font.bold = true
      b.font.outline = true
      b.font.out_color = Color.new(0, 0, 0, 230)
      b.font.color = @color
      b.draw_text(0, 0, WIDTH, HEIGHT, @text, 1)
      @sprite.x = (Graphics.width - WIDTH) / 2
      @sprite.y = Y
      @drawn = true
    end
    @timer -= 1
    @sprite.opacity = [255, @timer * 9].min
    @sprite.visible = @timer > 0
  end
end

#==============================================================================
# ** Game_Player - remember the last tile you stood on (see rescue_player)
#==============================================================================
class Game_Player < Game_Character
  alias godmode_player_update update
  def update
    godmode_player_update
    GodMode.remember_spot(self) if GodMode.enabled?
  end
end

#==============================================================================
# ** Hooks: check the key every input frame, draw the banner every frame
#==============================================================================
class << Input
  alias godmode_input_update update
  def update
    godmode_input_update
    GodMode.toggle if trigger?(GodMode::TOGGLE_KEY) && !GodMode.shift_held?   # Shift+key belongs to another mod
  end
end

class << Graphics
  alias godmode_graphics_update update
  def update
    GodModeBanner.update rescue nil
    godmode_graphics_update
  end
end
