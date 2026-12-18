#==============================================================================
# ** Turn Order                                Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    In battle, a small panel on the left shows who acts next, worked out
#    from everyone's action gauge and speed, and how long each status
#    effect and buff has left:
#
#        Next
#          Valeria             now
#          Mobile Executioner  0.8s
#          Valeria             2.1s
#          Mobile Executioner  2.4s  casting
#        Effects
#          Valeria: Burn 3t, ATK +15% 2t
#          Mobile Executioner: Stagger 2t
#
#    "3t" is turns left. The times count gauge time: the time that
#    passes while nobody is acting. Enemies with the same name get
#    letters (Maniac A, Maniac B).
#
#  HOW IT KNOWS
#    Each fighter's gauge fills by (AGI + 30) every frame, changed by
#    their gear and statuses, and they act when it reaches 4300. Someone
#    casting a spell fills their casting gauge instead. After acting, the
#    gauge starts again from zero. The order is those times sorted.
#    Status names are the game's own English ones (as "Observe" shows).
#
#  STAYING OUT OF THE WAY
#    The panel stays clear of the Attack/Skill/Item menu, hides while a
#    skill or item list or a message is open, and ends above the party's
#    status bar (the list is shortened to fit).
#    It never covers an enemy or the boss HP bar: it goes to whichever side
#    of the enemies has room, narrower if it has to, and moves when an
#    enemy dies or appears. Where the only room is the battle menu's spot,
#    it hides while the menu is open; where enemies leave no room at all
#    (a few big bosses and crowded fights), it stays hidden until they do.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module TurnOrder
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED      = true  # false = this script does nothing
  SHOW_ORDER   = true  # the "Next" list
  SHOW_EFFECTS = true  # status effects and buffs with time left
  ORDER_COUNT  = 6     # how many upcoming actions to list
  MAX_EFFECT_LINES = 8 # effects list is cut after this many lines

  PANEL_X      = 0     # where the panel sits (below the battle messages);
                       # it moves right of the battle menu while that's open
  PANEL_Y      = 148
  PANEL_WIDTH  = 250
  MIN_WIDTH    = 130   # narrowest it gets beside the enemies; with less room it hides
  FONT_SIZE    = 15
  REFRESH_EVERY = 10   # frames between updates (the panel only redraws when its text changed)

  # Colours
  ALLY_COLOR    = Color.new(150, 230, 150)
  ENEMY_COLOR   = Color.new(255, 170, 150)
  CAST_COLOR    = Color.new(150, 200, 255)
  HEADER_COLOR  = Color.new(200, 200, 200, 200)
  BACK_COLOR    = Color.new(0, 0, 0, 140)

  #============================================================================
  # END OF SETTINGS
  #============================================================================

  PARAMS = ["Max HP", "Max MP", "ATK", "DEF", "MAT", "MDF", "AGI", "LUK"]
  ENEMY_GAP = 8        # space kept between the panel and an enemy
  BOSS_BAR = [374, 30, 19]   # boss HP bar: width, room above it (name), height

  # The visible part of a picture (alpha over 40), worked out once per
  # picture: [left, top, right, bottom] inside rect, or nil if all clear.
  # Scans in from each edge and stops at the first visible pixel.
  def self.visible_box(bm, r)
    @boxes ||= {}
    key = [bm.object_id, bm.width, bm.height, r.x, r.y, r.width, r.height]
    return @boxes[key] if @boxes.key?(key)
    @boxes.clear if @boxes.size > 256
    seen = lambda do |x0, y0, x1, y1, step|
      (y0...y1).step(step) { |y| (x0...x1).step(step) { |x| return true if bm.get_pixel(x, y).alpha > 40 } }
      false
    end
    x0, y0, x1, y1 = r.x, r.y, r.x + r.width, r.y + r.height
    l = x0; l += 2 while l < x1 && !seen.call(l, y0, l + 1, y1, 3)
    return @boxes[key] = nil if l >= x1
    rt = x1; rt -= 2 while rt > l && !seen.call(rt - 1, y0, rt, y1, 3)
    t = y0; t += 2 while t < y1 && !seen.call(l, t, rt, t + 1, 3)
    b = y1; b -= 2 while b > t && !seen.call(l, b - 1, rt, b, 3)
    @boxes[key] = [l - r.x, t - r.y, rt - r.x, b - r.y]
  end

  # Where an enemy is on screen: [left, top, right, bottom], or nil.
  def self.enemy_rect(sp)
    bm = sp.bitmap
    return nil if !bm || bm.disposed? || !sp.visible || sp.opacity == 0
    r = sp.src_rect
    r = bm.rect if r.width <= 0 || r.height <= 0
    box = visible_box(bm, r)
    return nil unless box
    box = [r.width - box[2], box[1], r.width - box[0], box[3]] if sp.mirror
    zx, zy = sp.zoom_x, sp.zoom_y
    vx = sp.viewport ? sp.viewport.rect.x - sp.viewport.ox : 0
    vy = sp.viewport ? sp.viewport.rect.y - sp.viewport.oy : 0
    x0 = sp.x + vx - sp.ox * zx
    y0 = sp.y + vy - sp.oy * zy
    # out to a grid of 8, so breathing and shaking don't move the panel
    [((x0 + box[0] * zx) / 8).floor * 8, ((y0 + box[1] * zy) / 8).floor * 8,
     ((x0 + box[2] * zx) / 8).ceil * 8, ((y0 + box[3] * zy) / 8).ceil * 8]
  end

  # The boss HP bar (and the name above it) while it's showing.
  def self.boss_bar_rect
    m = $game_system.boss_hp_meter rescue nil
    return nil unless m && m[2]
    [m[0], m[1] - BOSS_BAR[1], m[0] + BOSS_BAR[0], m[1] + BOSS_BAR[2]]
  end

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # Needs the game's gauge battle system.
  def self.available?
    defined?(ATB) && ATB.const_defined?(:MAX_AP) && Game_Battler.method_defined?(:ap_gain_point)
  end

  def self.battlers
    ($game_party.battle_members + $game_troop.members).select { |b| b.alive? && b.exist? }
  end

  #--------------------------------------------------------------------------
  # * Gauge speed per frame when not casting (the game's own formula,
  #   with the casting parts left out)
  #--------------------------------------------------------------------------
  def self.normal_rate(b)
    r = b.agi + b.gain_plus_agi_ap
    r *= b.gain_rate_agi_ap
    r = ATB::GAUGE_GAIN_MIN if r < ATB::GAUGE_GAIN_MIN
    r += ATB::FRAME_AP_GAIN
    r * b.frame_rate_all * b.frame_rate_ap
  rescue
    nil
  end

  #--------------------------------------------------------------------------
  # * The next actions: [[frames from now, battler, casting?], ...]
  #--------------------------------------------------------------------------
  def self.order(count = opt(:ORDER_COUNT))
    events = []
    battlers.each do |b|
      now = b.ap_gain_point rescue nil
      period_rate = normal_rate(b)
      next unless now && now > 0 && period_rate && period_rate > 0
      casting = b.chanting?
      if casting
        left = b.instance_variable_get(:@max_chant_count).to_f - b.instance_variable_get(:@chant_count).to_f
      else
        left = ATB::MAX_AP - b.ap.to_f
      end
      t = [left / now, 0].max
      period = ATB::MAX_AP / period_rate
      count.times do |k|
        events << [t + k * period, b, k == 0 && casting]
      end
    end
    events.sort_by { |t, b, c| [t, b.actor? ? 0 : 1, b.index] }.first(count)
  end

  #--------------------------------------------------------------------------
  # * Status effects with time left, per battler
  #--------------------------------------------------------------------------
  def self.cjk?(s)
    s.to_s =~ /\p{Han}/
  end

  def self.state_name(id)
    @names ||= {}
    return @names[id] if @names.key?(id)
    st = $data_states[id]
    g = defined?(StateHelp) && StateHelp::States[id] ? StateHelp::States[id].to_s : ""
    n = g[/\A\s*<([^>]*)>/, 1].to_s.strip
    n = st.name.to_s.strip if (n.empty? || n == "X") && st
    @names[id] = (n.empty? || n == "X" || cjk?(n)) ? nil : n
  end

  def self.time_left(b, st)
    turns = b.instance_variable_get(:@state_turns)
    t = turns && turns[st.id]
    case st.auto_removal_timing
    when 0 then nil
    when 3
      frames = b.instance_variable_get(:@state_frames)
      f = frames && frames[st.id] ? frames[st.id] : st.turn_frame
      left = ([t.to_i, 1].max - 1) * st.turn_frame + f
      "#{(left / 60.0).ceil}s"
    else
      t ? "#{t.to_i}t" : nil
    end
  end

  # Display names; enemies sharing a name get letters (Maniac A, Maniac B)
  # unless the game already told them apart.
  def self.names
    h = {}
    groups = Hash.new { |g, k| g[k] = [] }
    battlers.each { |b| h[b] = b.name; groups[b.name] << b unless b.actor? }
    groups.each do |n, list|
      next if list.size < 2
      list.sort_by(&:index).each_with_index { |b, i| h[b] = "#{n} #{(65 + i).chr}" }
    end
    h
  end

  def self.effects(b)
    list = []
    b.states.each do |st|
      next if st.icon_index == 0
      n = state_name(st.id)
      next unless n
      tl = time_left(b, st)
      list << (tl ? "#{n} #{tl}" : n)
    end
    buffs = b.instance_variable_get(:@buffs) || []
    bt = b.instance_variable_get(:@buff_turns) || {}
    buffs.each_with_index do |lv, i|
      next if lv.to_i == 0
      s = "#{PARAMS[i]} #{lv > 0 ? '+' : '−'}#{lv.abs * 15}%"
      s += " #{bt[i]}t" if bt[i].to_i > 0
      list << s
    end
    list
  end
end

#==============================================================================
# ** Window_TurnOrder
#==============================================================================
class Window_TurnOrder < Window_Base
  # bottom: where the panel must end (the top of the status bar).
  # dodge:  windows to stay right of while they're open (the battle menu).
  # cover:  windows that hide the panel while they're open (skill/item lists).
  # enemies: returns the enemy sprites, to stay clear of them.
  def initialize(bottom = Graphics.height, dodge = [], cover = [], enemies = nil)
    @bottom = bottom
    @enemy_sprites = enemies
    super(TurnOrder::PANEL_X, TurnOrder::PANEL_Y, TurnOrder::PANEL_WIDTH, [bottom - TurnOrder::PANEL_Y, 64].max)
    self.opacity = 0
    self.back_opacity = 0
    self.z = 240
    @dodge = dodge.compact
    @cover = cover.compact
    @wait = 0
    @rows = nil
    # Hidden and blank until the first update: the battle's opening frame is
    # shown before any update runs, and the mod may be switched off.
    self.visible = false
  end

  def line_height
    TurnOrder::FONT_SIZE + 3
  end

  def update
    super
    show = TurnOrder.opt(:ENABLED) && TurnOrder.available? && !$game_message.visible && !covered?
    show &&= place
    unless show
      self.visible = false
      @wait = 0          # up to date again before it's next shown
      return
    end
    @wait -= 1
    if @wait <= 0
      @wait = TurnOrder::REFRESH_EVERY
      refresh
    end
    self.visible = true
  end

  def open_window?(w)
    !w.disposed? && w.visible && w.openness > 0
  end

  # A skill or item list is open (they span the whole width).
  def covered?
    @cover.any? { |w| open_window?(w) }
  end

  # Enemies on screen now (alive and showing), as screen rects.
  def enemy_rects
    sprites = @enemy_sprites ? @enemy_sprites.call : nil
    return [] unless sprites
    sprites.map { |sp|
      b = sp.battler rescue nil
      next nil unless b && b.enemy? && b.alive? && b.exist?
      TurnOrder.enemy_rect(sp)
    }.compact
  end

  # Picks where the panel goes this frame; false = nowhere it fits.
  # No enemies showing: the left edge, right of the battle menu while that's
  # open. Otherwise: the widest clear strip beside the enemies, as wide as
  # fits, and ending above the boss HP bar if it would reach it. The battle
  # menu's spot is kept clear even while it's closed, so the panel doesn't jump
  # when it opens; if that leaves too little room, the panel uses that
  # spot and hides while the menu is open instead.
  def place
    enemies = enemy_rects
    open_menus = @dodge.select { |w| open_window?(w) }
    spot = nil
    unless enemies.empty?
      parked = @dodge.select { |w| !w.disposed? && w.x < Graphics.width }   # on screen, open or not
      spot = layout(enemies, parked)
    end
    spot ||= layout(enemies, open_menus)
    return false unless spot
    resize(*spot)
    true
  end

  # [x, width, height] for the panel clear of these enemies and menus, or nil.
  def layout(enemies, menus)
    top = TurnOrder::PANEL_Y
    walls = menus.map { |w| [w.x, w.y, w.x + w.width, w.y + w.height] }
    walls += enemies.map { |l, t, r, b| [l - TurnOrder::ENEMY_GAP, t, r + TurnOrder::ENEMY_GAP, b] }
    walls = walls.select { |l, t, r, b| t < @bottom && b > top }   # beside the panel's rows only
    # clear strips across the screen
    gaps = []
    edge = 0
    walls.sort.each do |l, t, r, b|
      gaps << [edge, l] if l > edge
      edge = [edge, r].max
    end
    gaps << [edge, Graphics.width] if Graphics.width > edge
    gaps = gaps.map { |a, b| [[a.ceil, 0].max, [b.floor, Graphics.width].min] }.select { |a, b| b > a }
    gap = enemies.empty? ? gaps.first : (gaps.find { |a, b| b - a >= TurnOrder::PANEL_WIDTH } || gaps.max_by { |a, b| b - a })
    return nil unless gap
    w = [TurnOrder::PANEL_WIDTH, gap[1] - gap[0]].min
    return nil if w < (enemies.empty? ? 64 : TurnOrder::MIN_WIDTH)
    nx = !enemies.empty? && gap[1] == Graphics.width && gap[0] > 0 ? Graphics.width - w : gap[0]   # right of the enemies: hug the screen edge
    bottom = @bottom
    bar = TurnOrder.boss_bar_rect
    bottom = [bottom, bar[1]].min if bar && bar[0] < nx + w && bar[2] > nx && bar[3] > top
    return nil if bottom - top < line_height * 2 + standard_padding * 2
    [nx, w, bottom - top]
  end

  def resize(nx, w, h)
    self.x = nx
    return if w == width && h == height
    self.width = w
    self.height = h
    create_contents
    @rows = nil          # draw again at the new size
    @wait = 0
  end

  # The panel's text; drawn again only when it changed.
  def make_rows
    rows = []
    names = TurnOrder.names
    if TurnOrder.opt(:SHOW_ORDER)
      rows << [:head, "Next"]
      TurnOrder.order.each do |t, b, casting|
        secs = t < 3 ? "now" : format("%.1fs", (t / 6.0).ceil / 10.0)   # rounded up: never "0.0s"
        rows << [b.actor? ? :ally : :enemy, names[b], secs, casting]
      end
    end
    if TurnOrder.opt(:SHOW_EFFECTS)
      fx = []
      TurnOrder.battlers.each do |b|
        e = TurnOrder.effects(b)
        fx << [b.actor? ? :ally : :enemy, names[b], e.join(", ")] unless e.empty?
      end
      unless fx.empty?
        rows << [:head, "Effects"]
        rows.concat(fx.map { |k, n, e| [:fx, k, n, e] })
      end
    end
    rows
  end

  def refresh
    rows = TurnOrder.available? ? make_rows : []
    return if rows == @rows
    @rows = rows
    contents.clear
    contents.font.size = TurnOrder::FONT_SIZE
    y = 0
    lines = 0
    rows.each do |r|
      room = (contents.height - y) / line_height   # lines that still fit
      break if room < (r[0] == :head ? 2 : 1)       # no heading without a line under it
      case r[0]
      when :head
        y = draw_back(y, 1) { |yy| text(4, yy, r[1], TurnOrder::HEADER_COLOR) }
      when :fx
        break if lines >= TurnOrder::MAX_EFFECT_LINES
        name_col = r[1] == :ally ? TurnOrder::ALLY_COLOR : TurnOrder::ENEMY_COLOR
        wrapped = wrap("#{r[2]}: #{r[3]}", contents.width - 16)
        wrapped = wrapped[0, [TurnOrder::MAX_EFFECT_LINES - lines, room].min]
        lines += wrapped.size
        y = draw_back(y, wrapped.size) do |yy|
          wrapped.each_with_index do |s, i|
            if i == 0
              nw = text_size("#{r[2]}: ").width
              text(12, yy, "#{r[2]}:", name_col)
              text(12 + nw, yy, s.sub("#{r[2]}: ", ""), normal_color)
            else
              text(20, yy + i * line_height, s, normal_color)
            end
          end
        end
      else
        col = r[3] ? TurnOrder::CAST_COLOR : (r[0] == :ally ? TurnOrder::ALLY_COLOR : TurnOrder::ENEMY_COLOR)
        y = draw_back(y, 1) do |yy|
          tag = r[3] && contents.width >= 200 ? "  casting" : ""   # narrow: the blue colour alone says it
          tw = text_size(r[2] + tag).width + 6
          text(12, yy, r[1], col, contents.width - 12 - tw)
          text(contents.width - tw, yy, r[2] + tag, r[3] ? TurnOrder::CAST_COLOR : normal_color, tw - 4, 2)
        end
      end
    end
  end

  # Dark band behind n lines, then the lines; returns the next y.
  def draw_back(y, n)
    h = n * line_height
    contents.fill_rect(0, y, contents.width, h, TurnOrder::BACK_COLOR)
    yield y
    y + h
  end

  def text(x, y, s, color, w = nil, align = 0)
    contents.font.color = color
    contents.draw_text(x, y, w || contents.width - x, line_height, s, align)
  end

  def wrap(s, max)
    out = [""]
    s.split(/(?<= )/).each do |word|
      if text_size(out.last + word).width > max && !out.last.empty?
        out << word.lstrip
      else
        out[-1] += word
      end
    end
    out
  end
end

#==============================================================================
# ** Scene_Battle - create the panel
#==============================================================================
class Scene_Battle < Scene_Base
  alias turnorder_create_all_windows create_all_windows
  def create_all_windows
    turnorder_create_all_windows
    bottom = (@info_viewport.rect.y rescue nil) || Graphics.height
    @turnorder_window = Window_TurnOrder.new(bottom, [@actor_command_window, @party_command_window],
                                             [@skill_window, @item_window],
                                             lambda { @spriteset && @spriteset.instance_variable_get(:@enemy_sprites) })
  end
end
