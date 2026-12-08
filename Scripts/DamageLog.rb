#==============================================================================
# ** Damage Log                                Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    A small panel in battle listing the last few hits on enemies:
#
#       1,234  Heavy Slash → Corpse Collector      Blunt 115% WEAK
#      ★2,468  Heavy Slash → Corpse Collector      Blunt 115% WEAK  (★ = crit)
#         456  Attack → Mobile Execution Device    Severance 45% resist
#          —   Fire Bolt → Moth                    MISS
#
#    Each line shows the damage done, the skill and the target, and the
#    damage type with how the enemy's weakness or resistance changed it,
#    using the exact multiplier the game applied to that hit. (Flat
#    physical/magic reduction is shown by Enemy Weakness Display.)
#
#    Optionally it also lists hits you take (SHOW_HITS_TAKEN).
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module DamageLog
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED         = true   # false = this script does nothing
  SHOW_HITS_TAKEN = false  # also list hits the party takes
  LINES           = 6      # how many hits to keep on screen
  FONT_SIZE       = 14     # text size
  WIDTH           = 380    # panel width in pixels

  # Colours
  WEAK_COLOR   = Color.new(255, 140, 120)
  RESIST_COLOR = Color.new(150, 190, 255)
  IMMUNE_COLOR = Color.new(190, 190, 190)
  CRIT_COLOR   = Color.new(255, 214, 110)
  TAKEN_COLOR  = Color.new(255, 170, 170)  # hits you take

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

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

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  @entries = []
  @version = 0
  class << self; attr_reader :entries, :version; end

  def self.clear
    @entries = []
    @version += 1
  end

  def self.skill_label(item, user)
    return "Attack" if item.is_a?(RPG::Skill) && user.respond_to?(:attack_skill_id) && item.id == user.attack_skill_id
    if defined?(ChargeWarning)
      ChargeWarning.skill_label(item)
    else
      n = item.name.to_s.gsub(/[【】|■=\[\]]/, "").strip
      n.empty? ? "Skill" : n
    end
  end

  def self.element_label(user, item)
    id = item.damage.element_id
    if id < 0
      names = user.atk_elements.map { |e| ELEMENTS[e] }.compact.uniq
      names.empty? ? "Physical" : names.first(2).join("/")
    else
      ELEMENTS[id] || "—"
    end
  end

  # Called after every hit.
  def self.record(user, target, item, result, rate)
    return unless opt(:ENABLED) && $game_party.in_battle
    return unless user && item && result && result.used
    taken = target.actor?
    return if taken && !opt(:SHOW_HITS_TAKEN)
    return if item.damage.none? && result.hit?
    e = {}
    e[:taken]  = taken
    n = target.name.to_s
    e[:who]    = n.size > 16 ? n[0, 15] + "…" : n
    e[:skill]  = skill_label(item, user)
    if !result.hit?
      e[:miss] = result.evaded ? "EVADED" : "MISS"
    else
      e[:dmg]  = result.hp_damage
      e[:crit] = result.critical
      e[:elem] = element_label(user, item)
      e[:rate] = rate
      if !taken
        r = item.physical? ? target.pdr : (item.magical? ? target.mdr : 1.0)
        e[:flat] = (item.physical? ? "phys " : "magic ") + "#{(r * 100).round}%" if (r - 1.0).abs > 0.001
      end
    end
    @entries.unshift(e)
    @entries.pop while @entries.size > opt(:LINES)
    @version += 1
  end
end

#==============================================================================
# ** Capture the element multiplier the game actually used for the hit
#==============================================================================
class Game_Battler < Game_BattlerBase
  alias damagelog_item_element_rate item_element_rate
  def item_element_rate(user, item)
    r = damagelog_item_element_rate(user, item)
    @damagelog_rate = r
    r
  end

  alias damagelog_item_apply item_apply
  def item_apply(user, item)
    @damagelog_rate = nil
    damagelog_item_apply(user, item)
    DamageLog.record(user, self, item, @result, @damagelog_rate) rescue nil
  end
end

#==============================================================================
# ** Window_DamageLog
#==============================================================================
class Window_DamageLog < Window_Base
  def initialize
    h = DamageLog::LINES * (DamageLog::FONT_SIZE + 4) + standard_padding * 2
    super(Graphics.width - DamageLog::WIDTH, 0, DamageLog::WIDTH, h)
    self.opacity = 0
    self.back_opacity = 0
    self.z = 240
    @version = -1
    refresh
  end

  def line_height
    DamageLog::FONT_SIZE + 4
  end

  def update
    super
    self.visible = DamageLog.opt(:ENABLED) && !DamageLog.entries.empty?
    refresh if @version != DamageLog.version
  end

  def refresh
    @version = DamageLog.version
    contents.clear
    contents.font.size = DamageLog::FONT_SIZE
    list = DamageLog.entries
    # dark backing behind the used lines only
    unless list.empty?
      contents.fill_rect(0, 0, contents.width, list.size * line_height, Color.new(0, 0, 0, 140))
    end
    list.each_with_index { |e, i| draw_entry(e, i * line_height, 1.0 - i * 0.1) }
  end

  def draw_entry(e, y, fade)
    a = (255 * [fade, 0.45].max).to_i
    w = contents.width
    num_w = 60
    # damage number
    if e[:miss]
      c = DamageLog::IMMUNE_COLOR.dup
      txt = "—"
    else
      c = (e[:crit] ? DamageLog::CRIT_COLOR : normal_color).dup
      txt = e[:dmg] < 0 ? "+#{-e[:dmg]}" : e[:dmg].to_s.reverse.scan(/\d{1,3}/).join(",").reverse
      txt = "★" + txt if e[:crit]
    end
    c.alpha = a
    contents.font.color = c
    draw_text(0, y, num_w, line_height, txt, 2)
    # skill → target
    left = e[:taken] ? "#{e[:skill]} hits #{e[:who]}" : "#{e[:skill]} → #{e[:who]}"
    c = (e[:taken] ? DamageLog::TAKEN_COLOR : normal_color).dup
    c.alpha = a
    contents.font.color = c
    # effectiveness on the right
    tag, tc = effect_tag(e)
    tw = text_size(tag).width
    draw_text(num_w + 8, y, w - num_w - 14 - tw, line_height, left)
    tc = tc.dup
    tc.alpha = a
    contents.font.color = tc
    draw_text(0, y, w - 4, line_height, tag, 2)
  end

  def effect_tag(e)
    return [e[:miss], DamageLog::IMMUNE_COLOR] if e[:miss]
    r = e[:rate]
    flat = ""
    return ["#{e[:elem]}#{flat}", normal_color] if r.nil? || (r - 1.0).abs < 0.001
    pct = "#{(r * 100).round}%"
    return ["#{e[:elem]} IMMUNE#{flat}", DamageLog::IMMUNE_COLOR] if r <= 0
    return ["#{e[:elem]} #{pct} WEAK#{flat}", DamageLog::WEAK_COLOR] if r > 1
    ["#{e[:elem]} #{pct} resist#{flat}", DamageLog::RESIST_COLOR]
  end
end

#==============================================================================
# ** Scene_Battle - create the panel, clear it per battle
#==============================================================================
class Scene_Battle < Scene_Base
  alias damagelog_create_all_windows create_all_windows
  def create_all_windows
    DamageLog.clear
    damagelog_create_all_windows
    @damagelog_window = Window_DamageLog.new
  end
end
