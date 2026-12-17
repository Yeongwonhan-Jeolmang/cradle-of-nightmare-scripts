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

  PANEL_X      = 0     # where the panel sits (below the battle messages)
  PANEL_Y      = 148
  PANEL_WIDTH  = 250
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
  def initialize
    super(TurnOrder::PANEL_X, TurnOrder::PANEL_Y, TurnOrder::PANEL_WIDTH, Graphics.height - TurnOrder::PANEL_Y)
    self.opacity = 0
    self.back_opacity = 0
    self.z = 240
    @wait = 0
    @rows = nil
    refresh
  end

  def line_height
    TurnOrder::FONT_SIZE + 3
  end

  def update
    super
    self.visible = TurnOrder.opt(:ENABLED) && TurnOrder.available? && !$game_message.visible
    return unless visible
    @wait -= 1
    return if @wait > 0
    @wait = TurnOrder::REFRESH_EVERY
    refresh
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
      case r[0]
      when :head
        y = draw_back(y, 1) { |yy| text(4, yy, r[1], TurnOrder::HEADER_COLOR) }
      when :fx
        break if lines >= TurnOrder::MAX_EFFECT_LINES
        name_col = r[1] == :ally ? TurnOrder::ALLY_COLOR : TurnOrder::ENEMY_COLOR
        wrapped = wrap("#{r[2]}: #{r[3]}", contents.width - 16)
        wrapped = wrapped[0, TurnOrder::MAX_EFFECT_LINES - lines]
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
          tag = r[3] ? "  casting" : ""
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
    @turnorder_window = Window_TurnOrder.new
  end
end
