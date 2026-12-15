#==============================================================================
# ** Charge Warning                            Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    When an enemy winds up a heavy attack (its action gauge turns gold),
#    a label pops up just above its gauge naming the windup and the attack
#    it's charging, so you know when to guard, parry or dodge. It's drawn
#    on top of the battle screen and moves out of the way of other labels,
#    the boss HP bar and open menus:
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
  LAYER_Z      = 150   # drawn above the battle screen and its menus (100), below message boxes (200)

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
  # The label for an enemy right now, or nil. Called every frame for every
  # enemy, so each answer is kept and the same one handed back each time
  # (no new strings or lists while a windup is on screen).
  @texts = {}

  def self.text_for(enemy)
    return nil unless enemy && enemy.alive?
    if opt(:SHOW_CASTING) && enemy.respond_to?(:chanting?) && enemy.chanting? &&
       enemy.respond_to?(:chant_object) && enemy.chant_object
      sk = enemy.chant_object
      return @texts[[:cast, sk.id]] ||= ["Casting: " + skill_label(sk), CAST_COLOR]
    end
    WINDUPS.each do |state_id, windup|
      next unless enemy.state?(state_id)
      act = enemy.current_action && enemy.current_action.item rescue nil
      key = [enemy.enemy_id, state_id, act ? act.id : 0]
      return @texts[key] ||= windup_text(enemy, state_id, windup, act)
    end
    nil
  end

  def self.windup_text(enemy, state_id, windup, act)
    skills = enemy.enemy.actions.select { |a|
      a.condition_type == 4 && a.condition_param1 == state_id
    }.map { |a| $data_skills[a.skill_id] }.compact
    # If it has already picked its move, show exactly that one.
    skills = [act] if act && skills.include?(act)
    names = skills.map { |s| skill_label(s) }.uniq
    text = names.empty? ? windup :
           "#{windup}: #{names.first(2).join(' / ')}#{names.size > 2 ? " +#{names.size - 2}" : ''}"
    [text, WINDUP_COLOR]
  end
end

#==============================================================================
# ** Sprite_ChargeWarning - one label per enemy
#==============================================================================
class Sprite_ChargeWarning < Sprite
  attr_reader :want_x, :want_y

  def initialize(viewport, enemy_sprite)
    super(viewport)
    @enemy_sprite = enemy_sprite
    self.bitmap = Bitmap.new(32, ChargeWarning::FONT_SIZE + 8)
    self.z = 10
    @key = nil
    @want_x = @want_y = 0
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
    h = ChargeWarning::FONT_SIZE + 8
    probe = Bitmap.new(1, 1)
    probe.font.size = ChargeWarning::FONT_SIZE
    w = [[probe.text_size(text).width + 14, 32].max, Graphics.width - 8].min
    probe.dispose
    if bitmap.width != w || bitmap.height != h
      bitmap.dispose
      self.bitmap = Bitmap.new(w, h)
    end
    b = bitmap
    b.clear
    b.font.size = ChargeWarning::FONT_SIZE
    b.font.bold = false
    b.font.outline = true
    b.font.out_color = Color.new(0, 0, 0, 230)
    b.fill_rect(0, 0, w, h, Color.new(0, 0, 0, 170))
    b.fill_rect(0, 0, w, 1, color)
    b.fill_rect(0, h - 1, w, 1, color)
    b.font.color = color
    b.draw_text(0, 0, w, h, text, 1)
  end

  # Where it would like to be: centred just above the enemy's action gauge
  # (or above its feet if it has none), kept on screen. The spriteset then
  # moves it out of the way of other labels, the boss HP bar and windows.
  def place
    es = @enemy_sprite
    gy = nil
    set = es.instance_variable_get(:@gauge_sprite)
    if set
      g = set.instance_variable_get(:@sprites)
      g = g && g[3]
      gy = g.y if g && g.y.between?(0, Graphics.height)
    end
    w, h = bitmap.width, bitmap.height
    @want_x = [[es.x - w / 2, 4].max, Graphics.width - w - 4].min
    @want_y = [[(gy || es.y) - h - 2, 0].max, Graphics.height - h].min
    self.x, self.y = @want_x, @want_y
  end
end

#==============================================================================
# ** Spriteset_Battle - create / update / dispose the labels
#    The labels get their own layer above the battle screen (enemies, gauges,
#    HP bars, animations, the status and log windows) and below message
#    boxes, and are moved so they don't sit on each other, the boss HP bar
#    or an open menu window.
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
    unless @chargewarning_viewport
      @chargewarning_viewport = Viewport.new(0, 0, Graphics.width, Graphics.height)
      @chargewarning_viewport.z = ChargeWarning::LAYER_Z
    end
    @enemy_sprites.each do |s|
      next unless s.battler
      @chargewarning[s] ||= Sprite_ChargeWarning.new(@chargewarning_viewport, s)
      @chargewarning[s].update
    end
    shown = @chargewarning.values.select { |l| l.visible }
    chargewarning_arrange(shown) unless shown.empty?
    @chargewarning_viewport.update
  end

  # Push labels up (or, at the top of the screen, down) until they're clear.
  def chargewarning_arrange(labels)
    blocked = chargewarning_obstacles
    placed = []
    labels.sort_by { |l| [l.want_y, l.want_x] }.each do |l|
      w, h = l.bitmap.width, l.bitmap.height
      x, y = l.want_x, l.want_y
      down = false
      20.times do
        hit = (blocked + placed).find { |r| x < r[0] + r[2] && r[0] < x + w && y < r[1] + r[3] && r[1] < y + h }
        break unless hit
        if !down && hit[1] - h - 2 >= 0
          y = hit[1] - h - 2
        else
          down = true
          y = hit[1] + hit[3] + 2
        end
      end
      y = [[y, 0].max, Graphics.height - h].min
      l.x, l.y = x, y
      placed << [x, y, w, h]
    end
  end

  # Screen rectangles to keep clear: the boss HP bar and any open window
  # (menus, help, status, the Damage Log and Enemy Weakness panels). The
  # battle log and message boxes are left out: message boxes are drawn
  # above the labels anyway.
  def chargewarning_obstacles
    rects = []
    bhp = @boss_hp_meter
    layout = bhp && bhp.instance_variable_get(:@layout)
    if layout && !layout.disposed? && layout.visible && layout.bitmap && layout.opacity > 0
      vx = layout.viewport ? layout.viewport.rect.x : 0
      vy = layout.viewport ? layout.viewport.rect.y : 0
      rects << [vx + layout.x, vy + layout.y - 26, layout.bitmap.width, layout.bitmap.height + 26]
    end
    scene = SceneManager.scene
    if scene
      scene.instance_variables.each do |iv|
        w = scene.instance_variable_get(iv)
        next unless w.is_a?(Window) && !w.disposed? && w.visible && w.openness == 255
        next if w.is_a?(Window_BattleLog) || w.is_a?(Window_Message)
        next if w.opacity == 0 && !(w.contents && w.contents_opacity > 0)   # an empty, frameless window
        vp = w.viewport
        ox = vp ? vp.rect.x - vp.ox : 0
        oy = vp ? vp.rect.y - vp.oy : 0
        rects << [w.x + ox, w.y + oy, w.width, w.height]
      end
    end
    rects
  end

  alias chargewarning_dispose dispose
  def dispose
    (@chargewarning || {}).values.each(&:dispose)
    @chargewarning = nil
    @chargewarning_viewport.dispose if @chargewarning_viewport
    @chargewarning_viewport = nil
    chargewarning_dispose
  end
end
