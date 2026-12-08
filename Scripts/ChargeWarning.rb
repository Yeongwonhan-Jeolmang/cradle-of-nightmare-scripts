#==============================================================================
# ** Charge Warning                            Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    When an enemy winds up a heavy attack (its action gauge turns gold),
#    a label pops up just above its gauge naming the windup and the attack
#    it's charging, so you know when to guard, parry or dodge:
#
#        Powerful Windup: Heavy Lunge
#
#    If the enemy is casting a spell (blue gauge), the spell is shown too.
#
#  HOW IT KNOWS
#    Enemies wind up with a skill that gives them a "windup" state, and
#    their next move is one of the attacks the game links to that state.
#    If the enemy has more than one, they're all listed ("A / B").
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module ChargeWarning
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED      = true  # false = this script does nothing
  SHOW_CASTING = true  # also show the spell an enemy is casting (blue gauge)
  FONT_SIZE    = 15    # label text size

  # Colours
  WINDUP_COLOR = Color.new(255, 214, 110)  # heavy attack windups
  CAST_COLOR   = Color.new(150, 200, 255)  # spells being cast

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Windup states and their names in the English patch.
  WINDUPS = {
    48 => "Powerful Windup",
    49 => "Normal Windup",
    85 => "Critical Windup",
    91 => "Opening Windup",
    93 => "Quick Attack Windup",
    68 => "Great Restrain Windup",
  }

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  @labels = {}

  # A readable English name for a skill. Most enemy skills only have a
  # Chinese name, but their battle message is in English ("uses Heavy
  # Lunge!", "extends its claws!"), so that is used instead.
  def self.skill_label(skill)
    return "" unless skill
    @labels[skill.id] ||= begin
      name = skill.name.to_s.gsub(/[【】|■=\[\]]/, "").strip
      if name !~ /\p{Han}/ && !name.empty?
        name
      else
        raw = skill.message1.to_s
        hl = raw[/\\C\[\d+\]([A-Z][^\\]*?)\\C\[0\]/, 1]     # highlighted attack name
        m = raw.gsub(/\\[A-Za-z]+\[\d+\]/, "").gsub(/\\[{}|.!<>^]/, "").strip
        m = m.sub(/\A'?s\s+/, "")
        label = if hl && !hl.strip.empty?
                  hl.strip
                elsif m =~ /\Auses\s+(.+?)[!.]*\z/i
                  $1.strip
                elsif !m.empty?
                  m.sub(/[!.]+\z/, "")
                else
                  "a heavy attack"
                end
        label.sub(/\A[a-z]/) { |c| c.upcase }
      end
    end
  end

  # The warning text for an enemy right now (nil = nothing to warn about).
  def self.text_for(enemy)
    return nil unless enemy && enemy.alive?
    if opt(:SHOW_CASTING) && enemy.respond_to?(:chanting?) && enemy.chanting? &&
       enemy.respond_to?(:chant_object) && enemy.chant_object
      return ["Casting: " + skill_label(enemy.chant_object), CAST_COLOR]
    end
    WINDUPS.each do |state_id, windup|
      next unless enemy.state?(state_id)
      skills = enemy.enemy.actions.select { |a|
        a.condition_type == 4 && a.condition_param1 == state_id
      }.map { |a| $data_skills[a.skill_id] }.compact
      # If it has already picked its move, show exactly that one.
      act = enemy.current_action && enemy.current_action.item rescue nil
      skills = [act] if act && skills.include?(act)
      names = skills.map { |s| skill_label(s) }.uniq
      text = names.empty? ? windup :
             "#{windup}: #{names.first(2).join(' / ')}#{names.size > 2 ? " +#{names.size - 2}" : ''}"
      return [text, WINDUP_COLOR]
    end
    nil
  end
end

#==============================================================================
# ** Sprite_ChargeWarning - one label per enemy
#==============================================================================
class Sprite_ChargeWarning < Sprite
  def initialize(viewport, enemy_sprite)
    super(viewport)
    @enemy_sprite = enemy_sprite
    self.bitmap = Bitmap.new(300, ChargeWarning::FONT_SIZE + 8)
    self.ox = 150
    self.z = 250
    @key = nil
  end

  def dispose
    bitmap.dispose if bitmap
    super
  end

  def update
    super
    info = ChargeWarning.opt(:ENABLED) ? ChargeWarning.text_for(@enemy_sprite.battler) : nil
    self.visible = !!info
    return unless info
    redraw(info) if info != @key
    place
  end

  def redraw(info)
    @key = info
    text, color = info
    b = bitmap
    b.clear
    b.font.size = ChargeWarning::FONT_SIZE
    b.font.bold = false
    b.font.outline = true
    b.font.out_color = Color.new(0, 0, 0, 230)
    w = [b.text_size(text).width + 12, b.width].min
    b.fill_rect((b.width - w) / 2, 0, w, b.height, Color.new(0, 0, 0, 160))
    b.font.color = color
    b.draw_text(0, 0, b.width, b.height, text, 1)
  end

  # Just above the enemy's action gauge (or above its feet if it has none)
  def place
    es = @enemy_sprite
    gy = nil
    set = es.instance_variable_get(:@gauge_sprite)
    if set
      g = set.instance_variable_get(:@sprites)
      g = g && g[3]
      gy = g.y if g && g.y.between?(0, Graphics.height)
    end
    self.x = es.x
    self.y = (gy || es.y) - bitmap.height - 2
    self.y = 0 if y < 0
  end
end

#==============================================================================
# ** Spriteset_Battle - create / update / dispose the labels
#==============================================================================
class Spriteset_Battle
  alias chargewarning_update update
  def update
    chargewarning_update
    chargewarning_update_labels
  end

  def chargewarning_update_labels
    return unless @enemy_sprites
    @chargewarning ||= {}
    @enemy_sprites.each do |s|
      next unless s.battler
      @chargewarning[s] ||= Sprite_ChargeWarning.new(@viewport2 || @viewport1, s)
      @chargewarning[s].update
    end
  end

  alias chargewarning_dispose dispose
  def dispose
    (@chargewarning || {}).values.each(&:dispose)
    @chargewarning = nil
    chargewarning_dispose
  end
end
