#==============================================================================
# ** Enemy HP Display for Cradle of Nightmare (RPG Maker VX Ace / RGSS3)
#------------------------------------------------------------------------------
#  Shows enemy HP numbers in battle.
#
#  - Regular enemies: "current / max" is drawn on the small HP bar under
#    each enemy (the game's own bar, script "敌人HP条").
#  - Bosses: the big boss meter at the bottom shows its HP number, using
#    the game's own number graphics (the game has them but hides them for
#    every boss).
#  - Enemies the game hides the HP bar for (statues, lamps, special enemies)
#    get their bar and number shown too, except the scripted, unkillable
#    ones with 999,999 HP.
#
#  Works on its own; it doesn't need the other scripts.
#
#  Install: insert a new slot directly ABOVE "Main" (the very last script).
#==============================================================================

module EnemyHPDisplay
  # Set to false to turn this script off.
  ENABLED = true

  # Number format under regular enemies:
  #   :current_max  ->  "1234/5000"
  #   :current      ->  "1234"
  #   :percent      ->  "25%"
  FORMAT = :current_max

  # Font size and color of the numbers.
  FONT_SIZE = 16
  COLOR     = Color.new(255, 255, 255)

  # Show the number on the big boss meter.
  SHOW_BOSS_NUMBERS = true

  # Bosses already get a number on the big meter, so don't repeat it under
  # their small bar.
  SKIP_SMALL_FOR_BOSSES = true

  # Show the bar + number for enemies the game hides it for.
  SHOW_HIDDEN_ENEMIES = true

  # ...except enemies with at least this much max HP (scripted / unkillable).
  HIDDEN_MAX_HP_LIMIT = 999999

  def self.text_for(enemy)
    case FORMAT
    when :current then enemy.hp.to_s
    when :percent then "#{enemy.mhp > 0 ? (enemy.hp * 100 / enemy.mhp) : 0}%"
    else "#{enemy.hp}/#{enemy.mhp}"
    end
  end
end

#==============================================================================
# ** Small bar under each enemy
#==============================================================================
class Sprite_EnemyStatus < Sprite_Base
  #--------------------------------------------------------------------------
  # * Draw the number centered on the bar, right after the bar is drawn
  #--------------------------------------------------------------------------
  alias enemyhpdisplay_draw_hp_mp_bar draw_hp_mp_bar
  def draw_hp_mp_bar(enemy_sprite, old_x, next_x, can_shift)
    shift = enemyhpdisplay_draw_hp_mp_bar(enemy_sprite, old_x, next_x, can_shift)
    enemyhpdisplay_draw_number(enemy_sprite, shift) if EnemyHPDisplay::ENABLED
    shift
  end

  def enemyhpdisplay_draw_number(enemy_sprite, shift)
    enemy = enemy_sprite.battler
    return unless enemy && Saba::SesUi::SHOW_HP_BAR
    if EnemyHPDisplay::SKIP_SMALL_FOR_BOSSES && EnemyHPDisplay::SHOW_BOSS_NUMBERS &&
       enemy.respond_to?(:boss_hp_meter) && enemy.boss_hp_meter
      return
    end
    bar_y = container_y(enemy_sprite) + Saba::SesUi::BAR_OFFSET_Y
    bar_y += Saba::SesUi::SHIFT_Y if shift
    h = EnemyHPDisplay::FONT_SIZE + 2
    y = bar_y + Saba::SesUi::BAR_HEIGHT / 2 - h / 2
    font = self.bitmap.font
    old = [font.size, font.color.dup, font.bold, font.outline]
    font.size = EnemyHPDisplay::FONT_SIZE
    font.color = EnemyHPDisplay::COLOR
    font.bold = false
    font.outline = true
    self.bitmap.draw_text(enemy_sprite.x - 60, y, 120, h,
                          EnemyHPDisplay.text_for(enemy), 1)
    font.size, font.color, font.bold, font.outline = old
  end
  #--------------------------------------------------------------------------
  # * Show enemies the game hides the bar for (not unkillable ones)
  #--------------------------------------------------------------------------
  alias enemyhpdisplay_define_note? define_note?
  def define_note?(item, name)
    if EnemyHPDisplay::ENABLED && EnemyHPDisplay::SHOW_HIDDEN_ENEMIES && item &&
       item.params[0] < EnemyHPDisplay::HIDDEN_MAX_HP_LIMIT
      return false
    end
    enemyhpdisplay_define_note?(item, name)
  end
end

#==============================================================================
# ** Big boss meter: turn its HP number on
#==============================================================================
class Game_Enemy < Game_Battler
  alias enemyhpdisplay_boss_hp_number boss_hp_number
  def boss_hp_number
    return true if EnemyHPDisplay::ENABLED && EnemyHPDisplay::SHOW_BOSS_NUMBERS
    enemyhpdisplay_boss_hp_number
  end
end