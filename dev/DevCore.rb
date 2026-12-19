#==============================================================================
# ** Developer Menu - Core                     Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#
#  !!! WARNING !!!
#    These are DEVELOPER tools. They change the game's state directly:
#    switches, variables, your stats, where you are, which events run.
#    They CAN BREAK YOUR SAVE OR BREAK THE GAME ITSELF (softlocks, skipped
#    story events, quests that can no longer finish, crashes).
#    Only use them if you know what you are doing, and back up your save
#    files (Save01.rvdata2 ...) first. The game shows this warning again
#    the first time you open the menu each time you play.
#
#  WHAT IT IS
#    A menu of its own, completely separate from the Mod Menu: its own
#    key, its own screen, its own settings file (DevToggles.dat). It is
#    not part of the mod pack (Scripts.rvdata2) and has to be added by hand.
#
#    Num 0 (Num Lock on) opens it. Shift+M also does, for keyboards without
#    a numpad (both can be changed below). The other numpad keys run tools
#    directly once you've accepted the warning:
#
#      Num 0  this menu                 Num 5  switches and variables
#      Num 1  event inspector           Num 6  watch list on/off
#      Num 2  tile info on/off          Num 7  take a snapshot
#      Num 3  walk through walls        Num 8  compare with the snapshot
#      Num 4  map warp                  Num 9  event ids on/off
#      Num +  game faster               Num -  game slower
#      Num *  pause / resume            Num /  last error and error log
#      Num .  battler inspector (in battle) / reload mods (on the map)
#
#    A key does nothing if the file with that tool isn't installed.
#
#  FILES  (each one is optional except this one)
#    DevCore.rb       this menu (required, install it first)
#    DevInspect.rb    event inspector, tile info, battler inspector
#    DevVariables.rb  switch/variable browser, watch list, change log, snapshots
#    DevWarp.rb       map warp, back to where you were, walk through walls
#    DevSpawn.rb      start a battle, run a common event, give anything
#    DevPlayer.rb     stats, level, states, meters, learn all skills
#    DevSpeed.rb      game speed, pause
#    DevOverlays.rb   event ids, passability grid, region grid, performance
#    DevErrors.rb     error catcher, error log, reload mods
#    DevConsole.rb    Ruby console
#
#  INSTALL
#    Insert the files directly ABOVE "Main", below everything else (below
#    the Mod Menu too). Their order doesn't matter: a tool file above this
#    one waits for it, and without this one the tool files do nothing.
#
#==============================================================================

module DevMenu
  #============================================================================
  # SETTINGS
  #============================================================================

  ENABLED      = true   # false = every dev tool does nothing
  OPEN_KEY     = 0x60   # Num 0
  ALT_OPEN     = true   # Shift+M also opens the menu (no numpad needed)
  ALT_OPEN_KEY = 0x4D   # M
  WARN_EVERY_SESSION = true   # show the warning the first time each session
  SAVE_FILE    = "DevToggles.dat"

  #============================================================================
  # END OF SETTINGS
  #============================================================================

  WARNING_LINES = [
    "DEVELOPER TOOLS",
    "",
    "These tools change the game directly: switches, variables, your",
    "stats, where you are and which events run.",
    "",
    "They CAN BREAK YOUR SAVE OR BREAK THE GAME ITSELF:",
    "softlocks, skipped story events, quests that can no longer",
    "finish, crashes.",
    "",
    "Only use them if you know what you are doing.",
    "Back up your save files first.",
  ]

  # Numpad key names, for the menu and help lines
  KEY_NAMES = { 0x60 => "Num 0", 0x61 => "Num 1", 0x62 => "Num 2", 0x63 => "Num 3", 0x64 => "Num 4", 0x65 => "Num 5", 0x66 => "Num 6", 0x67 => "Num 7", 0x68 => "Num 8", 0x69 => "Num 9", 0x6A => "Num *", 0x6B => "Num +", 0x6D => "Num -", 0x6E => "Num .", 0x6F => "Num /" }

  WARN_COLOR = Color.new(255, 110, 100)
  ON_COLOR   = Color.new(140, 230, 140)

  #--------------------------------------------------------------------------
  # * Tools: registered by the feature files
  #   section, label, help, key (numpad VK or nil), where (:map, :battle,
  #   :any), kind (:action or :toggle), get (for toggles), call
  #--------------------------------------------------------------------------
  Tool = Struct.new(:section, :label, :help, :key, :where, :kind, :get, :call)
  SECTIONS = ["Inspect", "Switches & variables", "Move & spawn", "Player", "Speed & display", "Errors & code"]
  @tools = []
  @accepted = false
  @queue = []
  class << self
    attr_reader :tools
    attr_accessor :accepted
  end

  def self.add(section, label, help, opts = {}, &blk)
    t = Tool.new(section, label, help, opts[:key], opts[:where] || :map, opts[:get] ? :toggle : :action, opts[:get], blk)
    @tools << t
    t
  end

  def self.enabled?
    ENABLED
  end

  # Tools in menu order: by section, then as added.
  def self.ordered
    @tools.sort_by.with_index { |t, i| [SECTIONS.index(t.section) || SECTIONS.size, i] }
  end

  #--------------------------------------------------------------------------
  # * Things to do on the map (warps, battles): menus close first, then the
  #   map runs them once it's idle.
  #--------------------------------------------------------------------------
  def self.later(&blk)
    @queue << blk
  end

  def self.run_queue
    return if @queue.empty?
    return if $game_message.busy? || $game_player.transfer?
    blk = @queue.shift
    blk.call
  end

  def self.queued?
    !@queue.empty?
  end

  #--------------------------------------------------------------------------
  # * Settings file (its own, never the Mod Menu's)
  #--------------------------------------------------------------------------
  def self.data
    @data ||= (File.exist?(SAVE_FILE) ? (load_data(SAVE_FILE) rescue {}) : {}) || {}
  end

  def self.get(key, default = nil)
    data.key?(key) ? data[key] : default
  end

  def self.set(key, value)
    data[key] = value
    save_data(data, SAVE_FILE) rescue nil
  end

  #--------------------------------------------------------------------------
  # * Names: English where the game or the mods have one
  #--------------------------------------------------------------------------
  def self.map_name(id)
    if defined?(RouteFinder) && RouteFinder.const_defined?(:ROOMS) && RouteFinder::ROOMS[id]
      return RouteFinder::ROOMS[id][0]
    end
    info = $data_mapinfos && $data_mapinfos[id]
    info ? info.name.to_s : "Map #{id}"
  end

  def self.state_name(id)
    st = $data_states[id]
    return "state #{id}" unless st
    g = defined?(StateHelp) && StateHelp::States[id] ? StateHelp::States[id].to_s[/\A\s*<([^>]*)>/, 1].to_s.strip : ""
    g.empty? || g == "X" ? st.name.to_s : g
  end

  def self.switch_name(id);   ($data_system.switches[id] || "").to_s;  end
  def self.variable_name(id); ($data_system.variables[id] || "").to_s; end

  #--------------------------------------------------------------------------
  # * Showing a short note on screen ("Walk through walls: ON")
  #--------------------------------------------------------------------------
  def self.note(text)
    @note = [text, 120]
  end

  def self.current_note
    @note
  end

  def self.tick_note
    return unless @note
    @note[1] -= 1
    @note = nil if @note[1] <= 0
  end
end

#==============================================================================
# ** DevKeys - keyboard, read directly (numpad keys, typing in text fields)
#==============================================================================
module DevKeys
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = (Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0) rescue 0)

  SHIFT, CTRL, ALT = 0x10, 0x11, 0x12
  ENTER, ESC, BACK, DEL, SPACE = 0x0D, 0x1B, 0x08, 0x2E, 0x20
  UP, DOWN, LEFT, RIGHT, PGUP, PGDN = 0x26, 0x28, 0x25, 0x27, 0x21, 0x22
  BASE = (0x60..0x6F).to_a - [0x6C] + [SHIFT, CTRL, ALT, DevMenu::ALT_OPEN_KEY, ENTER, ESC, BACK, UP, DOWN, LEFT, RIGHT, PGUP, PGDN]

  # US keyboard: key => [plain, with Shift]
  CHARS = {}
  ("A".."Z").each { |c| CHARS[c.ord] = [c.downcase, c] }
  "0123456789".each_char.with_index { |c, i| CHARS[0x30 + i] = [c, ")!@\#$%^&*("[i]] }
  { 0x20 => [" ", " "], 0xBA => [";", ":"], 0xBB => ["=", "+"], 0xBC => [",", "<"], 0xBD => ["-", "_"], 0xBE => [".", ">"], 0xBF => ["/", "?"],
    0xC0 => ["`", "~"], 0xDB => ["[", "{"], 0xDC => ["\\", "|"], 0xDD => ["]", "}"], 0xDE => ["'", "\""],
    0x60 => ["0", "0"], 0x61 => ["1", "1"], 0x62 => ["2", "2"], 0x63 => ["3", "3"], 0x64 => ["4", "4"], 0x65 => ["5", "5"], 0x66 => ["6", "6"], 0x67 => ["7", "7"],
    0x68 => ["8", "8"], 0x69 => ["9", "9"], 0x6A => ["*", "*"], 0x6B => ["+", "+"], 0x6D => ["-", "-"], 0x6E => [".", "."], 0x6F => ["/", "/"] }.each { |k, v| CHARS[k] = v }
  INS = 0x2D
  TYPING = (BASE + CHARS.keys + [DEL, INS]).uniq

  @down = {}
  @held = Hash.new(0)
  @typing = false
  @frame = -1
  class << self; attr_accessor :typing; end

  # Once per frame (from Input.update).
  def self.update
    return if @frame == Graphics.frame_count
    @frame = Graphics.frame_count
    @prev = @down
    @down = {}
    return unless DevMenu.enabled?
    return unless GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND
    (@typing ? TYPING : BASE).each do |vk|
      next unless (GetAsyncKeyState.call(vk) & 0x8000) != 0
      @down[vk] = true
    end
    @held.keys.each { |k| @held.delete(k) unless @down[k] }
    @down.each_key { |k| @held[k] += 1 }
  end

  def self.press?(vk);   @down[vk];                     end
  def self.trigger?(vk); @down[vk] && !(@prev && @prev[vk]); end
  def self.repeat?(vk)
    h = @held[vk]
    trigger?(vk) || (h > 18 && h % 3 == 0)
  end
  def self.shift?; @down[SHIFT]; end
  def self.plain?; !@down[SHIFT] && !@down[CTRL] && !@down[ALT]; end

  # Characters typed this frame (with key repeat), for text fields.
  def self.typed
    out = []
    @down.each_key do |vk|
      ch = CHARS[vk]
      next unless ch && repeat?(vk)
      next if @down[CTRL] || @down[ALT]
      out << (shift? ? ch[1] : ch[0])
    end
    out
  end
end

module Input
  class << self
    alias devcore_input_update update
    def update
      devcore_input_update
      DevKeys.update
    end
  end
end

#==============================================================================
# ** Window_DevList - a list that draws only the rows on screen, with an
#    optional search box (type to filter, Backspace to erase).
#    rows: [[text, right text, colour or nil, enabled], ...]
#==============================================================================
class Window_DevList < Window_Selectable
  attr_reader :search

  def initialize(x, y, w, h, searchable = false)
    @rows = []
    @shown = []
    @search = ""
    @searchable = searchable
    @vtop = 0
    super(x, y, w, h)
    refresh
  end

  def rows=(r)
    @rows = r
    apply_filter
  end

  def search=(q)
    @search = q.to_s
    apply_filter
  end

  def item_max;     @shown.size; end
  def line_height;  22; end
  def contents_height; height - standard_padding * 2; end
  def top_row; @vtop || 0; end

  def top_row=(row)
    row = [[row, row_max - 1].min, 0].max
    return if row == top_row
    @vtop = row
    refresh
  end

  def item_rect(index)
    r = super
    r.y -= top_row * item_height
    r
  end

  def draw_all_items
    first = top_row
    last = [first + page_row_max, item_max - 1].min
    (first..last).each { |i| draw_item(i) }
  end

  # The row behind the current index (in the unfiltered list).
  def current_row; @shown[index]; end
  def shown; @shown; end

  def draw_item(i)
    row = @shown[i]
    return unless row
    r = item_rect(i)
    contents.font.size = 18
    right = row[1].to_s
    rw = right.empty? ? 0 : text_size(right).width + 8
    change_color(row[2] || normal_color, row[3] != false)
    draw_text(r.x + 4, r.y, r.width - 8 - rw, r.height, row[0].to_s)
    change_color(row[2] || system_color, row[3] != false) unless right.empty?
    draw_text(r.x, r.y, r.width - 4, r.height, right, 2) unless right.empty?
    change_color(normal_color)
  end

  def refresh
    @vtop = [[@vtop, [row_max - page_row_max, 0].max].min, 0].max
    contents.clear
    draw_all_items
  end

  def apply_filter
    q = @search.downcase
    @shown = q.empty? ? @rows : @rows.select { |r| r[0].to_s.downcase.include?(q) || r[1].to_s.downcase.include?(q) }
    @vtop = 0
    select(@shown.empty? ? -1 : 0) if index >= @shown.size || index < 0
    refresh
  end

  # Enter / Esc are read straight from the keyboard so letters typed into
  # the search don't count as "confirm" or "cancel" (Z, X).
  def process_handling
    return unless open? && active
    if @searchable
      typed = DevKeys.typed
      unless typed.empty?
        @search += typed.join
        apply_filter
        return
      end
      if DevKeys.repeat?(DevKeys::BACK) && !@search.empty?
        @search = @search[0...-1]
        apply_filter
        return
      end
      return process_ok if DevKeys.trigger?(DevKeys::ENTER) && current_item_enabled?
      return process_cancel if DevKeys.trigger?(DevKeys::ESC)
      call_handler(:left) if Input.repeat?(:LEFT) && handle?(:left)
      call_handler(:right) if Input.repeat?(:RIGHT) && handle?(:right)
      call_handler(:extra) if DevKeys.trigger?(DevKeys::INS) && handle?(:extra)
      call_handler(:zero) if DevKeys.trigger?(DevKeys::DEL) && handle?(:zero)
    else
      super
      call_handler(:left) if Input.repeat?(:LEFT) && handle?(:left)
      call_handler(:right) if Input.repeat?(:RIGHT) && handle?(:right)
    end
  end

  def current_item_enabled?
    r = current_row
    r && r[3] != false
  end

  def redraw_current
    clear_item(index)
    draw_item(index)
  end
end

#==============================================================================
# ** Window_DevText - read-only text that draws only the visible lines.
#    lines: strings, or [string, colour]
#==============================================================================
class Window_DevText < Window_Base
  LH = 20

  def initialize(x, y, w, h)
    super
    @lines = []
    @top = 0
  end

  def contents_height; height - standard_padding * 2; end
  def visible_lines;   contents_height / LH; end

  def lines=(l)
    @lines = l
    @top = [[@top, max_top].min, 0].max
    refresh
  end

  def max_top; [@lines.size - visible_lines, 0].max; end

  def scroll(d)
    t = [[@top + d, 0].max, max_top].min
    return if t == @top
    @top = t
    refresh
  end

  def to_bottom
    @top = max_top
    refresh
  end

  def refresh
    contents.clear
    contents.font.size = 17
    (@lines[@top, visible_lines] || []).each_with_index do |ln, i|
      s, col = ln.is_a?(Array) ? ln : [ln, nil]
      change_color(col || normal_color)
      draw_text(4, i * LH, contents_width - 8, LH, s.to_s)
    end
    change_color(normal_color)
    if max_top > 0
      contents.font.size = 14
      change_color(system_color)
      draw_text(0, contents_height - 16, contents_width - 2, 16, "#{@top + 1}-#{[@top + visible_lines, @lines.size].min} of #{@lines.size}", 2)
      change_color(normal_color)
    end
  end
end

#==============================================================================
# ** Scene_DevBase - title line (with the warning), help line, Esc returns
#==============================================================================
class Scene_DevBase < Scene_MenuBase
  def start
    super
    @title = Window_Base.new(0, 0, Graphics.width, 48)
    draw_title(title_text)
    @help_window = Window_Help.new(2)
    @help_window.y = Graphics.height - @help_window.height
  end

  def title_text; "Developer menu"; end

  def draw_title(t)
    c = @title.contents
    c.clear
    c.font.size = 18
    @title.change_color(DevMenu::WARN_COLOR)
    @title.draw_text(0, 0, c.width, 24, "DEV · can break your save or the game", 2)
    @title.change_color(@title.system_color)
    @title.draw_text(0, 0, c.width, 24, t)
    @title.change_color(@title.normal_color)
  end

  def body_y; @title.height; end
  def body_h; Graphics.height - @title.height - @help_window.height; end

  # Help is wrapped to the box (2 lines), so long hints never run off the edge.
  def help(t)
    t = t.to_s
    return if t == @help_raw
    @help_raw = t
    w = @help_window
    room = w.contents_width - 24   # a little slack: wide glyphs measure short in some fonts
    lines = []
    t.split("\n").each do |para|
      line = ""
      para.split(" ").each do |word|
        try = line.empty? ? word : "#{line} #{word}"
        if !line.empty? && w.contents.text_size(try).width > room
          lines << line
          line = word
        else
          line = try
        end
      end
      lines << line
    end
    w.set_text(lines.first(2).join("\n"))
  end
end

class Window_DevChoice < Window_Command
  def initialize; super(0, 0); end
  def window_width; 440; end
  def make_command_list
    add_command("Go back", :cancel)
    add_command("I understand, open the developer menu", :ok)
  end
end

#==============================================================================
# ** Scene_DevWarning - shown before anything else, once per session
#==============================================================================
class Scene_DevWarning < Scene_MenuBase
  def start
    super
    lines = DevMenu::WARNING_LINES
    h = lines.size * 24 + 32 + 72
    @text = Window_Base.new(40, (Graphics.height - h) / 2, Graphics.width - 80, h - 72)
    @text.contents.font.size = 19
    lines.each_with_index do |l, i|
      @text.change_color(i == 0 || l.include?("BREAK") ? DevMenu::WARN_COLOR : @text.normal_color)
      @text.draw_text(0, i * 24, @text.contents_width, 24, l, i == 0 ? 1 : 0)
    end
    @choice = Window_DevChoice.new
    @choice.x = (Graphics.width - @choice.width) / 2
    @choice.y = @text.y + @text.height + 8
    @choice.set_handler(:ok, method(:on_ok))
    @choice.set_handler(:cancel, method(:return_scene))
    @choice.select(0)
  end

  def on_ok
    DevMenu.accepted = true
    SceneManager.goto(Scene_DevMenu)
  end
end

#==============================================================================
# ** Scene_DevMenu - every installed tool, by section
#==============================================================================
class Scene_DevMenu < Scene_DevBase
  def title_text; "Developer menu"; end

  def start
    super
    @list = Window_DevList.new(0, body_y, Graphics.width, body_h)
    @list.set_handler(:ok, method(:on_ok))
    @list.set_handler(:cancel, method(:return_scene))
    make_rows
    @list.select(DevMenu.instance_variable_get(:@last_index) || 1)   # first tool, not the section title
    @list.activate
    @last = nil
    update_help
  end

  def make_rows
    @tools = []
    rows = []
    sec = nil
    DevMenu.ordered.each do |t|
      if t.section != sec
        sec = t.section
        rows << ["— #{sec} —", "", @list.system_color, false]
        @tools << nil
      end
      key = DevMenu::KEY_NAMES[t.key].to_s
      state = t.kind == :toggle ? ((t.get.call rescue false) ? "ON" : "OFF") : "›"
      where = t.where == :battle ? " (in battle)" : ""
      rows << ["   #{t.label}#{where}", (key.empty? ? state : "#{key}   #{state}"), (t.kind == :toggle && (t.get.call rescue false)) ? DevMenu::ON_COLOR : nil, usable?(t)]
      @tools << t
    end
    @list.rows = rows
  end

  def usable?(t)
    t.where != :battle
  end

  def update
    super
    update_help
  end

  def update_help
    i = @list.index
    return if i == @last
    @last = i
    t = @tools[i]
    help(t ? t.help.to_s : "Num Lock on for the numpad keys. Esc closes.")
  end

  def on_ok
    t = @tools[@list.index]
    return @list.activate unless t
    DevMenu.instance_variable_set(:@last_index, @list.index)
    t.call.call
    if SceneManager.scene.equal?(self)   # a toggle: stay and show the new state
      make_rows
      @list.activate
    end
  end

  def terminate
    DevMenu.instance_variable_set(:@last_index, @list.index) if @list
    super
  end
end

#==============================================================================
# ** Scene_DevPicker - pick one from a long list (type to search)
#    DevMenu.pick(title, rows, help) { |row| ... }  rows as in Window_DevList;
#    the block gets the chosen row. Extra handlers: :left/:right/:extra
#==============================================================================
class Scene_DevPicker < Scene_DevBase
  def self.setup(title, rows, help, opts, blk)
    @args = [title, rows, help, opts, blk]
    @resume = nil
  end

  # Search and position, kept while a sub-screen (number entry) is open.
  class << self; attr_accessor :resume; end

  def self.args; @args; end

  def title_text; @t || "Developer menu"; end

  def start
    @t, rows, @help_text, @opts, @blk = self.class.args
    super
    @search = Window_Base.new(0, body_y, Graphics.width, 48)
    @list = Window_DevList.new(0, body_y + 48, Graphics.width, body_h - 48, true)
    @list.rows = @opts[:rows] ? @opts[:rows].call : rows   # :rows rebuilds them each time the list reappears
    if self.class.resume
      @list.search = self.class.resume[1]
      @list.select([self.class.resume[0], @list.item_max - 1].min) if @list.item_max > 0
    end
    @list.set_handler(:ok, method(:on_ok))
    @list.set_handler(:cancel, method(:on_cancel))
    [:left, :right, :extra, :zero].each { |k| @list.set_handler(k, method(:"on_#{k}")) if @opts[k] }
    @list.select(0) unless self.class.resume && @list.index >= 0
    @list.activate
    DevKeys.typing = true
    help(@help_text)
    @shown_search = nil
  end

  def update
    super
    s = @list.search
    return if s == @shown_search
    @shown_search = s
    c = @search.contents
    c.clear
    c.font.size = 18
    @search.change_color(@search.system_color)
    @search.draw_text(0, 0, 90, 24, "Search:")
    @search.change_color(@search.normal_color)
    @search.draw_text(90, 0, c.width - 90, 24, s + "_")
    @search.change_color(@search.system_color)
    @search.draw_text(0, 0, c.width, 24, "#{@list.item_max} shown", 2)
  end

  def on_ok
    row = @list.current_row
    @blk.call(row, self) if row
    @list.activate if SceneManager.scene.equal?(self)
  end

  def on_cancel
    return_scene
  end

  def on_left;  @opts[:left].call(@list.current_row, self) if @list.current_row;  @list.activate; end
  def on_right; @opts[:right].call(@list.current_row, self) if @list.current_row; @list.activate; end
  def on_extra; @opts[:extra].call(@list.current_row, self) if @list.current_row; @list.activate; end
  def on_zero;  @opts[:zero].call(@list.current_row, self) if @list.current_row;  @list.activate; end

  def list; @list; end

  def terminate
    self.class.resume = [@list.index, @list.search]
    DevKeys.typing = false
    super
  end
end

#==============================================================================
# ** Scene_DevText - scrollable text; lines can come from a block that is
#    asked again every `every` frames (0 = never)
#==============================================================================
class Scene_DevText < Scene_DevBase
  def self.setup(title, lines, help, every, keys)
    @args = [title, lines, help, every, keys]
  end

  def self.args; @args; end

  def title_text; @t || "Developer menu"; end

  def start
    @t, @src, @help_text, @every, @keys = self.class.args
    super
    @text = Window_DevText.new(0, body_y, Graphics.width, body_h)
    @text.lines = lines_now
    help(@help_text || "Up/Down/PgUp/PgDn scroll. Esc closes.")
    @wait = @every.to_i
  end

  def lines_now
    @src.respond_to?(:call) ? @src.call : @src
  end

  def update
    super
    return return_scene if DevKeys.trigger?(DevKeys::ESC) || Input.trigger?(:B)
    @text.scroll(1) if Input.repeat?(:DOWN)
    @text.scroll(-1) if Input.repeat?(:UP)
    @text.scroll(@text.visible_lines) if DevKeys.repeat?(DevKeys::PGDN) || Input.repeat?(:R)
    @text.scroll(-@text.visible_lines) if DevKeys.repeat?(DevKeys::PGUP) || Input.repeat?(:L)
    (@keys || {}).each { |vk, act| act.call(self) if DevKeys.trigger?(vk) }
    return unless @every.to_i > 0
    @wait -= 1
    return if @wait > 0
    @wait = @every
    l = lines_now
    @text.lines = l unless l == @last_lines
    @last_lines = l
  end

  def reload
    @text.lines = lines_now
  end
end

#==============================================================================
# ** Scene_DevNumber - type a whole number (digits, minus), Enter sets it
#==============================================================================
class Scene_DevNumber < Scene_DevBase
  def self.setup(title, value, blk); @args = [title, value, blk]; end
  def self.args; @args; end
  def title_text; @t || "Developer menu"; end

  def start
    @t, value, @blk = self.class.args
    super
    @box = Window_Base.new(Graphics.width / 2 - 160, body_y + 80, 320, 72)
    @text = value.to_s
    @fresh = true
    DevKeys.typing = true
    help("Type a number (- for negative). Enter sets it, Esc cancels, Backspace erases.")
    draw
  end

  def draw
    c = @box.contents
    c.clear
    c.font.size = 24
    @box.draw_text(0, 4, c.width, 32, @text + "_", 1)
  end

  def update
    super
    return return_scene if DevKeys.trigger?(DevKeys::ESC)
    if DevKeys.trigger?(DevKeys::ENTER)
      n = @text =~ /\A-?\d+\z/ ? @text.to_i : nil
      return Sound.play_buzzer unless n
      return_scene
      @blk.call(n)
      return
    end
    changed = false
    DevKeys.typed.each do |ch|
      next unless ch =~ /[0-9-]/
      @text = "" if @fresh
      @fresh = false
      @text += ch if @text.size < 12
      changed = true
    end
    if DevKeys.repeat?(DevKeys::BACK) && !@text.empty?
      @text = @text[0...-1]
      @fresh = false
      changed = true
    end
    draw if changed
  end

  def terminate
    DevKeys.typing = false
    super
  end
end

module DevMenu
  def self.ask_number(title, value, &blk)
    Scene_DevNumber.setup(title, value, blk)
    SceneManager.call(Scene_DevNumber)
  end

  def self.pick(title, rows, help, opts = {}, &blk)
    Scene_DevPicker.setup(title, rows, help, opts, blk)
    SceneManager.call(Scene_DevPicker)
  end

  def self.text(title, lines, help = nil, every = 0, keys = nil)
    Scene_DevText.setup(title, lines, help, every, keys)
    SceneManager.call(Scene_DevText)
  end

  # Open the menu (or the warning first).
  def self.open
    SceneManager.call(@accepted || !WARN_EVERY_SESSION ? Scene_DevMenu : Scene_DevWarning)
  end

  # Close every dev screen and go back to the map.
  def self.to_map
    SceneManager.goto(Scene_Map) unless SceneManager.scene.is_a?(Scene_Map)
  end
end

#==============================================================================
# ** Hotkeys on the map and in battle
#==============================================================================
module DevMenu
  def self.hotkeys(where)
    return unless enabled?
    if DevKeys.trigger?(OPEN_KEY) || (ALT_OPEN && DevKeys.trigger?(ALT_OPEN_KEY) && DevKeys.shift?)
      return open if where == :map
    end
    @tools.each do |t|
      next unless t.key && DevKeys.trigger?(t.key)
      next unless t.where == :any || t.where == where
      next if t.key == OPEN_KEY
      return open unless @accepted || !WARN_EVERY_SESSION   # nothing works until the warning is read
      t.call.call
      return
    end
  end
end

class Scene_Map < Scene_Base
  alias devcore_update update
  def update
    devcore_update
    return unless SceneManager.scene.equal?(self)
    DevMenu.tick_note
    DevMenu.run_queue if DevMenu.queued? && !$game_map.interpreter.running?
    DevMenu.hotkeys(:map) unless $game_message.busy? || $game_player.transfer?
  end

  # Num 0 is also one of the game's own Menu/Cancel keys (with Esc and X), so
  # don't let it open the game's menu while it's opening this one.
  alias devcore_update_call_menu update_call_menu
  def update_call_menu
    if DevMenu.enabled? && DevKeys.press?(DevMenu::OPEN_KEY)
      @menu_calling = false
      return
    end
    devcore_update_call_menu
  end
end

class Scene_Battle < Scene_Base
  alias devcore_update_basic update_basic
  def update_basic
    devcore_update_basic
    DevMenu.tick_note
    DevMenu.hotkeys(:battle)
  end
end

#==============================================================================
# ** The short note in the corner ("Walk through walls: ON")
#==============================================================================
class Sprite_DevNote < Sprite
  def initialize
    super(nil)
    self.bitmap = Bitmap.new(360, 26)
    self.x = Graphics.width - 364
    self.y = Graphics.height - 34
    self.z = 900
    @shown = nil
  end

  def update
    n = DevMenu.current_note
    t = n && n[0]
    if t != @shown
      @shown = t
      bitmap.clear
      if t
        bitmap.font.size = 18
        w = bitmap.text_size(t).width + 16
        bitmap.fill_rect(360 - w, 0, w, 26, Color.new(0, 0, 0, 170))
        bitmap.draw_text(0, 0, 352, 26, t, 2)
      end
    end
    self.opacity = n ? [n[1] * 8, 255].min : 0
  end

  def dispose
    bitmap.dispose
    super
  end
end

#==============================================================================
# ** Sprite_DevPanel - a small corner panel of text lines (tile info, watch
#    list, performance). Asks for its lines every few frames and redraws only
#    when they changed. Panels register with DevMenu.panel.
#    lines: [string or [string, colour], ...]
#==============================================================================
module DevMenu
  Panel = Struct.new(:name, :corner, :every, :visible, :lines)
  @panels = []
  def self.panel(name, corner, every, visible, &lines)
    @panels << Panel.new(name, corner, every, visible, lines)
  end
  def self.panels; @panels; end
end

class Sprite_DevPanel < Sprite
  W, LH = 300, 18

  def initialize(panel)
    super(nil)
    @panel = panel
    self.z = 880
    @wait = 0
    @shown = nil
    self.bitmap = Bitmap.new(W, LH * 14 + 8)
    self.visible = false
  end

  def update
    on = (@panel.visible.call rescue false)
    self.visible = on
    return unless on
    @wait -= 1
    return if @wait > 0
    @wait = @panel.every
    lines = (@panel.lines.call rescue [["(error: #{$!.message[0, 40]})", DevMenu::WARN_COLOR]])
    return if lines == @shown
    @shown = lines
    draw(lines)
  end

  def draw(lines)
    b = bitmap
    b.clear
    lines = lines.first(14)
    h = lines.size * LH + 8
    b.font.size = 15
    w = lines.map { |l| b.text_size(l.is_a?(Array) ? l[0].to_s : l.to_s).width }.max.to_i + 16
    w = [[w, 120].max, W].min
    b.fill_rect(0, 0, w, h, Color.new(0, 0, 0, 165))
    lines.each_with_index do |l, i|
      t, c = l.is_a?(Array) ? l : [l, nil]
      b.font.color = c || Color.new(255, 255, 255)
      b.draw_text(8, 4 + i * LH, w - 12, LH, t.to_s)
    end
    @pw, @ph = w, h
    place
  end

  def place
    w, h = @pw || W, @ph || 0
    case @panel.corner
    when :top_left     then self.x, self.y = 4, 4
    when :top_right    then self.x, self.y = Graphics.width - w - 4, 4
    when :bottom_left  then self.x, self.y = 4, Graphics.height - h - 4
    when :bottom_right then self.x, self.y = Graphics.width - w - 4, Graphics.height - h - 40
    end
  end

  def dispose
    bitmap.dispose
    super
  end
end

class Spriteset_Map
  alias devcore_create_pictures create_pictures
  def create_pictures
    devcore_create_pictures
    @dev_note = Sprite_DevNote.new
    @dev_panels = DevMenu.panels.map { |p| Sprite_DevPanel.new(p) }
  end

  alias devcore_update update
  def update
    devcore_update
    @dev_note.update if @dev_note
    @dev_panels.each(&:update) if @dev_panels
  end

  alias devcore_dispose dispose
  def dispose
    @dev_note.dispose if @dev_note
    @dev_panels.each(&:dispose) if @dev_panels
    devcore_dispose
  end
end

#==============================================================================
# ** The tool files: each one waits in $dev_addons until this file has
#    loaded, so they work above or below it.
#==============================================================================
module DevMenu
  def self.load_addons
    while (addon = ($dev_addons ||= []).shift)
      addon.call
    end
  end
end
DevMenu.load_addons
