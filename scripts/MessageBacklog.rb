#==============================================================================
# ** Message Backlog                            Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Keeps the recent dialogue, so you can read back a line you skipped
#    too fast. Every message box is saved with its face picture and who
#    said it (named from that face), and so are the choices you picked
#    (marked »).
#
#    Press L on the map to open it, even in the middle of a conversation:
#    the game waits until you close it.
#
#    The log is kept in your save, so it's still there after loading. It
#    holds the last 300 messages; older ones drop off.
#
#  CONTROLS
#      Up/Down     scroll a line          Q/W     scroll a page
#      L, Esc/X    close
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module MessageBacklog
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================
  ENABLED     = true   # false = stop recording (the log you have is kept)
  OPEN_KEY    = 0x4C   # key that opens it (Windows key code); 0x4C = L, nil = no hotkey
  MAX_ENTRIES = 300    # how many messages are kept
  LOG_BATTLE  = false  # true = also keep the messages shown during battles
  SHOW_FACES  = true   # false = names only, no face pictures
  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name); defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name); end

  # Who's speaking, from the start of the face graphic's name (longest match wins).
  FACES = {
    "乐晴" => "Yue", "同学" => "Fang Yu", "方禹" => "Fang Yu", "德洛丽丝" => "Dolores", "辉团" => "Glimmer",
    "宋" => "Song", "骸骨夫人" => "Skeleton Lady", "研究员赵" => "Researcher Zhao", "研究员陈" => "Researcher Chen",
    "诡街检票员" => "Ticket Inspector", "罗" => "Bai Hua", "颓废哥" => "Raggy Vagrant", "张灵玖" => "Lonely Moongazer",
    "女巫" => "Arboress Witch", "外村" => "Villager", "川流的诗人" => "Poet", "诡街住民" => "Eerie Street Resident",
    "米拉医生" => "Doctor Miller", "眼睛" => "Eyes", "调酒师" => "Kuniko", "无名老人" => "Old Man", "大嘴" => "Big Mouth",
    "奈落拉穿刺王" => "Narora, Lord of Thorns", "老板娘" => "Tavern Keeper", "深井的看守" => "Keeper of the Deep Well",
    "杂货店老人" => "Shopkeeper", "冠军" => "Champion", "受缚之女" => "Bound Woman", "鼠人芳" => "Fang", "鼠人飞" => "Fei",
    "鼠人冀" => "Ji", "饮料店" => "Drink-Shop Girl", "乌绡之刃" => "Raven of the Blade", "狂人" => "Maniac",
    "将死之人" => "Dying Man", "警察" => "Police Officer", "画家" => "Painter",
  }
  FACE_KEYS = FACES.keys.sort_by { |k| -k.size }

  def self.speaker(face)
    return nil if face.to_s.empty?
    k = FACE_KEYS.find { |f| face.start_with?(f) }
    k ? FACES[k] : nil
  end

  # The log lives in Game_System, so it's saved with the game.
  def self.log
    return [] unless $game_system
    $game_system.instance_variable_get(:@message_backlog) || $game_system.instance_variable_set(:@message_backlog, [])
  end

  def self.recording?
    return false unless opt(:ENABLED)
    return false if !opt(:LOG_BATTLE) && SceneManager.scene.is_a?(Scene_Battle)
    true
  end

  # Text after the window has replaced \V[n], \N[n] etc.: drop the
  # remaining control codes (colours, icons, waits, speed changes).
  def self.clean(text)
    t = text.to_s.dup
    t.gsub!(/\e[A-Za-z]+\[[^\]]*\]/, "")
    t.gsub!(/\e[A-Za-z]+/, "")
    t.gsub!(/\e./, "")
    t.gsub!(/\\[A-Za-z]+\[[^\]]*\]/, "")
    t.gsub!(/\\[A-Za-z]+/, "")
    t.gsub!(/\\[^A-Za-z]/, "")
    t.split("\n").map { |l| l.rstrip }
  end

  def self.add(kind, speaker, lines, face = nil, face_index = 0)
    lines = lines.reject { |l| l.strip.empty? }
    return if lines.empty?
    l = log
    l << (face.to_s.empty? ? [kind, speaker, lines] : [kind, speaker, lines, face, face_index])
    l.shift while l.size > [opt(:MAX_ENTRIES).to_i, 10].max
  end

  def self.poll_key
    down = ModTrackerUI_Backlog.plain_press?(opt(:OPEN_KEY))
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)
    @was_down = down
  end
  def self.wrap_cache;     @wrap_cache ||= {}; end
  def self.wrap_cache=(c); @wrap_cache = c;    end
  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

#==============================================================================
# Key reading (same rules as the other mods' hotkeys)
#==============================================================================
module ModTrackerUI_Backlog
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)
  def self.down?(vk); (GetAsyncKeyState.call(vk) & 0x8000) != 0; end
  def self.focused?;  GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND; end
  def self.plain_press?(vk)
    return false unless vk && down?(vk) && focused?
    return false if down?(0x10) || down?(0x11) || down?(0x12)
    !(defined?(ModMenu) && ModMenu.respond_to?(:hotkeys?)) || ModMenu.hotkeys?
  end
end

#==============================================================================
# Recording
#==============================================================================
class Window_Message < Window_Base
  alias backlog_process_all_text process_all_text
  def process_all_text
    begin
      if MessageBacklog.recording?
        text = convert_escape_characters($game_message.all_text.dup)
        MessageBacklog.add(:say, MessageBacklog.speaker($game_message.face_name), MessageBacklog.clean(text), $game_message.face_name, $game_message.face_index)
      end
    rescue
    end
    backlog_process_all_text
  end
end

# Scrolling text (the game uses it for a few story passages).
class Window_ScrollText < Window_Base
  alias backlog_start_message start_message
  def start_message
    begin
      if MessageBacklog.recording?
        MessageBacklog.add(:say, nil, MessageBacklog.clean(convert_escape_characters($game_message.all_text.dup)))
      end
    rescue
    end
    backlog_start_message
  end
end

class Window_ChoiceList < Window_Command
  alias backlog_call_ok_handler call_ok_handler
  def call_ok_handler
    begin
      if MessageBacklog.recording?
        name = command_name(index)
        MessageBacklog.add(:choice, nil, MessageBacklog.clean(convert_escape_characters(name.to_s.dup)).first(1))
      end
    rescue
    end
    backlog_call_ok_handler
  end
end

#==============================================================================
# ** Window_MessageBacklog - the log, newest at the bottom
#==============================================================================
class Window_MessageBacklog < Window_Base
  LH = 22
  NAME_COLOR   = Color.new(255, 214, 140)
  CHOICE_COLOR = Color.new(150, 200, 255)
  GRAY         = Color.new(170, 170, 170)

  def initialize
    super(0, 0, Graphics.width, Graphics.height)
    self.z = 10000
    self.back_opacity = 245
    @rows = []
    @top = 0
    build
    scroll_to_end
  end

  def page_rows; (height - standard_padding * 2) / LH - 2; end   # 2 rows for the title

  # Every entry wrapped to the window width: [color, x, text]
  FACE = 64              # face pictures are drawn at 64x64
  FACE_X = 3             # inside a 1-pixel frame with a dark backing
  TEXT_X = FACE + 14     # where the name and lines start next to a face
  FACE_ROWS = 4          # rows an entry with a face takes at least (picture + frame + gap)
  FRAME_COLOR = Color.new(255, 214, 140, 150)
  BACK_COLOR  = Color.new(0, 0, 0, 110)
  LINE_COLOR  = Color.new(255, 214, 140, 110)   # the line between messages fades out to the right
  LINE_FADE   = Color.new(255, 214, 140, 0)

  # Every entry wrapped to the window width: [color, x, text, face]
  # (face = [file, index] on the first row of an entry that has one)
  def build
    @rows = []
    contents.font.size = 18
    w = contents_width - 8
    faces = MessageBacklog.opt(:SHOW_FACES)
    last_x = 0
    # Wrapping is the slow part (it measures every word), so each message's
    # rows are kept between openings and only new messages are measured.
    old_cache = MessageBacklog.wrap_cache
    cache = {}
    MessageBacklog.log.each do |entry|
      kind, speaker, lines, face, index = entry
      key = [entry, faces, contents_width, last_x]
      # a choice sits under the conversation it answered, in its text column
      @rows.pop if kind == :choice && @rows.last && @rows.last[0] == :sep
      if (hit = old_cache[key])
        cache[key] = hit
        hit[0].each { |r| @rows << r.dup }
        last_x = hit[1]
        next
      end
      start_all = @rows.size
      if kind == :choice
        cx = last_x + 16
        lines.each { |t| wrap("» " + t, w - cx, contents).each { |s| @rows << [CHOICE_COLOR, cx, s] } }
      else
        pic = faces && face && face_bitmap(face) ? [face, index || 0] : nil
        x = pic ? TEXT_X : 0
        last_x = x
        start = @rows.size
        @rows << [NAME_COLOR, x, speaker] if speaker
        lines.each { |t| wrap(t, w - 16 - x, contents).each { |s| @rows << [nil, x + 16, s] } }
        if pic
          @rows[start][3] = pic
          @rows << [nil, x, ""] while @rows.size - start < FACE_ROWS
        end
      end
      @rows << [:sep, 0, ""]
      cache[key] = [@rows[start_all..-1].map { |r| r.dup }, last_x]
    end
    MessageBacklog.wrap_cache = cache
    @rows.pop if @rows.last && @rows.last[0] == :sep
  end

  # The face file from the game's Faces folder, or nil if it can't be loaded.
  def face_bitmap(name)
    @faces ||= {}
    return @faces[name] if @faces.key?(name)
    @faces[name] = (Cache.face(name) rescue nil)
  end

  # The text area, below the title: drawing is cut off outside it.
  def area_top;    LH * 2;                end
  def area_bottom; LH * (page_rows + 2);  end

  def fill_clipped(x, y, w, h, color)
    y0 = [y, area_top].max
    y1 = [y + h, area_bottom].min
    contents.fill_rect(x, y0, w, y1 - y0, color) if y1 > y0
  end

  # One face in its frame: a gold 1-pixel border, a dark backing, the picture.
  def draw_face_clipped(face, index, y)
    bmp = face_bitmap(face)
    return unless bmp
    x = FACE_X
    fill_clipped(x - 2, y - 2, FACE + 4, FACE + 4, BACK_COLOR)              # soft shadow
    fill_clipped(x - 1, y - 1, FACE + 2, 1, FRAME_COLOR)                     # frame: top
    fill_clipped(x - 1, y + FACE, FACE + 2, 1, FRAME_COLOR)                  # bottom
    fill_clipped(x - 1, y, 1, FACE, FRAME_COLOR)                             # left
    fill_clipped(x + FACE, y, 1, FACE, FRAME_COLOR)                          # right
    cols = [bmp.width / 96, 1].max
    src = Rect.new(index % cols * 96, index / cols * 96, [bmp.width, 96].min, [bmp.height, 96].min)
    y0 = [y, area_top].max
    y1 = [y + FACE, area_bottom].min
    return if y1 <= y0
    scale = src.height.to_f / FACE
    src = Rect.new(src.x, src.y + ((y0 - y) * scale).round, src.width, ((y1 - y0) * scale).round)
    contents.stretch_blt(Rect.new(x, y0, FACE, y1 - y0), bmp, src)
  end

  def wrap(text, width, bitmap)
    return [text.to_s] if bitmap.text_size(text.to_s).width <= width   # most lines fit: one measurement
    out = []
    cur = ""
    text.to_s.split(/(\s+)/).each do |w|
      test = cur + w
      if bitmap.text_size(test).width > width && !cur.strip.empty?
        out << cur.rstrip
        cur = w.lstrip
        # a single very long word (or text without spaces): cut it by characters
        while bitmap.text_size(cur).width > width && cur.size > 1
          n = cur.size
          n -= 1 while n > 1 && bitmap.text_size(cur[0, n]).width > width
          out << cur[0, n]
          cur = cur[n..-1]
        end
      else
        cur = test
      end
    end
    out << cur.rstrip unless cur.strip.empty?
    out.empty? ? [""] : out
  end

  def max_top; [@rows.size - page_rows, 0].max; end
  def scroll_to_end; @top = max_top; refresh; end

  def scroll(d)
    t = [[@top + d, 0].max, max_top].min
    return if t == @top
    @top = t
    Sound.play_cursor
    refresh
  end

  def refresh
    contents.clear
    contents.font.size = 20
    change_color(system_color)
    draw_text(0, 0, contents_width, LH, "Message Backlog")
    contents.font.size = 15
    change_color(GRAY)
    count = MessageBacklog.log.size
    draw_text(0, 0, contents_width, LH, "#{count} message#{count == 1 ? '' : 's'}   ↑↓ scroll   Q/W page   L/Esc close", 2)
    contents.font.size = 18
    if @rows.empty?
      change_color(GRAY)
      draw_text(0, LH * 2, contents_width, LH, MessageBacklog.opt(:ENABLED) ? "Nothing yet. Dialogue shows up here as you read it." : "Recording is off (Mod Menu).")
      return
    end
    @rows[@top, page_rows].each_with_index do |(color, x, text), i|
      if color == :sep   # a faint line between messages
        contents.gradient_fill_rect(0, LH * (i + 2) + LH / 2, contents_width - 8, 1, LINE_COLOR, LINE_FADE)
        next
      end
      change_color(color || normal_color)
      draw_text(x, LH * (i + 2), contents_width - x, LH, text)
    end
    # faces, including one whose entry starts just above the top
    first = [@top - FACE_ROWS, 0].max
    (first...[@top + page_rows, @rows.size].min).each do |i|
      f = @rows[i][3]
      draw_face_clipped(f[0], f[1], LH * (i - @top + 2) + 3) if f
    end
    # scroll bar
    if @rows.size > page_rows
      h = LH * page_rows
      bar = [h * page_rows / @rows.size, 12].max
      y = LH * 2 + (h - bar) * @top / [max_top, 1].max
      contents.fill_rect(contents_width - 3, LH * 2, 3, h, Color.new(255, 255, 255, 40))
      contents.fill_rect(contents_width - 3, y, 3, bar, Color.new(255, 255, 255, 160))
    end
    change_color(normal_color)
  end

  # Returns true when it should close.
  def handle_input
    scroll(-1) if Input.repeat?(:UP)
    scroll(1) if Input.repeat?(:DOWN)
    scroll(-page_rows) if Input.repeat?(:L)
    scroll(page_rows) if Input.repeat?(:R)
    if Input.trigger?(:B) || MessageBacklog.requested?
      MessageBacklog.clear_request
      Sound.play_cancel
      return true
    end
    false
  end
end

#==============================================================================
# On the map: an overlay, so it also opens in the middle of a conversation.
# While it's open the map (events, messages, timers) waits.
#==============================================================================
class << Input
  alias backlog_input_update update
  def update
    backlog_input_update
    MessageBacklog.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias backlog_update update
  def update
    return backlog_overlay_update if @backlog_window
    backlog_update
    backlog_check_open
  end

  def backlog_check_open
    return unless MessageBacklog.requested?
    MessageBacklog.clear_request
    return if scene_changing?
    Sound.play_ok
    @backlog_window = Window_MessageBacklog.new
  end

  # Other mods' screens whose hotkeys are ignored while the log is open
  # (otherwise a key pressed while reading opens that screen and the log
  # is thrown away).
  BACKLOG_BLOCKS = %w[ModMenu RouteFinder Bestiary BossTracker QuestlineTracker CollectionTracker AllyFinder MapSecrets EndingTracker FangYuTracker ItemGiver SoulEditor BasketTeleport]

  def backlog_overlay_update
    Graphics.update
    Input.update
    BACKLOG_BLOCKS.each do |n|
      m = Object.const_defined?(n) ? Object.const_get(n) : nil
      m.clear_request if m.respond_to?(:clear_request)
    end
    @backlog_window.update
    if @backlog_window.handle_input
      @backlog_window.dispose
      @backlog_window = nil
      Input.update   # so the closing key doesn't also reach the map or the message box
    end
  end

  alias backlog_terminate terminate
  def terminate
    if @backlog_window
      @backlog_window.dispose
      @backlog_window = nil
    end
    backlog_terminate
  end
end

#==============================================================================
# From the Mod Menu: the same window as its own screen, back to the map after.
#==============================================================================
class Scene_MessageBacklog < Scene_MenuBase
  def start
    super
    @window = Window_MessageBacklog.new
  end

  def update
    super
    return_scene if @window.handle_input
  end
end
