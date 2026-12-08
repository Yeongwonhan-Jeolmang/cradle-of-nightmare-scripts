#==============================================================================
# ** Map Secrets                               Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Lists what's still waiting on the map you're on: unopened chests,
#    items on the ground, bodies to search, hidden passages (invisible
#    stairs, ways through walls), exits with no visible door, and people
#    with something new to say.
#    Each entry shows where it is from you ("12 right, 3 up") and what's
#    in it. Pick one and press Enter to put a bouncing arrow over it.
#
#  HOW IT KNOWS
#    It looks at the map's events as they are right now, so opened chests
#    and finished conversations drop off the list by themselves. Hidden
#    passages are spotted by their shape (an invisible way to another
#    room, or an exit inside a wall), so the odd one can be missed.
#
#  CONTROLS
#    Open it with H on the map, or from the Mod Menu.
#      Up/Down  choose          Enter  mark it on the map
#      Q/W      scroll details  Esc/X  close
#    The arrow goes away when you reach the spot or leave the map.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

#==============================================================================
# ** Shared pieces for the Questline, Collection, Ally and Map Secrets screens
#    (pasted into each of those scripts so each works on its own)
#==============================================================================
unless defined?(ModTrackerUI)
  module ModTrackerUI
    GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
    GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
    GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

    DONE = Color.new(140, 220, 140)   # ● ticked lines
    GRAY = Color.new(185, 185, 185)   # things that no longer apply / not met

    def self.down?(vk); (GetAsyncKeyState.call(vk) & 0x8000) != 0; end
    def self.focused?;  GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND; end

    # The key on its own: no Shift, Ctrl or Alt held, game window focused,
    # and the Mod Menu's hotkey switch (if installed) is on.
    def self.plain_press?(vk)
      return false unless vk && down?(vk) && focused?
      return false if down?(0x10) || down?(0x11) || down?(0x12)
      !(defined?(ModMenu) && ModMenu.respond_to?(:hotkeys?)) || ModMenu.hotkeys?
    end

    # Split text into lines that fit `width` pixels.
    def self.wrap(text, width, bitmap)
      out = []
      return [""] if text.to_s.strip.empty?
      text.to_s.split("\n").each do |para|
        cur = ""
        para.split(" ").each do |w|
          test = cur.empty? ? w : "#{cur} #{w}"
          if bitmap.text_size(test).width > width && !cur.empty?
            out << cur
            cur = w
          else
            cur = test
          end
        end
        out << cur
      end
      out
    end
  end

  #--------------------------------------------------------------------------
  # Top bar: title on the left, a summary on the right, key hints below.
  #--------------------------------------------------------------------------
  class Window_TrackerHeader < Window_Base
    def initialize
      super(0, 0, Graphics.width, fitting_height(2))
    end

    def set(title, summary, hint)
      contents.clear
      contents.font.size = 20
      change_color(system_color)
      draw_text(0, 0, contents.width, line_height, title)
      change_color(normal_color)
      draw_text(0, 0, contents.width, line_height, summary, 2)
      contents.font.size = 15
      change_color(ModTrackerUI::GRAY)
      draw_text(0, line_height, contents.width, line_height, hint)
      change_color(normal_color)
    end
  end

  #--------------------------------------------------------------------------
  # Left list. Rows are [text, mark, color]:
  #   mark  true = ●, false = ○, :head = heading row, nil = no mark
  #--------------------------------------------------------------------------
  class Window_TrackerList < Window_Selectable
    def initialize(x, y, w, h)
      @rows = []
      super(x, y, w, h)
    end

    def rows=(r)
      @rows = r
      refresh
      select([[index, 0].max, [item_max - 1, 0].max].min)
    end

    def current_row; @rows[index]; end
    def item_max; @rows.size;   end

    def draw_item(i)
      text, mark, color = @rows[i]
      r = item_rect_for_text(i)
      contents.font.size = 16
      if mark == :head
        change_color(system_color)
        draw_text(r, text)
        return
      end
      if mark == true || mark == false
        change_color(mark ? ModTrackerUI::DONE : normal_color)
        draw_text(r.x, r.y, 18, r.height, mark ? "●" : "○")
        r.x += 18
        r.width -= 18
      end
      change_color(color || (mark == true ? ModTrackerUI::DONE : normal_color))
      draw_text(r, text)
      change_color(normal_color)
    end
  end

  #--------------------------------------------------------------------------
  # Right page of text. Lines are [indent, mark, text, color] like the
  # list rows; long text is wrapped to the window width.
  #--------------------------------------------------------------------------
  class Window_TrackerText < Window_Base
    LH = 20

    def initialize(x, y, w, h)
      super(x, y, w, h)
      @lines = []
    end

    def set(lines)
      b = contents
      b.font.size = 16
      @lines = []
      lines.each do |indent, mark, text, color|
        x = indent * 16 + (mark == true || mark == false ? 18 : 0)
        b.font.size = mark == :head ? 18 : 16
        ModTrackerUI.wrap(text, contents_width - x - 4, b).each_with_index do |t, i|
          @lines << [indent, i == 0 ? mark : (mark == :head ? :head : nil), t, color, x]
        end
      end
      self.oy = 0
      refresh
    end

    def contents_height; [@lines.to_a.size * LH, height - standard_padding * 2].max; end

    def refresh
      create_contents
      @lines.each_with_index do |(indent, mark, text, color, x), i|
        y = i * LH
        contents.font.size = mark == :head ? 18 : 16
        if mark == :head
          change_color(system_color)
          draw_text(indent * 16, y, contents_width, LH, text)
          next
        end
        if mark == true || mark == false
          change_color(mark ? ModTrackerUI::DONE : normal_color)
          draw_text(indent * 16, y, 18, LH, mark ? "●" : "○")
        end
        change_color(color || (mark == true ? ModTrackerUI::DONE : normal_color))
        draw_text(x, y, contents_width - x, LH, text)
      end
      change_color(normal_color)
    end

    def scroll(d)
      max = [contents_height - (height - standard_padding * 2), 0].max
      self.oy = [[oy + d * LH * 4, 0].max, max].min
    end
  end

  #--------------------------------------------------------------------------
  # The screen: header, list on the left, details on the right.
  # Subclasses define title, summary, rows, detail(row) and optionally
  # tabs / on_ok.
  #--------------------------------------------------------------------------
  class Scene_TrackerBase < Scene_MenuBase
    LIST_W = 250

    def start
      super
      @tab = 0
      @header = Window_TrackerHeader.new
      y = @header.height
      @list = Window_TrackerList.new(0, y, LIST_W, Graphics.height - y)
      @text = Window_TrackerText.new(LIST_W, y, Graphics.width - LIST_W, Graphics.height - y)
      @list.set_handler(:cancel, method(:return_scene))
      @list.set_handler(:ok, method(:on_list_ok))
      @list.activate
      reload
    end

    def tabs; nil; end
    def hint; "Up/Down choose   Q/W scroll details   Esc close"; end

    def reload
      t = tabs
      label = t ? "#{title}  ‹ #{t[@tab]} ›" : title
      @header.set(label, summary, hint)
      @list.rows = rows
      @last = nil
      update_detail
    end

    def update
      super
      update_detail if @list.index != @last
      @text.scroll(-1) if Input.repeat?(:L)
      @text.scroll(1) if Input.repeat?(:R)
      if tabs && @list.active
        if Input.trigger?(:RIGHT)
          Sound.play_cursor
          @tab = (@tab + 1) % tabs.size
          @list.select(0)
          reload
        elsif Input.trigger?(:LEFT)
          Sound.play_cursor
          @tab = (@tab - 1) % tabs.size
          @list.select(0)
          reload
        end
      end
    end

    def update_detail
      @last = @list.index
      r = @list.current_row
      @text.set(r ? detail(r) : [])
    end

    def on_list_ok
      on_ok(@list.current_row) if @list.current_row
      @list.activate
    end

    def on_ok(row); end
  end
end

#==============================================================================
# ** MapSecrets
#==============================================================================
module MapSecrets
  #============================================================================
  # SETTINGS
  #============================================================================
  OPEN_KEY    = 0x48   # key that opens it (Windows key code); 0x48 = H, nil = no hotkey
  SHOW_PEOPLE = true   # also list people who still have something new to say
  SHOW_MARKER = true   # Enter puts a bouncing arrow over the chosen spot
  SHOW_EXITS  = true   # also list exits with no visible door (often just a door drawn in the wall)
  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name); defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name); end

  # [label in the list, colour]
  KINDS = {
    :chest  => ["Chest",       Color.new(255, 220, 120)],
    :item   => ["Item",        Color.new(255, 220, 120)],
    :body   => ["Body",        Color.new(255, 220, 120)],
    :hidden => ["Hidden way",  Color.new(130, 200, 255)],
    :exit   => ["Exit",        Color.new(170, 190, 210)],
    :person => ["Talk",        Color.new(200, 170, 255)],
  }

  Entry = Struct.new(:kind, :title, :x, :y, :lines, :event_id)

  PERSON_GFX = /\A(乐晴|Actor|People|\$德洛丽丝)|NPC/
  ENEMY_GFX  = /敌人|影之众|Monster|怪物|BOSS|伏行者|爬行兽/
  ENEMY_NAME = /敵|ENE|Sensor|敌/
  BODY       = /尸体|corpse/i
  SECRET     = /暗道|密道|暗门|隐藏|秘密|入口|捷径|近路/

  # Some maps only have a Chinese name in the game files.
  NAMES = {
    "空虚街道" => "Empty Street", "空虚的街道" => "Empty Street", "胚胎培育场" => "Incubation Grounds",
    "废弃设施" => "Abandoned Facility", "梁上" => "Rafters", "棺之墓地" => "Cemetery of Coffins",
    "遗骸硫池" => "Sulfur Pool of Corpses", "郊区墓地" => "Suburban Cemetery", "小憩之地" => "Resting Place",
    "偏外野山村" => "Remote Mountain Village", "奇诡扩散的街道" => "Eerie Street", "废屋" => "Abandoned House",
    "突现的地下海" => "Unforeseen Underground Sea", "众人的仓库" => "Communal Storehouse", "小仓库" => "Small Storeroom",
    "茅厕" => "Outhouse", "沉默地" => "Silent Ground", "遗灰歌舞厅" => "Ashen Ballroom", "小后院" => "Small Backyard",
    "母巢" => "Brood Nest", "兆提之死" => "Death of Zhaoti", "已死尸体之胃" => "Stomach of a Dead Body",
    "旧神之器皿" => "Vessel of an Old God", "大主室" => "Great Chamber", "朦胧的思想" => "Hazy Thoughts",
    "终焉的螺旋底部" => "Beneath the Spiral of The End",
  }

  def self.english(name)
    n = name.to_s
    NAMES[n] || n
  end

  def self.event_name(ev)
    e = ev.instance_variable_get(:@event)
    e ? e.name.to_s : ""
  end

  def self.page_of(ev)
    return nil if ev.instance_variable_get(:@erased)
    ev.instance_variable_get(:@page)
  end

  # A tile you can't walk onto from any side (ignoring events).
  def self.wall?(x, y)
    flags = $game_map.tileset.flags
    $game_map.layered_tiles(x, y).each do |tid|
      f = flags[tid]
      next if f & 0x10 != 0
      return (f & 0x0f) == 0x0f
    end
    false
  end

  def self.edge?(x, y)
    x <= 0 || y <= 0 || x >= $game_map.width - 1 || y >= $game_map.height - 1
  end

  def self.map_name(id)
    @names ||= {}
    @names[id] ||= begin
      n = english(load_data(sprintf("Data/Map%03d.rvdata2", id)).display_name)
      n.empty? || n =~ /\p{Han}/ ? "another area" : n
    rescue
      "another area"
    end
  end

  def self.thing_name(code, p)
    obj = case code
          when 126 then $data_items[p[0]]
          when 127 then $data_weapons[p[0]]
          when 128 then $data_armors[p[0]]
          end
    return nil unless obj && !obj.name.to_s.strip.empty?
    n = p[3].to_i > 1 && p[2] == 0 ? "#{obj.name} x#{p[3]}" : obj.name
    n
  end

  def self.first_text(list)
    c = list.find { |x| x.code == 401 && !x.parameters[0].to_s.strip.empty? }
    c && c.parameters[0].to_s.gsub(/\\[A-Za-z]+\[\d+\]|\\[{}!.|^<>]/, "").strip.gsub(/\A["“]+|["”]+\z/, "")
  end

  # Everything still waiting on this map, nearest first.
  def self.scan
    out = []
    $game_map.events.each_value do |ev|
      page = page_of(ev)
      next unless page
      list = ev.list || []
      next if list.size <= 1
      codes = list.map(&:code)
      next if codes.include?(301) || codes.include?(302)
      trig = ev.trigger
      next if trig == 3 || trig == 4
      name = event_name(ev)
      gfx = ev.character_name.to_s
      invisible = gfx.empty? && ev.tile_id == 0
      one_time = codes.include?(123) || codes.include?(121) || codes.include?(214)
      gives = list.select { |c| [126, 127, 128].include?(c.code) && c.parameters[1] == 0 }.map { |c| thing_name(c.code, c.parameters) }.compact
      gold = list.select { |c| c.code == 125 && c.parameters[0] == 0 && c.parameters[1] == 0 }.inject(0) { |s, c| s + c.parameters[2] }
      gives << "#{gold} souls" if gold > 0
      enemy = gfx =~ ENEMY_GFX || name =~ ENEMY_NAME
      person = !enemy && gfx =~ PERSON_GFX
      choices = list.select { |c| c.code == 102 }.flat_map { |c| c.parameters[0] }.map(&:to_s)
      transfer = list.find { |c| c.code == 201 && c.parameters[0] == 0 }

      if !gives.empty? && one_time && !enemy && !person
        kind = gfx =~ /Chest/i ? :chest : (gfx =~ BODY || name =~ BODY || choices.any? { |t| t =~ /Search/i }) ? :body : :item
        lines = gives.uniq.map { |g| "- #{g}" }
        lines << "Nothing shows on the floor here; walk up to the spot and press the action key." if invisible
        out << Entry.new(kind, gives.first + (gives.size > 1 ? " +#{gives.size - 1}" : ""), ev.x, ev.y, lines, ev.id)
      elsif transfer && (invisible || name =~ SECRET) && !person && !edge?(ev.x, ev.y)
        dest = map_name(transfer.parameters[1])
        if trig == 0 && name =~ SECRET
          out << Entry.new(:hidden, "To #{dest}", ev.x, ev.y, ["Examine this spot (action key) to find a way to #{dest}."], ev.id)
        elsif trig == 0 && opt(:SHOW_EXITS)
          out << Entry.new(:exit, "To #{dest}", ev.x, ev.y, ["An exit you take with the action key; nothing marks it on the map.", "It may just be a door drawn into the wall."], ev.id)
        elsif wall?(ev.x, ev.y)
          out << Entry.new(:hidden, "To #{dest}", ev.x, ev.y, ["A passage hidden in the wall. Walk into it to reach #{dest}."], ev.id)
        end
      elsif name =~ SECRET && trig == 0 && one_time && !person
        out << Entry.new(:hidden, "Something hidden", ev.x, ev.y, ["Examine this spot (action key); something here opens up."], ev.id)
      elsif person && trig == 0 && opt(:SHOW_PEOPLE) && codes.include?(401) && list.any? { |c| c.code == 123 && c.parameters[1] == 0 }
        t = first_text(list)
        lines = ["Talking to them moves things along (new conversation)."]
        lines << "They have something for you: #{gives.uniq.join(', ')}." unless gives.empty?
        lines << "Starts with: \"#{t}\"" if t && !t.empty?
        out << Entry.new(:person, t && t.size <= 24 ? t : "Someone to talk to", ev.x, ev.y, lines, ev.id)
      end
    end
    # one entry for a row of identical spots (a wide hole, a long wall gap)
    out = out.each_with_object([]) do |e, kept|
      next if kept.any? { |k| k.kind == e.kind && k.title == e.title && (k.x - e.x).abs + (k.y - e.y).abs <= 2 }
      kept << e
    end
    px, py = $game_player.x, $game_player.y
    out.sort_by { |e| (e.x - px).abs + (e.y - py).abs }
  end

  # "12 right, 3 up"
  def self.direction(x, y)
    dx = x - $game_player.x
    dy = y - $game_player.y
    return "right where you are" if dx == 0 && dy == 0
    parts = []
    parts << "#{dx.abs} #{dx > 0 ? 'right' : 'left'}" if dx != 0
    parts << "#{dy.abs} #{dy > 0 ? 'down' : 'up'}" if dy != 0
    parts.join(", ") + " of you"
  end

  #--------------------------------------------------------------------------
  # The bouncing arrow
  #--------------------------------------------------------------------------
  def self.target;  @target; end
  def self.mark(x, y); @target = [$game_map.map_id, x, y]; end
  def self.clear_mark; @target = nil; end

  def self.marker_bitmap
    return @arrow if @arrow && !@arrow.disposed?
    @arrow = Bitmap.new(22, 16)
    dark = Color.new(40, 20, 0)
    gold = Color.new(255, 210, 60)
    16.times do |row|
      half = (16 - row) * 11 / 16
      @arrow.fill_rect(11 - half - 1, row, half * 2 + 2, 1, dark)
      @arrow.fill_rect(11 - half + 1, row, [half * 2 - 2, 0].max, 1, gold) if row < 14
    end
    @arrow
  end

  def self.open
    SceneManager.call(Scene_MapSecrets)
  end

  def self.poll_key
    down = ModTrackerUI.plain_press?(OPEN_KEY)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end
  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

class Scene_MapSecrets < Scene_TrackerBase
  def title
    n = MapSecrets.english($game_map.display_name)
    "Secrets: #{n.empty? ? 'this map' : n}"
  end
  def hint; MapSecrets.opt(:SHOW_MARKER) ? "Up/Down choose   Enter mark it on the map   Esc close" : "Up/Down choose   Esc close"; end

  def summary
    "#{(@found || []).size} found"
  end

  def reload
    @found = MapSecrets.scan
    super
  end

  def rows
    return [["Nothing left here.", nil, ModTrackerUI::GRAY, nil]] if @found.empty?
    @found.map do |e|
      label, color = MapSecrets::KINDS[e.kind]
      ["#{label}: #{e.title}", nil, color, e]
    end
  end

  def detail(r)
    e = r[3]
    return [[0, nil, "Nothing is waiting on this map: no unopened chests or items, hidden passages or new conversations that this can spot."]] unless e
    label, color = MapSecrets::KINDS[e.kind]
    l = [[0, :head, label]]
    l << [0, nil, "Where: #{MapSecrets.direction(e.x, e.y)} (tile #{e.x}, #{e.y})"]
    l << [0, nil, ""]
    e.lines.each { |t| l << [1, nil, t] }
    if MapSecrets.opt(:SHOW_MARKER)
      l << [0, nil, ""]
      l << [0, nil, "Press Enter to mark this spot with an arrow on the map.", ModTrackerUI::GRAY]
    end
    l
  end

  def on_ok(row)
    e = row[3]
    return unless e && MapSecrets.opt(:SHOW_MARKER)
    Sound.play_ok
    MapSecrets.mark(e.x, e.y)
    return_scene
  end
end

class Spriteset_Map
  alias mapsecrets_create_pictures create_pictures
  def create_pictures
    mapsecrets_create_pictures
    @mapsecrets_arrow = Sprite.new(@viewport2)
    @mapsecrets_arrow.bitmap = MapSecrets.marker_bitmap
    @mapsecrets_arrow.ox = 11
    @mapsecrets_arrow.oy = 16
    @mapsecrets_arrow.z = 9000
    @mapsecrets_arrow.visible = false
  end

  alias mapsecrets_dispose_pictures dispose_pictures
  def dispose_pictures
    mapsecrets_dispose_pictures
    @mapsecrets_arrow.dispose if @mapsecrets_arrow
  end

  alias mapsecrets_update update
  def update
    mapsecrets_update
    mapsecrets_update_arrow
  end

  def mapsecrets_update_arrow
    return unless @mapsecrets_arrow
    t = MapSecrets.target
    if t && t[0] != $game_map.map_id
      MapSecrets.clear_mark
      t = nil
    end
    if t && ($game_player.x - t[1]).abs + ($game_player.y - t[2]).abs <= 1
      MapSecrets.clear_mark
      t = nil
    end
    @mapsecrets_arrow.visible = !!t
    return unless t
    @mapsecrets_arrow.x = ($game_map.adjust_x(t[1]) * 32 + 16).round
    @mapsecrets_arrow.y = ($game_map.adjust_y(t[2]) * 32 - 4 + Math.sin(Graphics.frame_count / 8.0) * 4).round
  end
end

class << Input
  alias mapsecrets_input_update update
  def update
    mapsecrets_input_update
    MapSecrets.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias mapsecrets_update update
  def update
    mapsecrets_update
    mapsecrets_check_open
  end

  def mapsecrets_check_open
    return unless MapSecrets.requested?
    return if scene_changing?
    MapSecrets.clear_request
    return if $game_map.interpreter.running? || $game_message.busy?
    Sound.play_ok
    MapSecrets.open
  end
end
