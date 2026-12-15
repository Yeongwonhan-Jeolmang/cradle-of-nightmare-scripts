#==============================================================================
# ** Freeze Enemies                            Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Enemies on the map stop moving entirely: no wandering, no chasing, no
#    "spotted you" reactions.
#
#    - Only map events that can start a battle are frozen; NPCs, doors and
#      everything else move normally.
#    - Cutscenes still move them, so story events and death animations
#      play out as usual.
#    - Walking INTO a frozen enemy still starts the fight, so you can pick
#      your battles.
#    - Different from Stealth Mode: stealth stops enemies noticing you;
#      this stops them moving at all.
#
#  CONTROLS
#    Press Shift+F4 anywhere (a banner shows FREEZE ENEMIES ON / OFF), or
#    use the Mod Menu. The setting is remembered in ModToggles.dat.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module FreezeEnemies
  #============================================================================
  # SETTINGS  (the Mod Menu can also switch it on and off)
  #============================================================================

  START_ENABLED = false  # on when the game starts (if never switched before)
  TOGGLE_KEY    = 0x73   # hotkey: Shift + this key; 0x73 = F4, nil = no hotkey
  SHOW_BANNER   = true   # show the on/off banner

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  SAVE_FILE = "ModToggles.dat"
  SAVE_KEY  = :freeze_enemies

  @cache = {}

  def self.enabled?
    @enabled = load_setting if @enabled.nil?
    @enabled
  end

  def self.load_setting
    data = File.exist?(SAVE_FILE) ? load_data(SAVE_FILE) : {}
    data.is_a?(Hash) && data.key?(SAVE_KEY) ? data[SAVE_KEY] : START_ENABLED
  rescue
    START_ENABLED
  end

  def self.set(on)
    @enabled = !!on
    begin
      data = (File.exist?(SAVE_FILE) ? load_data(SAVE_FILE) : {}) rescue {}
      data = {} unless data.is_a?(Hash)
      data[SAVE_KEY] = @enabled
      save_data(data, SAVE_FILE)
    rescue
    end
  end

  def self.toggle
    set(!enabled?)
    if SHOW_BANNER
      FreezeEnemiesBanner.show(@enabled ? "FREEZE ENEMIES ON" : "FREEZE ENEMIES OFF",
                               @enabled ? Color.new(140, 200, 255) : Color.new(192, 192, 192))
    end
    Sound.play_ok rescue nil
  end

  #--------------------------------------------------------------------------
  # * Hotkey: Shift + TOGGLE_KEY (only while the game window is focused)
  #--------------------------------------------------------------------------
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

  def self.poll_key
    return unless TOGGLE_KEY
    down = (GetAsyncKeyState.call(TOGGLE_KEY) & 0x8000) != 0 &&
           (GetAsyncKeyState.call(0x10) & 0x8000) != 0          # Shift held
    down &&= (GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND)
    toggle if down && !@was_down
    @was_down = down
  end

  # An enemy = any map event with a Battle Processing command on any page.
  # The answer is remembered per map and event number, not by keeping the
  # event itself, so maps you've left don't stay in memory.
  def self.enemy?(rpg_event, map_id = nil)
    return scan_enemy(rpg_event) unless map_id
    key = map_id * 100000 + rpg_event.id
    return @cache[key] if @cache.key?(key)
    @cache[key] = scan_enemy(rpg_event)
  end

  def self.scan_enemy(rpg_event)
    rpg_event.pages.any? { |page| (page.list || []).any? { |c| c.code == 301 } }
  end
end

class Game_Event < Game_Character
  def freeze_enemies_frozen?
    FreezeEnemies.enabled? && @event && FreezeEnemies.enemy?(@event, @map_id) &&
      !@move_route_forcing
  end

  # Autonomous movement (random, approach, custom routes, chase scripts)
  alias freeze_enemies_update_self_movement update_self_movement
  def update_self_movement
    return if freeze_enemies_frozen?
    freeze_enemies_update_self_movement
  end

  # "Spotted you" reaction (balloon + sound + speed-up) from the enemy
  # movement script
  if method_defined?(:update_symbol_reaction)
    alias freeze_enemies_update_symbol_reaction update_symbol_reaction
    def update_symbol_reaction
      return if freeze_enemies_frozen?
      freeze_enemies_update_symbol_reaction
    end
  end
end

#==============================================================================
# ** Banner + hotkey hooks
#==============================================================================
module FreezeEnemiesBanner
  WIDTH  = 420
  HEIGHT = 44
  Y      = 216          # below the God Mode / One-Hit Kill / Stealth banners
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

class << Input
  alias freeze_enemies_input_update update
  def update
    freeze_enemies_input_update
    FreezeEnemies.poll_key rescue nil
  end
end

class << Graphics
  alias freeze_enemies_graphics_update update
  def update
    FreezeEnemiesBanner.update rescue nil
    freeze_enemies_graphics_update
  end
end
