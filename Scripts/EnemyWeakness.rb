#==============================================================================
# ** Enemy Weakness Display                    Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    While you pick a target in battle, a panel at the top of the screen
#    shows what that enemy is weak to and what it resists, straight from
#    the game's data (including any buffs or states it has right now):
#
#      Weak to   damage types it takes extra damage from
#      Resists   damage types it takes reduced damage from
#      Immune    damage types that do nothing
#      Absorbs   damage types that heal it
#      Damage    overall physical / magic damage it takes, if not 100%
#      Status    statuses it's immune to / resists / is vulnerable to
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module EnemyWeakness
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED   = true  # false = this script does nothing
  FONT_SIZE = 16    # text size in the panel

  # Colours
  WEAK_COLOR   = Color.new(255, 140, 120)
  RESIST_COLOR = Color.new(150, 190, 255)
  IMMUNE_COLOR = Color.new(200, 200, 200)
  ABSORB_COLOR = Color.new(140, 230, 150)

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # English names for the game's damage types (element IDs).
  ELEMENTS = {
     1 => "Physical",     2 => "Pure Magic",    3 => "Fire",
     4 => "Light",        5 => "Water",         6 => "Cold",
     7 => "Lifeflow",     8 => "Wind",          9 => "Lightning",
    10 => "Dark",        11 => "Beast-slaying", 12 => "Pest-slaying",
    13 => "Man-slaying", 14 => "Blunt",        16 => "Bloodstain",
    17 => "Ranged",      18 => "Toxin",        19 => "Phantom Flower",
    20 => "Explosive",   21 => "Opening",      22 => "Finisher",
    23 => "Death Terror",27 => "Projectile",   28 => "Severance",
    29 => "Whip",
  }

  # Statuses worth showing, with the names the English patch uses.
  STATES = {
     1 => "Instant Death",   37 => "Stagger",        42 => "Stagger+",
   163 => "Beast Opening",  166 => "Opening",         8 => "Stun",
    94 => "Awed",            27 => "Hemorrhage",     28 => "Bleed",
     2 => "Poison",          33 => "Scourge",         6 => "Drowsy/Sleep",
   820 => "Drowsy+",          3 => "Blindness",      32 => "Fear",
    89 => "Numb",            90 => "Numbness build-up", 30 => "Torment",
    54 => "Burn",            56 => "Blazing",        57 => "Blaze",
    55 => "Chill",           69 => "Freeze",          5 => "Confusion",
   100 => "Crippled Legs",  173 => "Whip Binding",  202 => "Lacerated",
   647 => "Internal Wounds",244 => "Damp",            4 => "Sluggish",
    95 => "Hallucination",   36 => "Medicinal Blockage",
    88 => "Guard Break",    228 => "Execution",
  }

  def self.pct(rate)
    "#{(rate * 100).round}%"
  end

  # Rows of [label, color, [items]] for an enemy.
  def self.rows(enemy)
    weak, resist, immune, absorb = [], [], [], []
    ELEMENTS.each do |id, name|
      r = enemy.element_rate(id)
      next if (r - 1.0).abs < 0.001
      if r < 0         then absorb << "#{name} #{pct(-r)}"
      elsif r == 0     then immune << name
      elsif r < 1.0    then resist << "#{name} #{pct(r)}"
      else                  weak   << "#{name} #{pct(r)}"
      end
    end
    s_immune, s_resist, s_weak = [], [], []
    STATES.each do |id, name|
      next unless $data_states[id]
      if enemy.state_resist?(id)
        s_immune << name
        next
      end
      r = enemy.state_rate(id)
      next if (r - 1.0).abs < 0.001
      if r <= 0        then s_immune << name
      elsif r < 1.0    then s_resist << "#{name} #{pct(r)}"
      else                  s_weak   << "#{name} #{pct(r)}"
      end
    end
    dmg = []
    dmg << "Physical #{pct(enemy.pdr)}" if (enemy.pdr - 1.0).abs > 0.001
    dmg << "Magic #{pct(enemy.mdr)}"    if (enemy.mdr - 1.0).abs > 0.001
    out = []
    out << ["Weak to",       WEAK_COLOR,   weak]     unless weak.empty?
    out << ["Resists",       RESIST_COLOR, resist]   unless resist.empty?
    out << ["Immune",        IMMUNE_COLOR, immune]   unless immune.empty?
    out << ["Absorbs",       ABSORB_COLOR, absorb]   unless absorb.empty?
    out << ["Damage taken",  RESIST_COLOR, dmg]      unless dmg.empty?
    out << ["Status weak",   WEAK_COLOR,   s_weak]   unless s_weak.empty?
    out << ["Status resist", RESIST_COLOR, s_resist] unless s_resist.empty?
    out << ["Status immune", IMMUNE_COLOR, s_immune] unless s_immune.empty?
    out
  end
end

#==============================================================================
# ** Window_EnemyWeakness
#==============================================================================
class Window_EnemyWeakness < Window_Base
  LABEL_W = 124

  def initialize
    super(0, 0, Graphics.width, fitting_height(2))
    self.z = 250
    self.back_opacity = 230
    self.openness = 0
    @enemy = nil
    @key = nil
  end

  def line_height
    EnemyWeakness::FONT_SIZE + 4
  end

  def show_enemy(enemy)
    key = enemy ? [enemy, enemy.states.map(&:id), enemy.instance_variable_get(:@buffs).to_a] : nil
    return if key == @key
    @key = key
    @enemy = enemy
    return close unless enemy
    layout
    open
  end

  # Word-wrap every row, size the window, then draw.
  def layout
    contents.font.size = EnemyWeakness::FONT_SIZE
    width = Graphics.width - standard_padding * 2
    lines = []
    EnemyWeakness.rows(@enemy).each do |label, color, items|
      cur = []
      items.each do |it|
        test = (cur + [it]).join(", ")
        if !cur.empty? && text_size(test).width > width - LABEL_W
          lines << [lines.last && lines.last[3] == label ? "" : label, color, cur.join(", ") + ",", label]
          cur = [it]
        else
          cur << it
        end
      end
      lines << [lines.last && lines.last[3] == label ? "" : label, color, cur.join(", "), label]
    end
    lines << ["", normal_color, "No special weaknesses or resistances.", nil] if lines.empty?
    self.height = fitting_height(lines.size + 1)
    create_contents
    contents.font.size = EnemyWeakness::FONT_SIZE
    change_color(system_color)
    draw_text(0, 0, contents.width, line_height, @enemy.name)
    lines.each_with_index do |(label, color, text, _), i|
      y = (i + 1) * line_height
      change_color(color)
      draw_text(0, y, LABEL_W, line_height, label)
      change_color(normal_color)
      draw_text(LABEL_W, y, contents.width - LABEL_W, line_height, text)
    end
  end
end

#==============================================================================
# ** Scene_Battle: show the panel while an enemy is being targeted
#==============================================================================
class Scene_Battle < Scene_Base
  alias enemyweakness_create_all_windows create_all_windows
  def create_all_windows
    enemyweakness_create_all_windows
    @enemyweakness_window = Window_EnemyWeakness.new
  end

  alias enemyweakness_update_basic update_basic
  def update_basic
    enemyweakness_update_basic
    enemyweakness_refresh
  end

  def enemyweakness_refresh
    return unless @enemyweakness_window
    targeting = EnemyWeakness.opt(:ENABLED) && @enemy_window &&
                @enemy_window.active && @enemy_window.visible
    @enemyweakness_window.show_enemy(targeting ? @enemy_window.enemy : nil)
  end
end
