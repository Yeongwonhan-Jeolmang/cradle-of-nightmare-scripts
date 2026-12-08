#==============================================================================
# ** Stealth Mode                              Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Uses the game's own stealth, with no time limit and no skill needed:
#
#    - Map enemies don't notice or chase you (you look semi-transparent,
#      exactly like the native Stealth skill).
#    - Enemies can't start a fight by wandering into you.
#    - You can still walk into an enemy on purpose: from behind it's the
#      game's normal stealth backstab, from the front it's a normal fight.
#    - Sensors and watchers that ignore stealthed players ignore you.
#    - The game's 60-step stealth timer never runs out.
#    - Blood puddles don't stagger you or break your stealth
#      (IGNORE_BLOOD).
#
#  SAFETY
#    - Nothing changes while a cutscene or event is running.
#    - If the game breaks your stealth any other way (backstab, detection
#      crystal...), it comes back on its own afterwards.
#    - Some areas (Seaside Fortress, Sunken Layer, Main Hall) have tiles
#      that reveal stealthed players and push you back. While you stand on
#      those tiles the sneak state is paused, so they never trigger;
#      enemies still ignore you there.
#    - Story fights, bosses and scripted ambushes aren't affected.
#
#  CONTROLS
#    Press F4 anywhere to switch it on or off. A banner shows STEALTH MODE
#    ENABLED / DISABLED. The setting is remembered between sessions (in
#    ModToggles.dat).
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module StealthMode
  #============================================================================
  # SETTINGS  (the Mod Menu can also change most of these in-game)
  #============================================================================

  TOGGLE_KEY     = 0x73   # on/off key (Windows key code); 0x73 = F4
  START_ENABLED  = false  # on or off the very first time; later your choice is kept
  SHOW_BANNER    = true   # show the on/off banner
  NATIVE_SNEAK   = true   # also use the game's sneak state (backstab, sensors, icon)
  NO_ENEMY_BUMPS = true   # map enemies can't start fights by walking into you
  IGNORE_BLOOD   = true   # blood puddles don't stagger you or break stealth

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # The game's stealth pieces.
  STEALTH_SWITCH = 376   # ●潜行 (sneaking)
  STEALTH_STATE  = 189   # ●潜行 state
  TIMER_EVENT    = 213   # ●潜行判定 - ends stealth after 60 steps
  BREAK_REGIONS  = [49]  # tiles where the game reveals stealthed players
  BLOOD_EVENT    = 438   # |■|血迹破潜行 - blood puddle: stealth lost + stagger

  def self.ignore_blood?
    enabled? && StealthMode.opt(:IGNORE_BLOOD)
  end

  #--------------------------------------------------------------------------
  # * On/off state (saved in ModToggles.dat)
  #--------------------------------------------------------------------------
  SAVE_FILE = "ModToggles.dat"
  SAVE_KEY  = :stealth_mode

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
  end

  def self.set(on)
    @enabled = !!on
    save_setting
    clear_stealth unless @enabled
    $game_map.need_refresh = true if $game_map
    if StealthMode.opt(:SHOW_BANNER)
      StealthBanner.show(@enabled ? "STEALTH MODE ENABLED" : "STEALTH MODE DISABLED",
                         @enabled ? Color.new(120, 200, 255) : Color.new(192, 192, 192))
    end
    Sound.play_ok rescue nil
  end

  def self.toggle
    set(!enabled?)
  end

  #--------------------------------------------------------------------------
  # * Keep stealth up (called every frame on the map)
  #--------------------------------------------------------------------------
  def self.maintain
    return unless enabled? && $game_player && $game_map && $game_party
    count = $game_player.instance_variable_get(:@stealth_count) || 0
    $game_player.stealth_count = 9999 if count < 1000
    return unless StealthMode.opt(:NATIVE_SNEAK)
    return if $game_map.interpreter.running? || $game_message.busy?
    if on_break_region?
      remove_sneak
    else
      apply_sneak
    end
  end

  def self.on_break_region?
    BREAK_REGIONS.include?($game_map.region_id($game_player.x, $game_player.y))
  end

  def self.apply_sneak
    $game_switches[STEALTH_SWITCH] = true unless $game_switches[STEALTH_SWITCH]
    $game_party.members.each do |actor|
      actor.add_state(STEALTH_STATE) unless actor.state?(STEALTH_STATE)
      actor.reset_state_counts(STEALTH_STATE)   # never wears off by walking
    end
  end

  def self.remove_sneak
    $game_switches[STEALTH_SWITCH] = false if $game_switches[STEALTH_SWITCH]
    $game_party.members.each do |actor|
      actor.remove_state(STEALTH_STATE) if actor.state?(STEALTH_STATE)
    end
  end

  def self.clear_stealth
    return unless $game_player && $game_party
    $game_player.reset_stealth
    remove_sneak if StealthMode.opt(:NATIVE_SNEAK)
  end

  #--------------------------------------------------------------------------
  # * Hotkey (only while the game window is focused)
  #--------------------------------------------------------------------------
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

  def self.poll_key
    down = (GetAsyncKeyState.call(TOGGLE_KEY) & 0x8000) != 0
    down &&= (GetAsyncKeyState.call(0x10) & 0x8000) == 0   # Shift+key belongs to another mod
    down &&= (GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND)
    toggle if down && !@was_down
    @was_down = down
  end
end

#==============================================================================
# ** Game_Player - keep stealth up every frame
#==============================================================================
class Game_Player < Game_Character
  alias stealthmode_update update
  def update
    stealthmode_update
    StealthMode.maintain
  end
end

#==============================================================================
# ** Game_Event - enemies can't start fights by bumping into you
#==============================================================================
class Game_Event < Game_Character
  alias stealthmode_check_event_trigger_touch check_event_trigger_touch
  def check_event_trigger_touch(x, y)
    if StealthMode.opt(:NO_ENEMY_BUMPS) && StealthMode.enabled? && @symbol_encount
      return
    end
    stealthmode_check_event_trigger_touch(x, y)
  end
end

#==============================================================================
# ** Game_Interpreter - blood puddles do nothing while in Stealth Mode
#==============================================================================
class Game_Interpreter
  alias stealthmode_command_117 command_117
  def command_117
    return if @params[0] == StealthMode::BLOOD_EVENT && StealthMode.ignore_blood?
    stealthmode_command_117
  end
end

#==============================================================================
# ** Game_CommonEvent - switch off the 60-step stealth timer
#==============================================================================
class Game_CommonEvent
  alias stealthmode_active? active?
  def active?
    if @event && @event.id == StealthMode::TIMER_EVENT &&
       StealthMode.opt(:NATIVE_SNEAK) && StealthMode.enabled?
      return false
    end
    stealthmode_active?
  end
end

#==============================================================================
# ** StealthBanner - pop-up that fades out after ~2.5 seconds
#    (below the God Mode and One-Hit Kill banners)
#==============================================================================
module StealthBanner
  WIDTH  = 420
  HEIGHT = 44
  Y      = 164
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
# ** Hooks: key check every input frame, banner every frame
#==============================================================================
class << Input
  alias stealthmode_input_update update
  def update
    stealthmode_input_update
    StealthMode.poll_key rescue nil
  end
end

class << Graphics
  alias stealthmode_graphics_update update
  def update
    StealthBanner.update rescue nil
    stealthmode_graphics_update
  end
end
