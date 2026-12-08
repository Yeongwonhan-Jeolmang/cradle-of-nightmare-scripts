#==============================================================================
# ** Enemy HP Display                          Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Shows enemy HP numbers in battle.
#
#    - Regular enemies: the small HP bar under each enemy is made a little
#      taller and the number is drawn INSIDE it. The text shrinks to fit,
#      and falls back to a shorter format if needed, so numbers never
#      spill out and overlap on multi-part enemies.
#    - Bosses: the small bar isn't drawn (their state icons still are);
#      the number goes on the big boss bar at the bottom instead.
#    - Enemies the game hides the bar for (statues, lamps, special
#      enemies) get one too, except scripted unkillable ones with 999,999+
#      HP.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. If you installed an older version,
#    replace it with this one. Works on its own; the Mod Menu is optional.
#
#==============================================================================

module EnemyHPDisplay
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED = true  # false = this script does nothing

  # Small bar under regular enemies
  # :current_max (1234/5000), :current (1234) or :percent (25%)
  FORMAT              = :current_max

  BAR_HEIGHT          = 12            # the game's own is 4, too thin for text
  FONT_MAX            = 12            # largest font size tried
  FONT_MIN            = 11            # smallest font size tried
  SHOW_HIDDEN_ENEMIES = true          # bar for enemies the game hides it for...
  HIDDEN_MAX_HP_LIMIT = 999999        # ...unless they have this much max HP
  LIFT_ABOVE_BOSS_BAR = true          # boss fights: small bars go above the boss bar

  # Big boss bar
  SHOW_BOSS_NUMBERS = true          # draw the HP number on the boss bar
  BOSS_FORMAT       = :current_max  # :current_max, :current or :percent
  BOSS_FONT_SIZE    = 14            # number size

  # Colours
  COLOR      = Color.new(255, 255, 255)  # numbers in the small bars
  BOSS_COLOR = Color.new(255, 255, 255)  # number on the boss bar

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  def self.text(hp, mhp, fmt)
    case fmt
    when :current then hp.to_s
    when :percent then "#{mhp > 0 ? (hp * 100 / mhp) : 0}%"
    else "#{hp}/#{mhp}"
    end
  end

  def self.boss?(enemy)
    enemy.respond_to?(:boss_hp_meter) && enemy.boss_hp_meter
  end

  # Is a boss with the big bar alive in this battle?
  def self.boss_fight?
    return false unless $game_troop
    $game_troop.members.any? { |e| boss?(e) && e.exist? && !e.dead? }
  rescue
    false
  end

  # Formats to try, starting with the chosen one.
  def self.fallbacks
    order = [:current_max, :current, :percent]
    order[(order.index(EnemyHPDisplay.opt(:FORMAT)) || 0)..-1]
  end
end

#==============================================================================
# ** Small bar under each enemy (script "敌人HP条")
#==============================================================================
class Sprite_EnemyStatus < Sprite_Base
  #--------------------------------------------------------------------------
  # * Raise everything drawn for an enemy while @ehp_lift is set
  #--------------------------------------------------------------------------
  alias enemyhpdisplay_container_y container_y
  def container_y(enemy_sprite)
    y = enemyhpdisplay_container_y(enemy_sprite)
    return y unless @ehp_lift && @ehp_lift > 0
    y -= @ehp_lift
    # keep the lifted bar clear of the enemy's own action (ATB) gauge
    # (only when the gauge really sits where the bar is; some enemies move
    # their gauge far up or off-screen on purpose)
    gy = enemyhpdisplay_action_gauge_y(enemy_sprite)
    if gy
      bar_top = y + Saba::SesUi::BAR_OFFSET_Y - 3
      bar_bottom = y + Saba::SesUi::BAR_OFFSET_Y + EnemyHPDisplay::BAR_HEIGHT + 3
      if gy + 6 > bar_top && gy < bar_bottom
        y = gy - 5 - EnemyHPDisplay::BAR_HEIGHT - Saba::SesUi::BAR_OFFSET_Y
      end
    end
    y
  end

  # Top of the action gauge drawn under an enemy, or nil if it has none.
  def enemyhpdisplay_action_gauge_y(enemy_sprite)
    return nil unless defined?(ATB) && ATB::ENEMY_GAUGE_DRAW_DATA[3]
    e = enemy_sprite.battler
    high = e.respond_to?(:gauge_high) ? e.gauge_high : 0
    enemy_sprite.y - high + ATB::ENEMY_GAUGE_POS_DATA[3]
  rescue
    nil
  end

  def enemyhpdisplay_lift_amount
    return 0 unless EnemyHPDisplay.opt(:ENABLED) && EnemyHPDisplay.opt(:LIFT_ABOVE_BOSS_BAR)
    return 0 unless EnemyHPDisplay.boss_fight?
    top = ($game_system.boss_hp_meter[1] rescue nil) || MOG_BOSS_HP_METER::LAYOUT_POSITION[1]
    limit = top + MOG_BOSS_HP_METER::NAME_POSITION[1] - 4     # above the boss name
    bottom = Saba::SesUi::CONTAINER_Y + Saba::SesUi::BAR_OFFSET_Y + EnemyHPDisplay::BAR_HEIGHT
    [bottom - limit, 0].max
  end

  alias enemyhpdisplay_draw_status draw_status
  def draw_status
    @ehp_lift = enemyhpdisplay_lift_amount
    enemyhpdisplay_draw_status
  ensure
    @ehp_lift = 0
  end

  #--------------------------------------------------------------------------
  # * Taller bar with the number inside it; nothing for bosses
  #--------------------------------------------------------------------------
  alias enemyhpdisplay_draw_hp_mp_bar draw_hp_mp_bar
  def draw_hp_mp_bar(enemy_sprite, old_x, next_x, can_shift)
    unless EnemyHPDisplay.opt(:ENABLED) && Saba::SesUi::SHOW_HP_BAR
      return enemyhpdisplay_draw_hp_mp_bar(enemy_sprite, old_x, next_x, can_shift)
    end
    enemy = enemy_sprite.battler
    if EnemyHPDisplay.opt(:SHOW_BOSS_NUMBERS) && EnemyHPDisplay.boss?(enemy)
      return false                        # the big boss bar shows its HP
    end
    width  = Saba::SesUi::BAR_WIDTH
    height = EnemyHPDisplay::BAR_HEIGHT
    x = enemy_sprite.x
    y = container_y(enemy_sprite)
    shift = false
    if can_shift
      margin = Saba::SesUi::USE_BACKGROUND_IMAGE ?
               Saba::SesUi::MARGIN_LEFT + Saba::SesUi::MARGIN_RIGHT : 4
      if x + width + margin > next_x || old_x + width + margin > x
        y += Saba::SesUi::SHIFT_Y
        shift = true
      end
    end
    x -= width / 2
    y += Saba::SesUi::BAR_OFFSET_Y
    enemyhpdisplay_background(x, y, width, height)
    fill = enemy.mhp > 0 ? width * enemy.hp / enemy.mhp : 0
    fill = Saba::SesUi::BAR_MIN_WIDTH if fill < Saba::SesUi::BAR_MIN_WIDTH
    self.bitmap.gradient_fill_rect(x, y, fill, height,
                                   hp_gauge_color1, hp_gauge_color2)
    enemyhpdisplay_text_in_bar(enemy, x, y, width, height)
    shift
  end

  #--------------------------------------------------------------------------
  # * Frame + background sized to the taller bar
  #--------------------------------------------------------------------------
  def enemyhpdisplay_background(x, y, width, height)
    if Saba::SesUi::USE_BACKGROUND_IMAGE
      image = Cache.system(Saba::SesUi::BACKGROUND_IMAGE_FILE) rescue nil
      if image
        ml = Saba::SesUi::MARGIN_LEFT
        mr = Saba::SesUi::MARGIN_RIGHT
        pad = 3                                   # frame around the bar
        bx = x - ml
        by = y - pad
        bh = height + pad * 2
        self.bitmap.stretch_blt(Rect.new(bx, by, ml, bh), image,
                                Rect.new(0, 0, ml, image.height))
        self.bitmap.stretch_blt(Rect.new(bx + ml, by, width, bh), image,
                                Rect.new(ml, 0, image.width - ml - mr, image.height))
        self.bitmap.stretch_blt(Rect.new(bx + ml + width, by, mr, bh), image,
                                Rect.new(image.width - mr, 0, mr, image.height))
        return
      end
    end
    self.bitmap.fill_rect(x - 1, y - 1, width + 2, height + 2,
                          Saba::SesUi::BAR_BORDER_COLOR)
    self.bitmap.fill_rect(x, y, width, height, Saba::SesUi::BAR_BG_COLOR)
  end

  #--------------------------------------------------------------------------
  # * Number that always fits inside the bar
  #--------------------------------------------------------------------------
  def enemyhpdisplay_text_in_bar(enemy, x, y, width, height)
    font = self.bitmap.font
    old = [font.size, font.color.dup, font.bold, font.outline]
    font.bold = false
    font.outline = true
    font.color = EnemyHPDisplay::COLOR
    room = width - 4
    text = nil
    EnemyHPDisplay.fallbacks.each do |fmt|
      t = EnemyHPDisplay.text(enemy.hp, enemy.mhp, fmt)
      size = EnemyHPDisplay::FONT_MAX
      font.size = size
      while self.bitmap.text_size(t).width > room && size > EnemyHPDisplay::FONT_MIN
        size -= 1
        font.size = size
      end
      if self.bitmap.text_size(t).width <= room
        text = t
        break
      end
    end
    if text
      # vertically centre the glyphs on the bar
      th = font.size + 4
      self.bitmap.draw_text(x + 2, y + (height - th) / 2, room, th, text, 1)
    end
    font.size, font.color, font.bold, font.outline = old
  end

  #--------------------------------------------------------------------------
  # * Show enemies the game hides the bar for (not bosses, not unkillables)
  #--------------------------------------------------------------------------
  alias enemyhpdisplay_define_note? define_note?
  def define_note?(item, name)
    if EnemyHPDisplay.opt(:ENABLED) && EnemyHPDisplay.opt(:SHOW_HIDDEN_ENEMIES) && item &&
       item.params[0] < EnemyHPDisplay::HIDDEN_MAX_HP_LIMIT &&
       item.note !~ /<Boss HP Meter>/ && !EnemyHPDisplay.boss_fight?
      return false
    end
    enemyhpdisplay_define_note?(item, name)
  end
end

#==============================================================================
# ** Big boss bar (script "MOG BOSS HP"): HP text drawn on the bar itself
#==============================================================================
class Game_Enemy < Game_Battler
  # Hide the game's picture-digit number so it isn't shown twice.
  alias enemyhpdisplay_boss_hp_number boss_hp_number
  def boss_hp_number
    return false if EnemyHPDisplay.opt(:ENABLED) && EnemyHPDisplay.opt(:SHOW_BOSS_NUMBERS)
    enemyhpdisplay_boss_hp_number
  end
end

class Boss_HP_Meter
  alias enemyhpdisplay_create_meter create_meter
  def create_meter
    enemyhpdisplay_create_meter
    enemyhpdisplay_create_text
  end

  def enemyhpdisplay_create_text
    return unless EnemyHPDisplay.opt(:ENABLED) && EnemyHPDisplay.opt(:SHOW_BOSS_NUMBERS)
    return if @ehp_text || @meter.nil?
    @ehp_w = @meter_cw
    @ehp_h = [@meter_ch, EnemyHPDisplay::BOSS_FONT_SIZE + 4].max
    @ehp_text = Sprite.new(@hp_vieport)
    @ehp_text.bitmap = Bitmap.new(@ehp_w, @ehp_h)
    @ehp_text.x = @meter.x
    @ehp_text.y = @meter.y + (@meter_ch - @ehp_h) / 2
    @ehp_text.z = @meter.z + 2
    @ehp_last = nil
    enemyhpdisplay_refresh_text
  end

  def enemyhpdisplay_refresh_text
    return unless @ehp_text
    hp  = $game_system.boss_hp_meter[4].to_i
    mhp = $game_system.boss_hp_meter[5].to_i
    hp = 0 if hp < 0
    return if @ehp_last == [hp, mhp]
    @ehp_last = [hp, mhp]
    b = @ehp_text.bitmap
    b.clear
    b.font.size = EnemyHPDisplay::BOSS_FONT_SIZE
    b.font.bold = false
    b.font.outline = true
    b.font.color = EnemyHPDisplay::BOSS_COLOR
    t = EnemyHPDisplay.text(hp, mhp, EnemyHPDisplay.opt(:BOSS_FORMAT))
    while b.text_size(t).width > @ehp_w - 4 && b.font.size > 10
      b.font.size -= 1
    end
    b.draw_text(0, 0, @ehp_w, @ehp_h, t, 1)
  end

  alias enemyhpdisplay_update update
  def update
    enemyhpdisplay_update
    return unless @ehp_text
    enemyhpdisplay_refresh_text
    if @meter
      @ehp_text.visible = @meter.visible
      @ehp_text.opacity = @meter.opacity
    end
  end

  alias enemyhpdisplay_dispose dispose
  def dispose
    enemyhpdisplay_dispose
    if @ehp_text
      @ehp_text.bitmap.dispose
      @ehp_text.dispose
      @ehp_text = nil
    end
  end
end

#==============================================================================
# ** Boss's action (ATB) gauge: keep it off the boss bar's name
#==============================================================================
if defined?(Sprite_Enemy_Gauge)
  class Sprite_Enemy_Gauge < Sprite_Base
    alias enemyhpdisplay_update_rect update_rect
    def update_rect(x, y, z)
      enemyhpdisplay_update_rect(x, y, z)
      return unless EnemyHPDisplay.opt(:ENABLED) && EnemyHPDisplay.opt(:LIFT_ABOVE_BOSS_BAR)
      return unless EnemyHPDisplay.boss?(@battler) && EnemyHPDisplay.boss_fight?
      top = ($game_system.boss_hp_meter[1] rescue nil) || MOG_BOSS_HP_METER::LAYOUT_POSITION[1]
      limit = top + MOG_BOSS_HP_METER::NAME_POSITION[1] + 2 - 6 - 3   # just above the name
      bottom = top + 24                                           # bottom of the boss bar
      # only move it if it actually sits on the name/bar (not hidden off-screen)
      self.y = limit if self.y > limit && self.y < bottom
    end
  end
end
