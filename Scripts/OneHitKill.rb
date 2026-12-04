#==============================================================================
# ** One-Hit Kill for Cradle of Nightmare (RPG Maker VX Ace / RGSS3)
#------------------------------------------------------------------------------
#  While ON, any attack, skill or item used by a party member that deals HP
#  damage to an enemy does damage equal to that enemy's remaining HP, so it
#  dies in one hit. Optionally these attacks also always hit (no misses,
#  no evasion, no counters, no magic reflection).
#  Healing, buffs and other non-damage skills are not affected.
#
#  Press F8 anywhere to turn it on/off. A banner shows "ONE-HIT KILL
#  ENABLED / DISABLED" for a couple of seconds, then fades. The setting is
#  remembered between sessions (saved to ModToggles.dat in the game folder).
#
#  Works on its own; it doesn't need the other scripts.
#
#  Install: insert a new slot directly ABOVE "Main" (the very last script).
#==============================================================================

module OneHitKill
  # Settings can be changed in-game from the Mod Menu (falls back to the
  # values above when the menu isn't installed).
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

  # Key that toggles One-Hit Kill. F5, F6 and F9 are already used by this
  # game, and God Mode uses F7.
  TOGGLE_KEY = :F8

  # On or off the very first time (after that, the last setting is kept).
  START_ENABLED = false

  # Your damaging attacks never miss and can't be evaded, countered or
  # reflected while One-Hit Kill is on.
  ALWAYS_HIT = true

  # Show the on/off banner.
  SHOW_BANNER = true

  #--------------------------------------------------------------------------
  # * On/off state (saved in ModToggles.dat)
  #--------------------------------------------------------------------------
  SAVE_FILE = "ModToggles.dat"
  SAVE_KEY  = :one_hit_kill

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
    if OneHitKill.opt(:SHOW_BANNER)
      OneHitKillBanner.show(@enabled ? "ONE-HIT KILL ENABLED" : "ONE-HIT KILL DISABLED",
                            @enabled ? Color.new(255, 106, 77) : Color.new(192, 192, 192))
    end
    Sound.play_ok rescue nil
  end

  def self.toggle
    set(!enabled?)
  end

  # True when a party member is damaging an enemy's HP with this item/skill.
  def self.applies?(user, target, item)
    return false unless enabled? && user && target && item
    return false unless user.actor? && target.enemy?
    return false unless item.respond_to?(:damage) && item.damage
    d = item.damage
    d.to_hp? && (d.type == 1 || d.type == 5)   # HP damage or HP drain
  end
end

#==============================================================================
# ** Game_Battler
#==============================================================================
class Game_Battler < Game_BattlerBase
  #--------------------------------------------------------------------------
  # * Damage = the enemy's remaining HP
  #--------------------------------------------------------------------------
  alias onehitkill_make_damage_value make_damage_value
  def make_damage_value(user, item)
    onehitkill_make_damage_value(user, item)
    return unless OneHitKill.applies?(user, self, item)
    @result.hp_damage = [hp, 1].max
    @result.hp_drain  = @result.hp_damage if item.damage.drain?
    @result.critical  = false
    @result.success   = true
  end
  #--------------------------------------------------------------------------
  # * Always hit
  #--------------------------------------------------------------------------
  alias onehitkill_item_hit item_hit
  def item_hit(user, item)
    return 1.0 if OneHitKill.opt(:ALWAYS_HIT) && OneHitKill.applies?(user, self, item)
    onehitkill_item_hit(user, item)
  end

  alias onehitkill_item_eva item_eva
  def item_eva(user, item)
    return 0.0 if OneHitKill.opt(:ALWAYS_HIT) && OneHitKill.applies?(user, self, item)
    onehitkill_item_eva(user, item)
  end

  alias onehitkill_item_cnt item_cnt
  def item_cnt(user, item)
    return 0.0 if OneHitKill.opt(:ALWAYS_HIT) && OneHitKill.applies?(user, self, item)
    onehitkill_item_cnt(user, item)
  end

  alias onehitkill_item_mrf item_mrf
  def item_mrf(user, item)
    return 0.0 if OneHitKill.opt(:ALWAYS_HIT) && OneHitKill.applies?(user, self, item)
    onehitkill_item_mrf(user, item)
  end
end

#==============================================================================
# ** OneHitKillBanner - pop-up that fades out after ~2.5 seconds
#    (sits below the God Mode banner so they never overlap)
#==============================================================================
module OneHitKillBanner
  WIDTH  = 420
  HEIGHT = 44
  Y      = 112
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
# ** Hooks: check the key every input frame, draw the banner every frame
#==============================================================================
class << Input
  alias onehitkill_input_update update
  def update
    onehitkill_input_update
    OneHitKill.toggle if trigger?(OneHitKill::TOGGLE_KEY) && !OneHitKill.shift_held?   # Shift+key belongs to another mod
  end
end

class << Graphics
  alias onehitkill_graphics_update update
  def update
    OneHitKillBanner.update rescue nil
    onehitkill_graphics_update
  end
end