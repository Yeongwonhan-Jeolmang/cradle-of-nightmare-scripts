#==============================================================================
# ** Route Finder                               Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Pick any boss, room or flower basket and it shows the way there, room
#    by room: from where you're standing, and from the nearest flower
#    basket you've unlocked.
#
#    The doors are read from the game's own events, and checked against
#    your save each time: a door that's still locked (a key you don't
#    have, a boss not beaten yet, a shortcut not opened from the other
#    side) is avoided when there's another way, and named when there
#    isn't.
#
#    Press Enter on a target to be guided there: a gold arrow points at
#    the next door in every room until you arrive. Enter on it again (or
#    on another target) changes or stops it.
#
#    Press R on the map to open it.
#
#  CONTROLS
#      Up/Down     choose              Left/Right   Bosses / Rooms / Baskets
#      Enter       guide me there      Q/W          scroll the route
#      Esc         close
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module RouteFinder
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================
  OPEN_KEY   = 0x52   # key that opens it (Windows key code); 0x52 = R, nil = no hotkey
  SHOW_ARROW = true   # false = Enter doesn't put an arrow over the next door
  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================
end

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
# ** Faster list and page for long screens (Route Finder, Bestiary)
#------------------------------------------------------------------------------
#  Same look as the tracker windows above, but only the rows and lines that
#  are on screen are drawn, so a list of 400 rooms or a 60-line route opens
#  and scrolls without a pause. Shared by the mods that use it: the first
#  one loaded defines it.
#==============================================================================
unless defined?(Window_FastList)
  class Window_FastList < Window_TrackerList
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

    # Only the rows that fit in the window (plus one partly shown).
    def draw_all_items
      first = top_row
      last = [first + page_row_max, item_max - 1].min
      (first..last).each { |i| draw_item(i) }
    end

    def rows=(r)
      @vtop = 0
      super
    end
  end

  class Window_FastText < Window_TrackerText
    attr_accessor :on_refresh   # called after each redraw (the Bestiary draws its picture there)
    def top; @top || 0; end
    def contents_height; height - standard_padding * 2; end
    def visible_lines; contents_height / LH + 1; end

    # Same wrapping as before, but a line that fits is measured once.
    def set(lines)
      b = contents
      @lines = []
      lines.each do |indent, mark, text, color|
        x = indent * 16 + (mark == true || mark == false ? 18 : 0)
        b.font.size = mark == :head ? 18 : 16
        w = contents_width - x - 4
        parts = text.to_s.empty? || b.text_size(text.to_s).width <= w ? [text.to_s] : ModTrackerUI.wrap(text, w, b)
        parts.each_with_index do |t, i|
          @lines << [indent, i == 0 ? mark : (mark == :head ? :head : nil), t, color, x]
        end
      end
      @top = 0
      refresh
    end

    def refresh
      contents.clear
      shown = @lines[@top || 0, visible_lines] || []
      shown.each_with_index do |(indent, mark, text, color, x), i|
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
      @on_refresh.call if @on_refresh
    end

    def scroll(d)
      max = [@lines.size - visible_lines + 1, 0].max
      t = [[(@top || 0) + d * 4, 0].max, max].min
      return if t == @top
      @top = t
      refresh
    end
  end

  # For a tracker screen: use the two windows above, and while Up/Down is
  # held, wait for the cursor to stop before building the right-hand page.
  module ModFastScene
    def start
      Scene_MenuBase.instance_method(:start).bind(self).call
      @tab = 0
      @header = Window_TrackerHeader.new
      y = @header.height
      @list = Window_FastList.new(0, y, self.class::LIST_W, Graphics.height - y)
      @text = Window_FastText.new(self.class::LIST_W, y, Graphics.width - self.class::LIST_W, Graphics.height - y)
      @list.set_handler(:cancel, method(:return_scene))
      @list.set_handler(:ok, method(:on_list_ok))
      @list.activate
      fast_windows_ready if respond_to?(:fast_windows_ready)
      reload
    end

    def update
      @held = Input.press?(:UP) || Input.press?(:DOWN) ? (@held || 0) + 1 : 0
      super
    end

    # A single press shows the page at once; only a held key (auto-repeat)
    # waits for the cursor to stop.
    def update_detail
      return if @last && @list.index != @last && (@held || 0) > 20
      super
    end
  end
end

#==============================================================================
# ** RouteFinder: the doors, read from the game's events (generated)
#==============================================================================
module RouteFinder
  # map id => [name, region, width, height]
  ROOMS = {
    2 => ["Yue's Apartment", "Ashen Ballroom & Home", 30, 18],
    3 => ["Bathroom", "Ashen Ballroom & Home", 20, 16],
    4 => ["Bathroom", "Ashen Ballroom & Home", 20, 20],
    5 => ["Basement", "Basement", 65, 35],
    6 => ["Underground Research Lab", "Abandoned Facility", 30, 30],
    7 => ["Empty Street", "Empty Street", 112, 72],
    8 => ["Hallway", "Ashen Ballroom & Home", 30, 60],
    9 => ["Nightglow Mines", "Nightglow Mines", 60, 55],
    10 => ["Warehouse", "Nightglow Mines", 22, 30],
    11 => ["Bygone Boudoir", "Ashen Ballroom & Home", 25, 20],
    12 => ["Train Station Lounge", "Eerie Street", 25, 18],
    14 => ["Storeroom", "Ashen Ballroom & Home", 20, 20],
    15 => ["Upper Hallway", "Ashen Ballroom & Home", 30, 35],
    17 => ["Phantoms of Her Tavern", "Suburban Cemetery & Outer Village", 35, 25],
    18 => ["Sewer", "Sulfur Pool of Corpses", 25, 20],
    19 => ["Interior Walkway F1", "Abandoned Facility", 40, 35],
    20 => ["Ashen Ballroom", "Ashen Ballroom & Home", 39, 39],
    21 => ["Balcony of Whispers", "Ashen Ballroom & Home", 21, 25],
    22 => ["Crevice", "Prologue", 20, 20],
    24 => ["Old Corner Store", "Empty Street", 30, 50],
    27 => ["Lunar Base", "Lunar Base", 30, 30],
    28 => ["Underground Research Lab", "Abandoned Facility", 44, 30],
    29 => ["Underground Research Lab", "Abandoned Facility", 80, 75],
    30 => ["Holding Cell", "Abandoned Facility", 20, 20],
    31 => ["Decrepit Atmosphere", "Ashen Ballroom & Home", 35, 35],
    33 => ["Cemetery of Coffins", "Cemetery of Coffins", 50, 75],
    35 => ["Cemetery of Coffins", "Cemetery of Coffins", 130, 80],
    36 => ["Sulfur Pool of Corpses", "Sulfur Pool of Corpses", 75, 55],
    37 => ["Antechamber of the Abyss", "Cemetery of Coffins", 65, 48],
    39 => ["Small Cemetery", "Suburban Cemetery & Outer Village", 50, 30],
    40 => ["Hidden Passage", "Suburban Cemetery & Outer Village", 55, 20],
    41 => ["Hidden Passage", "Suburban Cemetery & Outer Village", 35, 45],
    42 => ["Hidden Passage", "Suburban Cemetery & Outer Village", 28, 25],
    44 => ["Distant Thoughts", "Prologue", 50, 25],
    45 => ["Small Clinic", "Empty Street", 25, 20],
    46 => ["Washroom", "Empty Street", 20, 20],
    47 => ["Mainframe", "Eerie Street", 35, 35],
    48 => ["Volatiles Storage Area", "Abandoned Facility", 30, 36],
    49 => ["Corridor", "Abandoned Facility", 21, 34],
    50 => ["Water's Edge", "Suburban Cemetery & Outer Village", 32, 50],
    51 => ["Waterway", "Suburban Cemetery & Outer Village", 35, 60],
    52 => ["City of Unending Rain", "City of Unending Rain", 70, 45],
    53 => ["Interchange", "Abandoned Facility", 90, 50],
    54 => ["Holding Cell", "Abandoned Facility", 60, 45],
    55 => ["Cave Entrance", "Cemetery of Coffins", 35, 25],
    56 => ["Underground Train Station", "Abandoned Facility", 30, 30],
    57 => ["Secret Garden Sanctum", "Eerie Street", 25, 25],
    58 => ["Underground Research Lab", "Abandoned Facility", 45, 40],
    59 => ["Flowering Junction", "Abandoned Facility", 23, 20],
    60 => ["Storage Room", "Riverside of the Lost", 29, 27],
    61 => ["Ramshackle Shack", "Gallery", 40, 40],
    62 => ["Blocked Stairwell", "Ashen Ballroom & Home", 26, 25],
    63 => ["Storage Room", "Ashen Ballroom & Home", 26, 25],
    64 => ["Room No. 1", "Ashen Ballroom & Home", 26, 38],
    65 => ["Room No. 2", "Ashen Ballroom & Home", 26, 35],
    66 => ["Room No. 3", "Ashen Ballroom & Home", 28, 50],
    67 => ["Room No. 4", "Ashen Ballroom & Home", 30, 56],
    68 => ["Painted World", "Gallery", 40, 32],
    69 => ["Painted World", "Gallery", 35, 30],
    70 => ["Circuit Breaker Room", "Sulfur Pool of Corpses", 80, 25],
    71 => ["Sulfur Pool of Corpses", "Sulfur Pool of Corpses", 30, 20],
    72 => ["Sands of Buried Souls", "Suburban Cemetery & Outer Village", 50, 40],
    73 => ["Small Hut", "Suburban Cemetery & Outer Village", 22, 22],
    74 => ["Small Hut", "Suburban Cemetery & Outer Village", 22, 22],
    75 => ["Test Subject Mortuary", "Suburban Cemetery & Outer Village", 70, 50],
    76 => ["Small Mortuary", "Cemetery of Coffins", 35, 35],
    77 => ["Warm Room", "Eerie Street", 50, 60],
    78 => ["Massive Waterfall", "City of Unending Rain", 35, 50],
    79 => ["Diner", "Empty Street", 30, 30],
    81 => ["Darkness-Shrouded Roadway", "Nightglow Mines", 75, 35],
    82 => ["Ticketing Booth", "Eerie Street", 25, 25],
    85 => ["Residential Area", "Sulfur Pool of Corpses", 70, 31],
    86 => ["Sewer", "Sulfur Pool of Corpses", 25, 20],
    87 => ["Riverside of the Lost", "Riverside of the Lost", 78, 65],
    88 => ["Dirty Street", "Prologue", 25, 35],
    89 => ["Outer Mountain Village", "Suburban Cemetery & Outer Village", 120, 65],
    90 => ["Third Train", "Prologue", 52, 20],
    92 => ["Shallow Pond", "Empty Street", 52, 45],
    93 => ["Garden of Wondrous Herbs", "Suburban Cemetery & Outer Village", 45, 45],
    94 => ["Tainted Street", "Empty Street", 50, 60],
    95 => ["Exterior Walkway", "Abandoned Facility", 25, 25],
    99 => ["Big Public Bathroom", "Empty Street", 61, 81],
    100 => ["Side Room", "Empty Street", 52, 19],
    102 => ["Small Storeroom", "Suburban Cemetery & Outer Village", 45, 25],
    103 => ["Hunter's Abode", "Suburban Cemetery & Outer Village", 30, 30],
    104 => ["Dust-Covered Flowers", "Cemetery of Coffins", 22, 30],
    105 => ["Connected Building", "Abandoned Facility", 30, 30],
    106 => ["Front Entrance", "Empty Street", 31, 31],
    107 => ["Run-Down Apartment", "Empty Street", 60, 50],
    108 => ["Flower Shop", "Empty Street", 55, 40],
    109 => ["Flower Shop", "Empty Street", 30, 20],
    110 => ["Bathroom", "Ashen Ballroom & Home", 20, 20],
    111 => ["Hidden Room", "Ashen Ballroom & Home", 35, 20],
    112 => ["Elevator", "Ashen Ballroom & Home", 17, 120],
    113 => ["Hidden Room", "Ashen Ballroom & Home", 35, 20],
    114 => ["Staff Breakroom", "Empty Street", 40, 35],
    115 => ["Underground Residential Area", "Empty Street", 75, 55],
    116 => ["Riverfront Apartment", "Prologue", 46, 35],
    117 => ["Outhouse", "Suburban Cemetery & Outer Village", 25, 25],
    118 => ["Riverside of the Lost", "Riverside of the Lost", 60, 30],
    119 => ["Cave of R'lyeh", "Nightglow Mines", 35, 40],
    121 => ["Festering Ooze", "Nightglow Mines", 25, 35],
    122 => ["Deep-Sea City Prototype", "Nightglow Mines", 35, 30],
    123 => ["Deep-Sea City Prototype", "Nightglow Mines", 35, 25],
    124 => ["Furnace | A-33", "Empty Street", 50, 30],
    125 => ["Commercial Storage Area", "Empty Street", 75, 30],
    126 => ["Outer Mountain Village", "Suburban Cemetery & Outer Village", 120, 55],
    127 => ["Outsiders' Cemetery", "Suburban Cemetery & Outer Village", 30, 30],
    128 => ["First Train", "Eerie Street", 52, 20],
    129 => ["Ticketing Booth", "Eerie Street", 25, 25],
    130 => ["First Train", "Eerie Street", 52, 20],
    131 => ["Hidden Stairwell", "Eerie Street", 50, 50],
    132 => ["House of Affections", "Eerie Street", 35, 35],
    134 => ["Buried Stream of Souls", "Cemetery of Coffins", 50, 30],
    135 => ["Miscellaneous Storage Area", "Cemetery of Coffins", 30, 30],
    136 => ["Sewers", "Riverside of the Lost", 80, 50],
    137 => ["Den of the Rats", "Riverside of the Lost", 60, 50],
    138 => ["Sewer Entrance", "Riverside of the Lost", 25, 20],
    139 => ["Sewers", "Riverside of the Lost", 75, 45],
    140 => ["Sewers", "Riverside of the Lost", 70, 50],
    141 => ["Sewers", "Riverside of the Lost", 55, 45],
    142 => ["Sewer Flowerbed", "Riverside of the Lost", 35, 30],
    143 => ["Tainted Street", "Empty Street", 160, 80],
    146 => ["Small Backyard", "Suburban Cemetery & Outer Village", 32, 30],
    147 => ["Fissure's Abode", "Empty Street", 35, 20],
    148 => ["Lunar Observatory", "Vanishing Ruins", 35, 25],
    149 => ["Connected Building", "Abandoned Facility", 45, 25],
    150 => ["Small Test Site", "Abandoned Facility", 45, 45],
    151 => ["Messy Room", "Riverside of the Lost", 25, 25],
    152 => ["Underground Corridor", "Eerie Street", 30, 40],
    153 => ["Small Corridor", "Eerie Street", 25, 35],
    154 => ["Residential Area", "Empty Street", 60, 60],
    155 => ["Landing", "Eerie Street", 25, 25],
    156 => ["Mall Basement", "Eerie Street", 45, 45],
    158 => ["Staircase", "Empty Street", 40, 50],
    159 => ["Flowers Bloom Here", "Empty Street", 75, 70],
    160 => ["Gallery", "Gallery", 25, 25],
    161 => ["Beverage Shop", "Empty Street", 20, 20],
    162 => ["Club T.L.A.D", "Empty Street", 25, 45],
    163 => ["Stairway Entrance", "Empty Street", 35, 35],
    164 => ["LEVEL 1", "Abandoned Facility", 40, 40],
    165 => ["LEVEL 2", "Abandoned Facility", 40, 40],
    166 => ["LEVEL 3", "Abandoned Facility", 40, 40],
    167 => ["Mainframe", "Abandoned Facility", 25, 35],
    168 => ["Grand Assembly Stairway", "Empty Street", 40, 50],
    169 => ["Grand Assembly Stairway", "Empty Street", 35, 30],
    170 => ["Moongazing Platform", "Empty Street", 25, 25],
    171 => ["Garbage Pile", "Empty Street", 35, 25],
    172 => ["Narrow Passageway", "Empty Street", 30, 20],
    173 => ["Stairwell", "Empty Street", 20, 20],
    174 => ["House", "Empty Street", 45, 40],
    175 => ["Terrace of the Fallen Moon", "Empty Street", 31, 30],
    176 => ["Cold Moonlit Path", "Empty Street", 25, 35],
    177 => ["Hidden Room", "Empty Street", 25, 25],
    178 => ["City of Unending Rain", "City of Unending Rain", 50, 50],
    179 => ["Fisherman's House", "City of Unending Rain", 45, 45],
    180 => ["City of Unending Rain", "City of Unending Rain", 55, 40],
    181 => ["Warehouse", "City of Unending Rain", 25, 25],
    182 => ["Sulfur Pool of Corpses", "Sulfur Pool of Corpses", 50, 60],
    184 => ["Old City's Park", "Old City's Park", 24, 44],
    185 => ["Checkpoint", "Sulfur Pool of Corpses", 25, 25],
    186 => ["Underground Residential Area", "Empty Street", 60, 25],
    187 => ["Inspection Room No. 3", "Empty Street", 25, 20],
    188 => ["Stairwell", "Empty Street", 90, 25],
    189 => ["Flower-Filled Residence", "Empty Street", 25, 25],
    190 => ["Execution Grounds Entrance", "Eerie Street", 25, 25],
    191 => ["Dilapidated Foyer", "Eerie Street", 30, 30],
    192 => ["Mass Disposal Area", "Eerie Street", 65, 125],
    193 => ["Blood-Soaked Flowers", "Eerie Street", 25, 20],
    196 => ["Crematorium", "Eerie Street", 25, 25],
    197 => ["Nameless Graves", "Ashen Ballroom & Home", 30, 50],
    198 => ["Your Treasured Seaside", "Ashen Ballroom & Home", 20, 56],
    199 => ["Corridor", "Eerie Street", 70, 40],
    200 => ["Doll Shop", "Eerie Street", 80, 25],
    201 => ["Before Night Falls", "Eerie Street", 35, 25],
    202 => ["Premier's Chamber", "Eerie Street", 60, 35],
    203 => ["Remote Flowers", "Suburban Cemetery & Outer Village", 25, 25],
    204 => ["Foyer", "Eerie Street", 20, 30],
    205 => ["Underground Corridor", "Empty Street", 30, 38],
    206 => ["Scenic Shore", "Eerie Street", 20, 35],
    207 => ["Adult Shop", "Eerie Street", 34, 25],
    208 => ["Second Floor", "Eerie Street", 30, 20],
    209 => ["Ecological Zone", "Sulfur Pool of Corpses", 23, 30],
    210 => ["Memories from a Storm", "City of Unending Rain", 28, 30],
    211 => ["Coastal Vista", "Coastal Vista", 60, 45],
    212 => ["Absorption Device", "Lunar Base", 25, 25],
    213 => ["External Walkway", "Lunar Base", 30, 30],
    214 => ["Lobby", "Empty Street", 41, 40],
    215 => ["Atrium", "Lunar Base", 50, 50],
    216 => ["Painted World", "Gallery", 50, 50],
    217 => ["Conference Room", "Lunar Base", 25, 25],
    218 => ["Bridge of Buried Dreams", "Gallery", 30, 30],
    219 => ["Swarm of Flies", "Gallery", 25, 45],
    220 => ["Lake of Dyes", "Gallery", 27, 35],
    221 => ["Corridor", "Empty Street", 40, 25],
    223 => ["Secret Passage", "Empty Street", 23, 35],
    224 => ["Vanishing Ruins", "Vanishing Ruins", 30, 25],
    225 => ["Dark Gate", "Abandoned Facility", 25, 35],
    226 => ["Sewer", "Empty Street", 25, 25],
    227 => ["Observation Deck", "Vanishing Ruins", 30, 30],
    228 => ["Origin of Ruination", "Vanishing Ruins", 25, 25],
    229 => ["Vanishing Ruins", "Vanishing Ruins", 40, 42],
    230 => ["Corpse Storage", "Eerie Street", 25, 25],
    232 => ["The SkyWay", "Riverside of the Lost", 50, 25],
    233 => ["Crumbling Pathway", "Distant Land of The End", 30, 25],
    234 => ["City of Unending Rain", "City of Unending Rain", 60, 30],
    235 => ["The End", "Distant Land of The End", 35, 25],
    236 => ["Sunny Land of Affections", "Distant Land of The End", 35, 18],
    237 => ["Indigo Dreamscape", "Distant Land of The End", 25, 27],
    238 => ["The Old Sea", "Distant Land of The End", 35, 25],
    240 => ["Transit Corridor", "Sulfur Pool of Corpses", 25, 25],
    241 => ["Incubation Room", "Lunar Base", 25, 33],
    242 => ["Ancient Dark Gate Ruins", "Nightglow Mines", 45, 50],
    243 => ["Roaring Seaside", "City of Unending Rain", 35, 60],
    244 => ["Fisherman's House", "City of Unending Rain", 30, 30],
    245 => ["Reservoir", "City of Unending Rain", 25, 45],
    246 => ["Floor of Beasts", "Nightglow Mines", 85, 50],
    247 => ["Cold Room B2", "Basement", 40, 40],
    248 => ["Central Hall", "Lunar Base", 45, 50],
    249 => ["Flowering Coast", "Coastal Vista", 30, 31],
    250 => ["Luo-Qian's Labotory", "Vanishing Ruins", 25, 25],
    251 => ["Ambush Room", "Vanishing Ruins", 20, 20],
    252 => ["Rubble Pile", "Vanishing Ruins", 35, 35],
    253 => ["Small Ruins", "Vanishing Ruins", 20, 20],
    254 => ["Battlegrounds", "Vanishing Ruins", 35, 52],
    255 => ["Slaughter Ground", "Vanishing Ruins", 25, 35],
    256 => ["New Tianyan Science Museum", "Vanishing Ruins", 20, 26],
    257 => ["Gunpowder-Covered Street", "Vanishing Ruins", 35, 28],
    258 => ["Miller's Underground Clinic", "Empty Street", 25, 25],
    260 => ["Data Monitoring Room", "Lunar Base", 35, 70],
    261 => ["Fractured Space in Time", "Lunar Base", 25, 50],
    262 => ["Vertical Path", "Vanishing Ruins", 20, 25],
    263 => ["Control Room", "Lunar Base", 25, 35],
    264 => ["Sea of Stars", "Sea of Stars", 50, 35],
    265 => ["Stomach of a Dead Corpse", "Nightglow Mines", 25, 25],
    267 => ["Malpositioned Organ", "Nightglow Mines", 25, 25],
    268 => ["Operating Room", "Empty Street", 25, 25],
    269 => ["Cave of R'lyeh", "Nightglow Mines", 25, 25],
    270 => ["Silent Ground of Faint Light", "Nightglow Mines", 27, 28],
    271 => ["Hidden Current", "Nightglow Mines", 25, 25],
    272 => ["Outsider's Abode", "Nightglow Mines", 30, 25],
    273 => ["Narrow Alleyway", "Coastal Vista", 25, 25],
    274 => ["Alleyway", "Coastal Vista", 25, 25],
    275 => ["Distant End", "Distant Land of The End", 35, 35],
    276 => ["Ruins of The End", "Distant Land of The End", 35, 50],
    278 => ["Sunken Layer", "Distant Land of The End", 40, 85],
    279 => ["Beneath the Spiral of The End", "Distant Land of The End", 35, 50],
    280 => ["Underground Eternal Night", "Distant Land of The End", 35, 35],
    281 => ["Bar | ~COLORS~", "Gallery", 65, 35],
    282 => ["Suburban Cemetery", "Suburban Cemetery & Outer Village", 75, 32],
    283 => ["Storage Room No. 1", "Riverside of the Lost", 20, 20],
    284 => ["Fly King's Nest", "Gallery", 25, 25],
    285 => ["Silent Graveyard", "Gallery", 23, 25],
    286 => ["World's Scar", "Nightglow Mines", 35, 20],
    287 => ["Snow-Covered White Plum Palace", "Gallery", 30, 37],
    288 => ["White Plum Palace", "Gallery", 21, 50],
    289 => ["Town Square", "Gallery", 50, 55],
    290 => ["Further Down, \u25A0\u25A0", "Distant Land of The End", 20, 30],
    291 => ["Don't Look Down", "Gallery", 20, 60],
    292 => ["Absorption Device", "Gallery", 23, 20],
    293 => ["Lumberyard", "Gallery", 20, 20],
    294 => ["Train Station", "Empty Street", 24, 25],
    295 => ["Fallen Starscape", "Empty Street", 20, 40],
    296 => ["Station Work Area", "Empty Street", 20, 20],
    297 => ["Stagnant Street", "Empty Street", 35, 45],
    298 => ["Stagnant Street", "Empty Street", 25, 45],
    299 => ["Small Hideout", "Empty Street", 20, 35],
    300 => ["Far Street", "Empty Street", 40, 40],
    302 => ["Seemingly", "Empty Street", 20, 20],
    303 => ["Grand Cemetery of Coffins", "Cemetery of Coffins", 55, 55],
    304 => ["Scorching Illusion", "Cemetery of Coffins", 25, 25],
    305 => ["Realm of Tents", "Cemetery of Coffins", 90, 20],
    307 => ["Antechamber of the Abyss", "Cemetery of Coffins", 52, 35],
    308 => ["Poisoned Grounds", "Suburban Cemetery & Outer Village", 20, 30],
    309 => ["Secluded Alley", "Empty Street", 20, 20],
    310 => ["Shrouding Fog", "Empty Street", 25, 25],
    311 => ["Shrouding Fog", "Empty Street", 25, 35],
    312 => ["Fog of the Deceased", "Empty Street", 20, 20],
    313 => ["Town Center", "Eerie Street", 110, 60],
    314 => ["Small Plaza", "Eerie Street", 30, 30],
    315 => ["Rusting Garden", "Hell of Black Moths", 35, 35],
    316 => ["Hell of Black Moths", "Hell of Black Moths", 25, 25],
    317 => ["Derelict Foyer", "Hell of Black Moths", 35, 35],
    318 => ["Fractured Corridor", "Hell of Black Moths", 40, 38],
    319 => ["Seaside Fortress Basement", "Seaside Fortress Basement", 29, 30],
    320 => ["Storage Unit 9", "Vanishing Ruins", 20, 20],
    321 => ["Underground Club", "Vanishing Ruins", 30, 20],
    322 => ["Floor of Bone-Bound Insects", "Nightglow Mines", 55, 33],
    323 => ["Floor of Bone-Bound Insects", "Nightglow Mines", 55, 20],
    324 => ["Damp Ruins", "Nightglow Mines", 20, 35],
    325 => ["Still Cradle", "Nightglow Mines", 21, 18],
    326 => ["Cradle of the Depths", "Nightglow Mines", 75, 75],
    327 => ["Control Room", "Hell of Black Moths", 35, 35],
    328 => ["Artificial Human Testing Grounds", "Hell of Black Moths", 25, 25],
    329 => ["Whirlpool of Blood", "Hell of Black Moths", 25, 25],
    330 => ["Comms Station", "Hell of Black Moths", 31, 25],
    331 => ["Elevator Shaft", "Hell of Black Moths", 25, 75],
    332 => ["Broken Elevator", "Hell of Black Moths", 25, 25],
    333 => ["Checkpoint", "Hell of Black Moths", 25, 25],
    334 => ["Hidden Delivery Tunnel", "Hell of Black Moths", 20, 30],
    335 => ["Point of Miracles", "Hell of Black Moths", 35, 35],
    336 => ["Seaside Fortress", "Seaside Fortress Basement", 29, 35],
    337 => ["Doctrine No. 3 Zone", "Seaside Fortress Basement", 30, 30],
    338 => ["Sunken Floor", "Seaside Fortress Basement", 35, 45],
    339 => ["Piled Corpses Floor", "Seaside Fortress Basement", 25, 25],
    340 => ["Disposal Room", "Seaside Fortress Basement", 21, 25],
    341 => ["Muster Room", "Seaside Fortress Basement", 25, 25],
    342 => ["Security Station", "Seaside Fortress Basement", 30, 35],
    343 => ["Cracked Balcony", "Seaside Fortress Basement", 25, 22],
    344 => ["Hidden Alley", "Eerie Street", 50, 30],
    345 => ["Stairwell", "Eerie Street", 45, 65],
    346 => ["River Horizon", "Eerie Street", 25, 25],
    347 => ["Mountainside Village", "Suburban Cemetery & Outer Village", 45, 45],
    349 => ["Craggy Path", "Suburban Cemetery & Outer Village", 35, 35],
    350 => ["Foot of the Mountain", "Suburban Cemetery & Outer Village", 35, 32],
    351 => ["Underground Tunnel", "Suburban Cemetery & Outer Village", 30, 25],
    352 => ["Storeroom", "Suburban Cemetery & Outer Village", 22, 22],
    353 => ["Stone Quarry", "Suburban Cemetery & Outer Village", 20, 20],
    354 => ["Fungal Cave", "Suburban Cemetery & Outer Village", 25, 20],
    355 => ["Fungal Cave", "Suburban Cemetery & Outer Village", 20, 20],
    356 => ["Embryo Incubation Grounds", "Abandoned Facility", 38, 24],
    357 => ["Transit Room", "Abandoned Facility", 20, 20],
    358 => ["Illusory Hallway", "Abandoned Facility", 25, 25],
    359 => ["Transport Bay", "Abandoned Facility", 25, 25],
    360 => ["Small Bar", "Vanishing Ruins", 25, 25],
    361 => ["Break Room", "Lunar Base", 25, 25],
    362 => ["Third Train", "Abandoned Facility", 52, 20],
    363 => ["Fragment of Illusory Flowers", "Ashen Ballroom & Home", 20, 70],
    364 => ["Realm of Dark Thoughts", "Seaside Fortress Basement", 25, 41],
    366 => ["Where Black Mist Pervades", "Abandoned Facility", 21, 22],
    367 => ["Artificial Human Burial Ground", "Hell of Black Moths", 20, 20],
    369 => ["Distant Device", "Seaside Fortress Basement", 45, 35],
    371 => ["Dream of Eternal Descent", "Distant Land of The End", 30, 30],
    372 => ["Hazy Thoughts", "Prologue", 20, 20],
    373 => ["Unforeseen Underground Sea", "Nightglow Mines", 45, 45],
    374 => ["Delicate Arboress", "Nightglow Mines", 25, 20],
    375 => ["Stomach of the Corpse", "Nightglow Mines", 25, 25],
    376 => ["Vessel of an Old God", "Nightglow Mines", 29, 27],
    377 => ["Death of Calmane", "Gallery", 25, 25],
    378 => ["Eerie Street", "Eerie Street", 45, 45],
    379 => ["Blood-Soaked Extrusion Furnace", "Seaside Fortress Basement", 32, 32],
    380 => ["Twisting Belt", "Sea of Stars", 25, 25],
    381 => ["Interchange", "Distant Land of The End", 25, 25],
    382 => ["Flowing Corpses", "Distant Land of The End", 29, 30],
    383 => ["Land of the Fallen", "Distant Land of The End", 20, 22],
    384 => ["Secret Basement", "Empty Street", 20, 20],
    385 => ["Chaos of the Human Heart", "Gallery", 37, 40],
    386 => ["Secret Garden", "Gallery", 25, 25],
    387 => ["Your Lonely Sorrow", "Ashen Ballroom & Home", 20, 20],
    388 => ["Hideout", "Gallery", 20, 20],
    389 => ["Registration Counter", "Hell of Black Moths", 20, 20],
    390 => ["Rusting Garden", "Hell of Black Moths", 30, 30],
    391 => ["Edge of The End", "Hell of Black Moths", 30, 30],
    392 => ["Cobalt Cityscape", "Cobalt Cityscape", 25, 25],
    393 => ["Rift", "Cobalt Cityscape", 21, 21],
    394 => ["City of Gray Passages", "Cobalt Cityscape", 35, 40],
    395 => ["City of Gray Passages", "Cobalt Cityscape", 30, 22],
    396 => ["Misty Cobalt Light", "Cobalt Cityscape", 25, 25],
    397 => ["City of Gray Passages", "Cobalt Cityscape", 45, 34],
    398 => ["Year \u25A0\u25A0 Class \u25A0", "Cobalt Cityscape", 20, 25],
    399 => ["\u25A0\u25A0 High School | Field", "Cobalt Cityscape", 20, 20],
    400 => ["\u25A0\u25A0", "Cobalt Cityscape", 25, 25],
    401 => ["\u25A0\u25A0 | A Rainy Day", "Cobalt Cityscape", 25, 25],
    402 => ["When We're Together", "Cobalt Cityscape", 20, 20],
    403 => ["Balcony", "Cobalt Cityscape", 20, 20],
    404 => ["The Ascended One", "Distant Land of The End", 21, 21],
    405 => ["Inside the Twisting Belt", "Distant Land of The End", 25, 85],
    406 => ["Before Night Collapses", "Distant Land of The End", 25, 26],
    407 => ["Vision of White Light", "Distant Land of The End", 30, 40],
    408 => ["Falling Night", "Distant Land of The End", 20, 20],
    409 => ["Charred Human Grease", "Distant Land of The End", 25, 25],
    410 => ["I Love You, Even in the Mud", "Distant Land of The End", 25, 20],
    411 => ["Until Night Falls Once and For All", "Distant Land of The End", 25, 25],
    413 => ["Rose and Tar Aflame", "Distant Land of The End", 21, 20],
    419 => ["Atmosphere Monitoring Device", "Distant Land of The End", 23, 25],
    420 => ["Memory Complete", "Distant Land of The End", 25, 20],
    421 => ["Omen of Destruction", "Distant Land of The End", 25, 25],
    422 => ["Outfall Drain", "Suburban Cemetery & Outer Village", 25, 20],
    423 => ["Inverted Room \"Dark Room\"", "Seaside Fortress Basement", 25, 25],
    424 => ["Here I Shed My tears", "Eerie Street", 20, 20],
    425 => ["Tiny Garden", "Suburban Cemetery & Outer Village", 20, 20],
    426 => ["Gate of Hell", "Vanishing Ruins", 20, 20],
    427 => ["Cliff", "Hell of Black Moths", 20, 35],
    428 => ["Main Lobby", "Seaside Fortress Basement", 37, 20],
    429 => ["Sideways Escalator", "Seaside Fortress Basement", 40, 20],
    430 => ["Inverted Grounds", "Seaside Fortress Basement", 20, 35],
    431 => ["Collapsing Consultation Room", "Vanishing Ruins", 20, 20],
    432 => ["Dyeworks", "Gallery", 25, 25],
    433 => ["Dyeworks", "Gallery", 20, 20],
    434 => ["Tainted Street", "Empty Street", 75, 75],
    435 => ["Tainted Street", "Empty Street", 40, 30],
    436 => ["Embryo Incubation Grounds", "Abandoned Facility", 30, 35],
    437 => ["Embryo Incubation Grounds", "Abandoned Facility", 45, 36],
    438 => ["Ice Room", "Abandoned Facility", 20, 20],
    439 => ["Dim-Light Pasture", "Abandoned Facility", 20, 30],
    440 => ["Streets of a New City", "Distant Land of The End", 20, 20],
    441 => ["Imitating Humanity", "Cobalt Cityscape", 20, 20],
    442 => ["\u25A0\u25A0 Apartment", "Cobalt Cityscape", 46, 35],
    443 => ["\u25A0\u25A0 Street", "Cobalt Cityscape", 30, 30],
    444 => ["\u25A0\u25A0 Street", "Cobalt Cityscape", 30, 30],
    445 => ["\u25A0\u25A0\u25A0", "Cobalt Cityscape", 30, 18],
    446 => ["Membrane of Loneliness", "Cobalt Cityscape", 20, 20],
    447 => ["Frozen Depths", "Nightglow Mines", 20, 20],
    448 => ["Frozen Blood", "Nightglow Mines", 20, 20],
    451 => ["Strange Place", "City of Unending Rain", 25, 20],
  }

  # Regions in the order the story reaches them
  REGIONS = ["Prologue", "Ashen Ballroom & Home", "Basement", "Empty Street", "Cemetery of Coffins", "Suburban Cemetery & Outer Village", "Abandoned Facility", "Eerie Street", "Riverside of the Lost", "Nightglow Mines", "Old City's Park", "Sulfur Pool of Corpses", "City of Unending Rain", "Coastal Vista", "Gallery", "Hell of Black Moths", "Lunar Base", "Vanishing Ruins", "Cobalt Cityscape", "Seaside Fortress Basement", "Distant Land of The End", "Sea of Stars"]

  # Every door, ladder and passage: [map, event, x, y, pages]. Each page is
  # [page conditions, [[destination map, conditions around the transfer], ...]]
  # in the event's own page order, so the game's page rules can be applied.
  DOORS = [
    [2, 10, 8, 8, [[[], [[3, []]]]]],
    [2, 12, 23, 8, [[[], [[8, []]]]]],
    [2, 2, 5, 9, [[[], [[14, []]]]]],
    [2, 5, 14, 6, [[[], [[11, []]]]]],
    [3, 1, 11, 12, [[[], [[2, []]]]]],
    [3, 6, 6, 7, [[[], [[4, []]]], [[[:sw, 125]], [[110, []]]]]],
    [4, 5, 10, 8, [[[], []], [[[:ss, 4, 5, "A"]], []], [[[:ss, 4, 5, "B"]], []], [[[:ss, 4, 5, "C"]], []], [[[:ss, 4, 5, "D"]], [[110, []]]]]],
    [4, 6, 9, 14, [[[], [[3, []]]]]],
    [5, 4, 54, 11, [[[], [[14, []]]]]],
    [5, 15, 8, 11, [[[], [[59, []]]]]],
    [5, 21, 19, 18, [[[], [[247, []]]]]],
    [5, 1, 8, 10, [[[], [[59, []]]]]],
    [5, 12, 8, 12, [[[], [[59, []]]]]],
    [5, 6, 54, 12, [[[], [[14, []]]]]],
    [5, 30, 49, 6, [[[], [[14, []]]]]],
    [6, 15, 14, 24, [[[], [[437, []]]]]],
    [6, 23, 5, 14, [[[], [[29, []]]]]],
    [6, 10, 24, 14, [[[], [[28, []]]]]],
    [6, 9, 24, 13, [[[], [[28, []]]]]],
    [6, 21, 24, 15, [[[], [[28, []]]]]],
    [6, 33, 5, 13, [[[], [[29, []]]]]],
    [6, 34, 5, 15, [[[], [[29, []]]]]],
    [6, 12, 15, 24, [[[], [[437, []]]]]],
    [7, 2, 53, 40, [[[], [[8, []]]]]],
    [7, 12, 22, 33, [[[], [[108, []]]]]],
    [7, 132, 99, 11, [[[], [[99, []]]]]],
    [7, 112, 100, 11, [[[], [[99, []]]]]],
    [7, 215, 36, 32, [[[], [[109, []]]]]],
    [7, 285, 11, 63, [[[], [[114, []]]]]],
    [7, 43, 46, 60, [[[], [[115, []]]]]],
    [7, 44, 45, 60, [[[], [[115, []]]]]],
    [7, 45, 44, 60, [[[], [[115, []]]]]],
    [7, 1, 47, 60, [[[], [[115, []]]]]],
    [7, 42, 48, 60, [[[], [[115, []]]]]],
    [7, 58, 98, 11, [[[], [[99, []]]]]],
    [7, 59, 101, 11, [[[], [[99, []]]]]],
    [7, 16, 10, 33, [[[], [[94, []]]]]],
    [7, 316, 79, 33, [[[], [[309, []]]]]],
    [7, 324, 80, 33, [[[], [[309, []]]]]],
    [7, 435, 68, 49, [[[], []], [[[:sw, 73]], [[147, []]]]]],
    [7, 48, 59, 66, [[[], [[92, [[:item, 133]]]]]]],
    [7, 93, 33, 41, [[[], [[79, []]]]]],
    [7, 70, 75, 36, [[[], [[24, []]]]]],
    [7, 8, 0, 42, [[[], [[300, []]]]]],
    [7, 9, 0, 44, [[[], [[300, []]]]]],
    [7, 10, 0, 43, [[[], [[300, []]]]]],
    [7, 11, 37, 32, [[[], [[109, []]]]]],
    [7, 22, 110, 32, [[[], [[143, []]]]]],
    [7, 23, 110, 33, [[[], [[143, []]]]]],
    [7, 24, 110, 34, [[[], [[143, []]]]]],
    [7, 3, 54, 40, [[[], [[8, []]]]]],
    [7, 34, 3, 56, [[[], [[310, [[:item, 133]]]]], [[[:ss, 7, 34, "A"]], [[310, []]]]]],
    [7, 33, 4, 56, [[[], [[310, [[:item, 133]]]]], [[[:ss, 7, 33, "A"]], [[310, []]]]]],
    [7, 35, 5, 56, [[[], [[310, [[:item, 133]]]]], [[[:ss, 7, 35, "A"]], [[310, []]]]]],
    [8, 15, 14, 4, [[[], [[15, []]]]]],
    [8, 2, 14, 49, [[[], [[434, []]]]]],
    [8, 5, 10, 24, [[[], [[2, []]]]]],
    [8, 12, 10, 37, [[[], [[66, [[:item, 135]]]]], [[[:ss, 8, 12, "A"]], [[66, []]]]]],
    [8, 20, 18, 37, [[[], [[67, [[:item, 135]]]]], [[[:ss, 8, 20, "A"]], [[67, []]]]]],
    [8, 11, 18, 11, [[[], [[65, [[:item, 135]]]]], [[[:ss, 8, 11, "A"]], [[65, []]]]]],
    [8, 10, 10, 11, [[[], [[64, [[:item, 135]]]]], [[[:ss, 8, 10, "A"]], [[64, []]]]]],
    [8, 9, 18, 24, [[[], [[31, []]]]]],
    [8, 14, 13, 4, [[[], [[15, []]]]]],
    [8, 6, 12, 4, [[[], [[15, []]]]]],
    [8, 16, 15, 4, [[[], [[15, []]]]]],
    [8, 17, 16, 4, [[[], [[15, []]]]]],
    [8, 1, 13, 49, [[[], [[434, []]]]]],
    [8, 4, 12, 49, [[[], [[434, []]]]]],
    [8, 3, 15, 49, [[[], [[434, []]]]]],
    [8, 19, 16, 49, [[[], [[434, []]]]]],
    [9, 2, 24, 2, [[[], [[55, []]]]]],
    [9, 3, 25, 2, [[[], [[55, []]]]]],
    [9, 97, 25, 48, [[[], [[10, []]]]]],
    [9, 103, 26, 48, [[[], [[10, []]]]]],
    [9, 105, 24, 48, [[[], [[10, []]]]]],
    [9, 106, 27, 48, [[[], [[10, []]]]]],
    [10, 1, 10, 8, [[[], [[9, []]]]]],
    [10, 4, 11, 8, [[[], [[9, []]]]]],
    [10, 18, 10, 24, [[[], [[81, []]]]]],
    [10, 19, 11, 24, [[[], [[81, []]]]]],
    [11, 65, 12, 9, [[[], []], [[[:sw, 16]], [[2, []], [2, []]]]]],
    [11, 46, 12, 14, [[[], []], [[[:sw, 16]], [[20, []]]]]],
    [11, 17, 11, 14, [[[], []], [[[:sw, 16]], [[20, []]]]]],
    [11, 18, 13, 14, [[[], []], [[[:sw, 16]], [[20, []]]]]],
    [12, 20, 12, 14, [[[], [[378, []]]]]],
    [12, 21, 1, 9, [[[], [[206, []]]]]],
    [14, 1, 5, 10, [[[], []], [[[:ss, 14, 1, "A"]], [[5, []]]]]],
    [14, 6, 15, 10, [[[], [[2, []]]]]],
    [15, 2, 10, 14, [[[], [[62, []]]]]],
    [15, 14, 18, 14, [[[], [[63, []]]]]],
    [15, 9, 14, 23, [[[], [[8, []]]]]],
    [15, 8, 13, 23, [[[], [[8, []]]]]],
    [15, 7, 12, 23, [[[], [[8, []]]]]],
    [15, 10, 15, 23, [[[], [[8, []]]]]],
    [15, 12, 16, 23, [[[], [[8, []]]]]],
    [17, 3, 16, 17, [[[], [[72, []]]]]],
    [17, 4, 17, 17, [[[], [[72, []]]]]],
    [17, 5, 18, 17, [[[], [[72, []]]]]],
    [18, 26, 11, 8, [[[], [[85, []]]]]],
    [18, 27, 12, 8, [[[], [[85, []]]]]],
    [18, 28, 13, 8, [[[], [[85, []]]]]],
    [18, 30, 0, 10, [[[], [[86, []]]]]],
    [18, 31, 0, 11, [[[], [[86, []]]]]],
    [18, 32, 0, 12, [[[], [[86, []]]]]],
    [19, 42, 17, 7, [[[], [[59, []]]]]],
    [19, 43, 18, 7, [[[], [[59, []]]]]],
    [19, 44, 19, 7, [[[], [[59, []]]]]],
    [19, 46, 18, 25, [[[], [[436, []]]]]],
    [19, 20, 17, 25, [[[], [[436, []]]]]],
    [19, 21, 19, 25, [[[], [[436, []]]]]],
    [20, 1, 0, 6, [[[], []], [[[:ss, 20, 1, "A"]], [[11, [], 2]]], [[[:ss, 20, 1, "B"]], []], [[[:sw, 16]], []]]],
    [20, 4, 19, 33, [[[], [[21, []]]]]],
    [20, 24, 19, 15, [[[], [[11, []]]]]],
    [20, 16, 8, 23, [[[], [[197, []]]]]],
    [20, 14, 8, 22, [[[], [[197, []]]]]],
    [20, 21, 8, 24, [[[], [[197, []]]]]],
    [20, 15, 18, 33, [[[], [[21, []]]]]],
    [20, 6, 20, 33, [[[], [[21, []]]]]],
    [20, 8, 30, 23, [[[], [[198, []]]], [[[:sw, 261]], [[363, []]]]]],
    [20, 13, 30, 22, [[[], [[198, []]]], [[[:sw, 261]], [[363, []]]]]],
    [20, 5, 30, 24, [[[], [[198, []]]], [[[:sw, 261]], [[363, []]]]]],
    [21, 4, 10, 7, [[[], [[20, []]]]]],
    [21, 2, 9, 7, [[[], [[20, []]]]]],
    [21, 3, 11, 7, [[[], [[20, []]]]]],
    [22, 2, 9, 4, [[[], [[90, []]]]]],
    [24, 2, 12, 25, [[[], [[434, []]]]]],
    [27, 15, 15, 15, [[[], [[175, []]]]]],
    [27, 16, 14, 24, [[[], [[212, []]]]]],
    [27, 17, 15, 24, [[[], [[212, []]]]]],
    [27, 18, 16, 24, [[[], [[212, []]]]]],
    [27, 19, 15, 7, [[[], [[213, []]]]]],
    [27, 20, 14, 7, [[[], [[213, []]]]]],
    [27, 21, 13, 7, [[[], [[213, []]]]]],
    [27, 22, 12, 7, [[[], [[213, []]]]]],
    [27, 23, 16, 7, [[[], [[213, []]]]]],
    [27, 24, 17, 7, [[[], [[213, []]]]]],
    [27, 25, 18, 7, [[[], [[213, []]]]]],
    [27, 40, 8, 8, [[[], [[248, [[:item, 227]]]]]]],
    [28, 6, 7, 22, [[[], [[6, []]]]]],
    [28, 63, 33, 22, [[[], [[58, []]]]]],
    [28, 1, 7, 23, [[[], [[6, []]]]]],
    [28, 7, 7, 24, [[[], [[6, []]]]]],
    [28, 17, 33, 23, [[[], [[58, []]]]]],
    [28, 64, 33, 24, [[[], [[58, []]]]]],
    [28, 41, 25, 6, [[[], [[30, []]]]]],
    [28, 2, 14, 6, [[[], []], [[[:sw, 252]], [[359, []]]]]],
    [29, 1, 36, 18, [[[], [[48, []]]]]],
    [29, 2, 37, 18, [[[], [[48, []]]]]],
    [29, 8, 60, 34, [[[], [[6, []]]]]],
    [29, 55, 22, 40, [[[], [[439, []]]]]],
    [29, 10, 24, 3, [[[], [[49, []]]]]],
    [29, 66, 24, 18, [[[], [[299, []], [225, []]]]]],
    [29, 81, 45, 31, [[[], [[150, []]]]]],
    [29, 89, 44, 31, [[[], [[150, []]]]]],
    [29, 121, 46, 31, [[[], [[150, []]]]]],
    [29, 136, 56, 31, [[[], [[150, []]]]]],
    [29, 137, 54, 31, [[[], [[150, []]]]]],
    [29, 138, 55, 31, [[[], [[150, []]]]]],
    [29, 58, 60, 35, [[[], [[6, []]]]]],
    [29, 59, 60, 36, [[[], [[6, []]]]]],
    [29, 122, 40, 49, [[[], [[150, []]]]]],
    [29, 213, 39, 49, [[[], [[150, []]]]]],
    [29, 214, 41, 49, [[[], [[150, []]]]]],
    [29, 123, 51, 49, [[[], [[150, []]]]]],
    [29, 124, 52, 49, [[[], [[150, []]]]]],
    [29, 133, 53, 49, [[[], [[150, []]]]]],
    [29, 77, 21, 40, [[[], [[439, []]]]]],
    [29, 78, 20, 40, [[[], [[439, []]]]]],
    [29, 61, 23, 40, [[[], [[439, []]]]]],
    [29, 7, 23, 3, [[[], [[49, []]]]]],
    [29, 6, 22, 3, [[[], [[49, []]]]]],
    [29, 15, 25, 3, [[[], [[49, []]]]]],
    [29, 43, 26, 3, [[[], [[49, []]]]]],
    [30, 7, 9, 16, [[[], [[28, []]]]]],
    [31, 10, 11, 16, [[[], [[8, []]]]]],
    [33, 15, 14, 28, [[[], [[76, []]]]]],
    [33, 16, 15, 28, [[[], [[76, []]]]]],
    [33, 45, 29, 70, [[[], [[55, []]]]]],
    [33, 3, 35, 14, [[[], [[113, []]]]]],
    [33, 69, 12, 16, [[[], [[303, []]]]]],
    [33, 49, 12, 17, [[[], [[303, []]]]]],
    [33, 50, 12, 18, [[[], [[303, []]]]]],
    [33, 63, 45, 48, [[[[:sw, 57]], [[304, []]]]]],
    [33, 78, 28, 70, [[[], [[55, []]]]]],
    [33, 36, 30, 70, [[[], [[55, []]]]]],
    [35, 23, 114, 27, [[[], [[303, []]]]]],
    [35, 122, 66, 39, [[[], [[307, []]]]]],
    [35, 92, 66, 56, [[[], [[104, []]]]]],
    [35, 145, 83, 20, [[[], [[307, []]]]]],
    [35, 91, 65, 56, [[[], [[104, []]]]]],
    [35, 93, 67, 56, [[[], [[104, []]]]]],
    [36, 95, 39, 29, [[[], [[182, []]]]]],
    [36, 94, 39, 28, [[[], [[182, []]]]]],
    [36, 93, 39, 27, [[[], [[182, []]]]]],
    [36, 96, 16, 45, [[[], [[182, []]]]]],
    [36, 6, 6, 27, [[[], [[85, []]]]]],
    [36, 104, 5, 38, [[[], [[18, []]]]]],
    [36, 105, 5, 39, [[[], [[18, []]]]]],
    [36, 106, 5, 40, [[[], [[18, []]]]]],
    [36, 16, 6, 28, [[[], [[85, []]]]]],
    [36, 101, 6, 29, [[[], [[85, []]]]]],
    [37, 4, 26, 39, [[[], [[307, []]]]]],
    [37, 26, 25, 28, [[[[:sw, 119]], [[135, []]]]]],
    [37, 19, 26, 28, [[[[:sw, 119]], [[135, []]]]]],
    [37, 17, 27, 28, [[[[:sw, 119]], [[135, []]]]]],
    [37, 16, 28, 28, [[[[:sw, 119]], [[135, []]]]]],
    [37, 15, 25, 39, [[[], [[307, []]]]]],
    [37, 20, 27, 39, [[[], [[307, []]]]]],
    [37, 14, 28, 39, [[[], [[307, []]]]]],
    [39, 19, 32, 22, [[[], [[282, []]]]]],
    [39, 4, 32, 23, [[[], [[282, []]]]]],
    [39, 20, 32, 25, [[[], [[282, []]]]]],
    [39, 58, 32, 24, [[[], [[282, []]]]]],
    [40, 18, 7, 9, [[[], [[41, []]]]]],
    [40, 20, 7, 10, [[[], [[41, []]]]]],
    [40, 21, 7, 11, [[[], [[41, []]]]]],
    [40, 19, 7, 8, [[[], [[41, []]]]]],
    [40, 25, 44, 8, [[[], [[42, []]]]]],
    [40, 29, 44, 9, [[[], [[42, []]]]]],
    [40, 30, 44, 10, [[[], [[42, []]]]]],
    [40, 31, 44, 11, [[[], [[42, []]]]]],
    [41, 6, 23, 10, [[[], [[40, []]]]]],
    [41, 17, 14, 27, [[[], [[282, []]]]]],
    [42, 2, 5, 11, [[[], [[40, []]]]]],
    [42, 7, 13, 7, [[[], [[50, []]]]]],
    [44, 2, 6, 10, [[[], [[88, [], 2], [90, [], 2]]]]],
    [44, 1, 4, 10, [[[[:ss, 44, 1, "A"]], [[88, [], 2], [90, [], 2]]]]],
    [45, 1, 8, 15, [[[], [[143, []]]]]],
    [45, 7, 3, 9, [[[], []], [[[:sw, 45]], []], [[[:item, 139]], [[46, []]]]]],
    [45, 3, 20, 10, [[[], [[309, []]]]]],
    [45, 4, 20, 11, [[[], [[309, []]]]]],
    [46, 2, 12, 10, [[[], [[45, []]]]]],
    [47, 36, 16, 24, [[[], [[202, []]]]]],
    [47, 37, 17, 24, [[[], [[202, []]]]]],
    [47, 38, 18, 24, [[[], [[202, []]]]]],
    [48, 10, 11, 3, [[[], [[29, []]]]]],
    [48, 11, 12, 3, [[[], [[29, []]]]]],
    [48, 55, 26, 28, [[[], [[358, []]]]]],
    [49, 7, 10, 1, [[[], [[53, []]]]]],
    [49, 44, 10, 26, [[[], [[29, []]]]]],
    [49, 2, 9, 26, [[[], [[29, []]]]]],
    [49, 3, 8, 26, [[[], [[29, []]]]]],
    [49, 4, 11, 26, [[[], [[29, []]]]]],
    [49, 27, 12, 26, [[[], [[29, []]]]]],
    [49, 6, 9, 1, [[[], [[53, []]]]]],
    [49, 5, 8, 1, [[[], [[53, []]]]]],
    [49, 8, 11, 1, [[[], [[53, []]]]]],
    [49, 15, 12, 1, [[[], [[53, []]]]]],
    [50, 15, 14, 15, [[[], [[51, []]]]]],
    [50, 11, 15, 15, [[[], [[51, []]]]]],
    [50, 12, 16, 15, [[[], [[51, []]]]]],
    [50, 13, 17, 15, [[[], [[51, []]]]]],
    [50, 14, 18, 15, [[[], [[51, []]]]]],
    [50, 4, 16, 31, [[[], []], [[[:ss, 50, 4, "A"]], []], [[[:ss, 50, 4, "B"]], [[42, []]]], [[[:sw, 301]], [[42, []]]]]],
    [51, 62, 16, 40, [[[], [[50, []]]]]],
    [51, 69, 16, 17, [[[], [[422, []]]]]],
    [51, 13, 15, 17, [[[], [[422, []]]]]],
    [51, 14, 14, 17, [[[], [[422, []]]]]],
    [51, 16, 17, 17, [[[], [[422, []]]]]],
    [51, 18, 18, 17, [[[], [[422, []]]]]],
    [51, 19, 15, 40, [[[], [[50, []]]]]],
    [51, 20, 14, 40, [[[], [[50, []]]]]],
    [51, 21, 17, 40, [[[], [[50, []]]]]],
    [51, 22, 18, 40, [[[], [[50, []]]]]],
    [52, 52, 23, 8, [[[], [[422, []]]]]],
    [52, 124, 22, 26, [[[], [[178, []]]]]],
    [52, 123, 23, 26, [[[], [[178, []]]]]],
    [52, 125, 24, 26, [[[], [[178, []]]]]],
    [52, 135, 44, 37, [[[], [[181, []]]]]],
    [52, 136, 44, 38, [[[], [[181, []]]]]],
    [52, 137, 44, 39, [[[], [[181, []]]]]],
    [52, 24, 22, 8, [[[], [[422, []]]]]],
    [52, 53, 24, 8, [[[], [[422, []]]]]],
    [53, 38, 13, 31, [[[], [[49, []]]]]],
    [53, 41, 14, 14, [[[], [[54, []]]]]],
    [53, 2, 13, 14, [[[], [[54, []]]]]],
    [53, 15, 15, 14, [[[], [[54, []]]]]],
    [53, 45, 63, 13, [[[], [[167, []]]]]],
    [53, 46, 62, 13, [[[], [[167, []]]]]],
    [53, 47, 64, 13, [[[], [[167, []]]]]],
    [53, 37, 15, 31, [[[], [[49, []]]]]],
    [53, 39, 14, 31, [[[], [[49, []]]]]],
    [54, 16, 23, 19, [[[], [[53, []]]]]],
    [54, 23, 37, 10, [[[], []], [[[:var, 77, 2]], [[164, [[:vcmp, 77, 3, 0]]], [165, [[:vcmp, 77, 3, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 4, 0]]], [165, [[:vcmp, 77, 4, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 5, 0]]], [165, [[:vcmp, 77, 5, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, []], [165, [[:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]]]], [[[:var, 77, 2], [:ss, 54, 23, "A"]], [[164, [[:vcmp, 77, 3, 0]]], [165, [[:vcmp, 77, 3, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 4, 0]]], [165, [[:vcmp, 77, 4, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 5, 0]]], [165, [[:vcmp, 77, 5, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, []], [165, [[:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]]]], [[[:var, 77, 5]], []], [[[:var, 77, 7]], [[164, []], [165, []], [166, []]]], [[[:sw, 471]], []]]],
    [54, 15, 24, 19, [[[], [[53, []]]]]],
    [54, 14, 25, 19, [[[], [[53, []]]]]],
    [54, 36, 50, 3, [[[[:ss, 54, 36, "A"]], []], [[[:var, 77, 2], [:ss, 54, 36, "A"]], [[164, [[:vcmp, 77, 3, 0]]], [165, [[:vcmp, 77, 3, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 4, 0]]], [165, [[:vcmp, 77, 4, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 5, 0]]], [165, [[:vcmp, 77, 5, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, []], [165, [[:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]]]], [[[:var, 77, 2], [:ss, 54, 36, "A"]], [[164, [[:vcmp, 77, 3, 0]]], [165, [[:vcmp, 77, 3, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 4, 0]]], [165, [[:vcmp, 77, 4, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 5, 0]]], [165, [[:vcmp, 77, 5, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, []], [165, [[:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]]]], [[[:var, 77, 5], [:ss, 54, 36, "A"]], []], [[[:var, 77, 7], [:ss, 54, 36, "A"]], [[164, []], [165, []], [166, []]]]]],
    [54, 39, 38, 10, [[[], []], [[[:var, 77, 2]], [[164, [[:vcmp, 77, 3, 0]]], [165, [[:vcmp, 77, 3, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 4, 0]]], [165, [[:vcmp, 77, 4, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 5, 0]]], [165, [[:vcmp, 77, 5, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, []], [165, [[:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]]]], [[[:var, 77, 2], [:ss, 54, 39, "A"]], [[164, [[:vcmp, 77, 3, 0]]], [165, [[:vcmp, 77, 3, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 4, 0]]], [165, [[:vcmp, 77, 4, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, [[:vcmp, 77, 5, 0]]], [165, [[:vcmp, 77, 5, 0], [:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]], [164, []], [165, [[:vcmp, 77, 3, 1]]], [166, [[:vcmp, 77, 4, 1]]]]], [[[:var, 77, 5]], []], [[[:var, 77, 7]], [[164, []], [165, []], [166, []]]], [[[:sw, 471]], []]]],
    [55, 1, 17, 7, [[[], [[33, []]]]]],
    [55, 10, 17, 23, [[[], [[9, []]]]]],
    [55, 11, 16, 23, [[[], [[9, []]]]]],
    [55, 12, 15, 23, [[[], [[9, []]]]]],
    [55, 13, 18, 23, [[[], [[9, []]]]]],
    [55, 14, 19, 23, [[[], [[9, []]]]]],
    [55, 15, 20, 23, [[[], [[9, []]]]]],
    [56, 14, 23, 17, [[[], [[437, []]]]]],
    [56, 34, 14, 4, [[[], [[366, []]]]]],
    [57, 6, 12, 19, [[[], [[366, []]]]]],
    [57, 7, 11, 19, [[[], [[366, []]]]]],
    [57, 8, 13, 19, [[[], [[366, []]]]]],
    [58, 59, 7, 33, [[[], [[28, []]]]]],
    [58, 60, 7, 34, [[[], [[28, []]]]]],
    [58, 61, 7, 35, [[[], [[28, []]]]]],
    [59, 3, 16, 10, [[[], [[5, []]]]]],
    [59, 5, 11, 15, [[[], [[19, []]]]]],
    [59, 4, 10, 15, [[[], [[19, []]]]]],
    [59, 10, 9, 15, [[[], [[19, []]]]]],
    [59, 7, 10, 5, [[[], [[95, []]]]]],
    [59, 12, 9, 5, [[[], [[95, []]]]]],
    [59, 13, 11, 5, [[[], [[95, []]]]]],
    [59, 2, 16, 9, [[[], [[5, []]]]]],
    [60, 7, 14, 19, [[[], [[87, []]]]]],
    [60, 6, 13, 19, [[[], [[87, []]]]]],
    [60, 8, 15, 19, [[[], [[87, []]]]]],
    [61, 11, 24, 25, [[[], [[68, []]]]]],
    [62, 5, 19, 13, [[[], [[15, []]]]]],
    [63, 4, 4, 13, [[[], [[15, []]]]]],
    [64, 5, 18, 22, [[[], [[8, []]]]]],
    [65, 12, 4, 9, [[[], [[8, []]]]]],
    [66, 32, 19, 24, [[[], [[8, []]]]]],
    [67, 6, 3, 11, [[[], [[8, []]]]]],
    [68, 36, 19, 0, [[[], [[69, []]]]]],
    [68, 38, 20, 0, [[[], [[69, []]]]]],
    [68, 48, 31, 22, [[[], []], [[[:sw, 175]], [[377, []]]]]],
    [68, 35, 3, 19, [[[], [[61, []]]]]],
    [68, 53, 3, 20, [[[], [[61, []]]]]],
    [68, 54, 3, 21, [[[], [[61, []]]]]],
    [68, 62, 8, 18, [[[], []], [[[:sw, 77]], [[216, []]]]]],
    [68, 49, 32, 22, [[[], []], [[[:sw, 175]], [[377, []]]]]],
    [68, 37, 18, 0, [[[], [[69, []]]]]],
    [69, 16, 17, 29, [[[], [[68, []]]]]],
    [69, 30, 16, 8, [[[], [[216, []]]]]],
    [69, 29, 17, 8, [[[], [[216, []]]]]],
    [69, 31, 18, 8, [[[], [[216, []]]]]],
    [69, 15, 16, 29, [[[], [[68, []]]]]],
    [69, 17, 18, 29, [[[], [[68, []]]]]],
    [70, 10, 9, 18, [[[], [[182, []]]]]],
    [70, 11, 8, 18, [[[], [[182, []]]]]],
    [70, 16, 10, 18, [[[], [[182, []]]]]],
    [70, 25, 50, 15, [[[], [[85, []]]]]],
    [70, 31, 68, 16, [[[], [[209, []]]]]],
    [70, 7, 23, 24, [[[[:var, 79, 3]], [[71, []]]], [[[:sw, 430]], []], [[[:sw, 471]], []]]],
    [71, 1, 14, 10, [[[], []], [[[:var, 91, 1]], []], [[[:sw, 430]], [[70, [], 2]]]]],
    [72, 30, 37, 13, [[[], [[347, []]]]]],
    [72, 28, 37, 11, [[[], [[89, []]]]]],
    [72, 31, 37, 10, [[[], [[89, []]]]]],
    [72, 7, 8, 12, [[[], [[282, []]]]]],
    [72, 4, 25, 9, [[[], [[17, []]]]]],
    [72, 5, 26, 9, [[[], [[17, []]]]]],
    [72, 10, 8, 11, [[[], [[282, []]]]]],
    [72, 8, 8, 13, [[[], [[282, []]]]]],
    [72, 9, 8, 14, [[[], [[282, []]]]]],
    [72, 29, 37, 12, [[[], [[347, []]]]]],
    [72, 32, 37, 14, [[[], [[347, []]]]]],
    [72, 33, 37, 15, [[[], [[347, []]]]]],
    [72, 34, 37, 16, [[[], [[347, []]]]]],
    [73, 3, 11, 12, [[[], [[282, []]]]]],
    [73, 6, 12, 12, [[[], [[282, []]]]]],
    [74, 9, 10, 15, [[[], [[282, []]]]]],
    [75, 8, 7, 37, [[[], [[203, []]]]]],
    [75, 86, 13, 45, [[[], [[223, []]]]]],
    [75, 17, 9, 7, [[[], []], [[[:sw, 254]], [[359, []]]]]],
    [76, 22, 28, 29, [[[], [[33, []]]]]],
    [76, 21, 27, 29, [[[], [[33, []]]]]],
    [77, 6, 9, 12, [[[], [[199, []]]]]],
    [77, 7, 24, 12, [[[], [[199, []]]]]],
    [77, 8, 39, 12, [[[], [[199, []]]]]],
    [77, 9, 9, 30, [[[], [[199, []]]]]],
    [77, 10, 24, 30, [[[], [[199, []]]]]],
    [77, 11, 39, 30, [[[], [[199, []]]]]],
    [77, 12, 9, 48, [[[], [[199, []]]]]],
    [77, 13, 24, 48, [[[], [[199, []]]]]],
    [77, 14, 39, 48, [[[], [[199, []]]]]],
    [78, 35, 15, 3, [[[], [[178, []]]]]],
    [78, 34, 14, 3, [[[], [[178, []]]]]],
    [78, 36, 16, 3, [[[], [[178, []]]]]],
    [78, 65, 7, 38, [[[], [[211, []]]]]],
    [78, 58, 12, 14, [[[], [[211, []]]]]],
    [78, 66, 7, 33, [[[], [[245, []]]]]],
    [78, 67, 6, 33, [[[], [[245, []]]]]],
    [78, 69, 8, 33, [[[], [[245, []]]]]],
    [78, 60, 18, 14, [[[], [[211, []]]]]],
    [78, 59, 17, 14, [[[], [[211, []]]]]],
    [78, 57, 16, 14, [[[], [[211, []]]]]],
    [78, 44, 15, 14, [[[], [[211, []]]]]],
    [78, 56, 14, 14, [[[], [[211, []]]]]],
    [78, 47, 13, 14, [[[], [[211, []]]]]],
    [79, 13, 13, 22, [[[], [[434, []]]]]],
    [79, 9, 14, 22, [[[], [[434, []]]]]],
    [81, 27, 25, 8, [[[], [[10, []]]]]],
    [81, 32, 26, 8, [[[], [[10, []]]]]],
    [81, 66, 71, 10, [[[], [[87, []]]]]],
    [81, 28, 8, 10, [[[], [[303, []]]], [[[:sw, 41]], [[303, []]]]]],
    [81, 51, 71, 11, [[[], [[87, []]]]]],
    [81, 53, 71, 12, [[[], [[87, []]]]]],
    [81, 54, 71, 13, [[[], [[87, []]]]]],
    [81, 55, 71, 14, [[[], [[87, []]]]]],
    [81, 56, 71, 15, [[[], [[87, []]]]]],
    [81, 57, 71, 16, [[[], [[87, []]]]]],
    [81, 58, 71, 17, [[[], [[87, []]]]]],
    [81, 59, 71, 18, [[[], [[87, []]]]]],
    [81, 60, 71, 19, [[[], [[87, []]]]]],
    [81, 61, 71, 20, [[[], [[87, []]]]]],
    [81, 62, 71, 21, [[[], [[87, []]]]]],
    [81, 63, 71, 22, [[[], [[87, []]]]]],
    [81, 64, 71, 23, [[[], [[87, []]]]]],
    [81, 65, 71, 24, [[[], [[87, []]]]]],
    [81, 67, 71, 25, [[[], [[87, []]]]]],
    [82, 14, 12, 9, [[[], []], [[[:item, 132]], [[128, []]]]]],
    [82, 15, 12, 16, [[[], [[294, []]]]]],
    [82, 21, 13, 16, [[[], [[294, []]]]]],
    [82, 22, 13, 9, [[[], []], [[[:item, 132]], [[128, []]]]]],
    [85, 40, 18, 30, [[[], [[18, []]]]]],
    [85, 41, 19, 30, [[[], [[18, []]]]]],
    [85, 42, 20, 30, [[[], [[18, []]]]]],
    [85, 46, 19, 6, [[[], [[70, []]]]]],
    [85, 87, 32, 16, [[[], [[182, []]]]]],
    [85, 88, 32, 17, [[[], [[182, []]]]]],
    [85, 89, 32, 18, [[[], [[182, []]]]]],
    [85, 90, 32, 19, [[[], [[182, []]]]]],
    [86, 26, 24, 10, [[[], [[18, []]]]]],
    [86, 34, 24, 11, [[[], [[18, []]]]]],
    [86, 35, 24, 12, [[[], [[18, []]]]]],
    [86, 38, 0, 11, [[[], [[185, []]]]]],
    [86, 39, 0, 10, [[[], [[185, []]]]]],
    [86, 40, 0, 12, [[[], [[185, []]]]]],
    [87, 7, 0, 21, [[[], [[81, []]]]]],
    [87, 139, 77, 19, [[[], [[118, []]]]]],
    [87, 138, 77, 20, [[[], [[118, []]]]]],
    [87, 137, 77, 21, [[[], [[118, []]]]]],
    [87, 36, 77, 22, [[[], [[118, []]]]]],
    [87, 140, 77, 23, [[[], [[118, []]]]]],
    [87, 141, 77, 24, [[[], [[118, []]]]]],
    [87, 142, 77, 25, [[[], [[118, []]]]]],
    [87, 2, 51, 29, [[[], [[60, []]]]]],
    [87, 24, 46, 50, [[[], [[138, []]]]]],
    [87, 25, 58, 57, [[[], [[140, []]]]]],
    [87, 159, 16, 40, [[[], []], [[[:ss, 87, 159, "A"]], [[139, []]]], [[[:sw, 68]], [[139, []]]]]],
    [87, 8, 0, 22, [[[], [[81, []]]]]],
    [87, 188, 0, 23, [[[], [[81, []]]]]],
    [87, 21, 8, 40, [[[[:sw, 242]], [[346, []]]]]],
    [88, 2, 1, 0, [[[], []], [[[:ss, 88, 2, "A"]], []], [[[:sw, 62]], []], [[[:ss, 88, 2, "B"]], []], [[[:sw, 63]], [[116, [], 2]]]]],
    [89, 42, 48, 44, [[[], [[102, [[:item, 141]]]]]]],
    [89, 43, 49, 44, [[[], [[102, [[:item, 141]]]]]]],
    [89, 228, 58, 57, [[[], [[126, []]]]]],
    [89, 305, 68, 11, [[[], [[93, []]]]]],
    [89, 310, 67, 11, [[[], [[93, []]]]]],
    [89, 316, 65, 11, [[[], [[93, []]]]]],
    [89, 317, 69, 11, [[[], [[93, []]]]]],
    [89, 318, 70, 11, [[[], [[93, []]]]]],
    [89, 319, 71, 11, [[[], [[93, []]]]]],
    [89, 321, 72, 53, [[[], [[117, []]]]]],
    [89, 227, 57, 57, [[[], [[126, []]]]]],
    [89, 229, 59, 57, [[[], [[126, []]]]]],
    [89, 320, 73, 53, [[[], [[117, []]]]]],
    [89, 322, 74, 53, [[[], [[117, []]]]]],
    [89, 324, 75, 53, [[[], [[117, []]]]]],
    [89, 303, 16, 19, [[[], [[72, []]]]]],
    [89, 5, 16, 20, [[[], [[72, []]]]]],
    [89, 311, 16, 21, [[[], [[72, []]]]]],
    [89, 312, 16, 22, [[[], [[72, []]]]]],
    [89, 313, 16, 23, [[[], [[72, []]]]]],
    [89, 314, 16, 24, [[[], [[72, []]]]]],
    [89, 276, 66, 11, [[[], [[93, []]]]]],
    [90, 2, 12, 14, [[[], [[22, []]]]]],
    [90, 11, 41, 12, [[[], []], [[[:sw, 18]], [[20, []]]]]],
    [90, 10, 41, 11, [[[], []], [[[:sw, 18]], [[20, []]]]]],
    [90, 12, 41, 10, [[[], []], [[[:sw, 18]], [[20, []]]]]],
    [92, 11, 25, 18, [[[], [[124, []]]]]],
    [92, 8, 24, 0, [[[], [[311, []]]]]],
    [92, 10, 25, 0, [[[], [[311, []]]]]],
    [92, 9, 26, 0, [[[], [[311, []]]]]],
    [92, 15, 24, 18, [[[], [[124, []]]]]],
    [92, 20, 26, 18, [[[], [[124, []]]]]],
    [93, 3, 21, 35, [[[], [[350, []]]]]],
    [93, 12, 20, 35, [[[], [[350, []]]]]],
    [93, 15, 22, 35, [[[], [[350, []]]]]],
    [93, 16, 23, 35, [[[], [[350, []]]]]],
    [93, 17, 24, 35, [[[], [[350, []]]]]],
    [93, 13, 19, 35, [[[], [[350, []]]]]],
    [93, 14, 18, 35, [[[], [[350, []]]]]],
    [94, 144, 11, 42, [[[], [[294, []]]]]],
    [94, 64, 11, 53, [[[], [[7, []]]]]],
    [94, 103, 12, 42, [[[], [[294, []]]]]],
    [94, 141, 10, 42, [[[], [[294, []]]]]],
    [94, 3, 10, 53, [[[], [[7, []]]]]],
    [94, 4, 12, 53, [[[], [[7, []]]]]],
    [95, 11, 13, 20, [[[], [[59, []]]]]],
    [95, 12, 14, 20, [[[], [[59, []]]]]],
    [95, 13, 15, 20, [[[], [[59, []]]]]],
    [99, 27, 12, 43, [[[], [[434, []]]]]],
    [99, 115, 10, 37, [[[], [[100, []], [100, []]]]]],
    [99, 120, 50, 39, [[[], [[100, []]]]]],
    [99, 118, 50, 41, [[[], [[100, []]]]]],
    [99, 119, 50, 40, [[[], [[100, []]]]]],
    [99, 121, 50, 37, [[[], [[100, []]]]]],
    [99, 122, 50, 38, [[[], [[100, []]]]]],
    [99, 102, 41, 53, [[[], [[226, []]]]]],
    [99, 1, 13, 43, [[[], [[434, []]]]]],
    [99, 88, 10, 38, [[[], [[100, []], [100, []]]]]],
    [99, 89, 10, 39, [[[], [[100, []], [100, []]]]]],
    [99, 113, 10, 40, [[[], [[100, []], [100, []]]]]],
    [99, 114, 10, 41, [[[], [[100, []], [100, []]]]]],
    [100, 2, 17, 9, [[[], [[99, []]]]]],
    [100, 4, 34, 9, [[[], [[99, []]]]]],
    [100, 3, 17, 10, [[[], [[99, []]]]]],
    [100, 5, 34, 10, [[[], [[99, []]]]]],
    [102, 4, 15, 19, [[[], [[89, []]]]]],
    [102, 5, 16, 19, [[[], [[89, []]]]]],
    [103, 4, 8, 16, [[[], [[349, []]]]]],
    [103, 5, 9, 16, [[[], [[349, []]]]]],
    [104, 10, 10, 21, [[[], [[303, []]]]]],
    [104, 6, 10, 10, [[[], []], [[[:sw, 36]], [[35, []]]]]],
    [105, 2, 14, 20, [[[], [[356, []]]]]],
    [105, 17, 27, 15, [[[], [[149, []]]]]],
    [105, 14, 15, 20, [[[], [[356, []]]]]],
    [106, 11, 14, 5, [[[], [[107, []]]]]],
    [106, 12, 13, 5, [[[], [[107, []]]]]],
    [106, 13, 15, 5, [[[], [[107, []]]]]],
    [106, 14, 16, 5, [[[], [[107, []]]]]],
    [106, 15, 14, 14, [[[], [[435, []]]]]],
    [106, 16, 15, 14, [[[], [[435, []]]]]],
    [107, 8, 29, 11, [[[], [[106, []]]]]],
    [107, 9, 28, 11, [[[], [[106, []]]]]],
    [107, 10, 30, 11, [[[], [[106, []]]]]],
    [107, 11, 31, 11, [[[], [[106, []]]]]],
    [107, 47, 51, 11, [[[], [[435, []]]]]],
    [108, 74, 13, 32, [[[], [[434, []]]]]],
    [108, 104, 23, 7, [[[], [[109, []]]]]],
    [108, 105, 23, 8, [[[], [[109, []]]]]],
    [108, 115, 40, 7, [[[], [[223, []]]]]],
    [109, 6, 5, 10, [[[], [[108, []]]]]],
    [109, 14, 20, 16, [[[], [[434, []]]]]],
    [109, 7, 5, 11, [[[], [[108, []]]]]],
    [110, 1, 9, 14, [[[], [[3, []]]]]],
    [110, 5, 10, 7, [[[], [[111, []]]]]],
    [111, 2, 15, 6, [[[], []], [[[:sw, 123]], [[112, []]]]]],
    [111, 3, 15, 14, [[[], [[110, []]]]]],
    [112, 1, 15, 1, [[[[:sw, 123]], [[113, [], 2]]]]],
    [112, 4, 14, 1, [[[[:sw, 124]], [[111, [], 2]]]]],
    [113, 2, 15, 6, [[[], []], [[[:sw, 124]], [[112, []]]]]],
    [113, 14, 15, 14, [[[], [[33, []]]]]],
    [114, 22, 13, 6, [[[], [[7, []]]]]],
    [114, 27, 23, 16, [[[], [[115, []]]]]],
    [114, 26, 23, 15, [[[], [[115, []]]]]],
    [114, 33, 13, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 25, 12, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 19, 11, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 17, 10, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 16, 9, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 35, 14, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 37, 15, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 38, 16, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 39, 17, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 40, 18, 24, [[[], []], [[[:sw, 137]], [[124, []]]]]],
    [114, 21, 12, 6, [[[], [[7, []]]]]],
    [114, 23, 14, 6, [[[], [[7, []]]]]],
    [114, 24, 15, 6, [[[], [[7, []]]]]],
    [115, 9, 6, 17, [[[], [[114, []]]]]],
    [115, 10, 6, 18, [[[], [[114, []]]]]],
    [115, 2, 24, 7, [[[], [[147, []]]]]],
    [115, 71, 16, 3, [[[], [[434, []]]]]],
    [115, 99, 49, 40, [[[], [[214, []]]]]],
    [115, 100, 48, 40, [[[], [[214, []]]]]],
    [115, 101, 50, 40, [[[], [[214, []]]]]],
    [115, 107, 44, 6, [[[], [[187, []]]]]],
    [115, 70, 15, 3, [[[], [[434, []]]]]],
    [115, 5, 14, 3, [[[], [[434, []]]]]],
    [115, 72, 17, 3, [[[], [[434, []]]]]],
    [115, 73, 18, 3, [[[], [[434, []]]]]],
    [116, 1, 3, 1, [[[], []], [[[:ss, 116, 1, "A"]], []], [[[:ss, 116, 1, "B"]], [[90, [], 2]]]]],
    [117, 11, 11, 13, [[[], [[126, []]]]]],
    [117, 16, 12, 13, [[[], [[126, []]]]]],
    [117, 17, 13, 13, [[[], [[126, []]]]]],
    [117, 4, 15, 4, [[[], [[89, []]]]]],
    [118, 44, 37, 17, [[[], [[87, []]]]]],
    [118, 45, 37, 18, [[[], [[87, []]]]]],
    [118, 46, 37, 19, [[[], [[87, []]]]]],
    [118, 47, 37, 16, [[[], [[87, []]]]]],
    [118, 48, 37, 15, [[[], [[87, []]]]]],
    [118, 49, 37, 14, [[[], [[87, []]]]]],
    [118, 50, 37, 13, [[[], [[87, []]]]]],
    [118, 56, 14, 13, [[[], [[232, [[:item, 166], [:vcmp, 1, 4, 1]]]]], [[[:sw, 186]], []]]],
    [118, 82, 0, 13, [[[], [[87, []]]]]],
    [118, 83, 0, 14, [[[], [[87, []]]]]],
    [118, 100, 0, 15, [[[], [[87, []]]]]],
    [118, 101, 0, 16, [[[], [[87, []]]]]],
    [118, 102, 0, 17, [[[], [[87, []]]]]],
    [118, 126, 0, 18, [[[], [[87, []]]]]],
    [118, 127, 0, 19, [[[], [[87, []]]]]],
    [119, 64, 18, 31, [[[], [[373, []]]]]],
    [119, 57, 15, 20, [[[], [[373, []]]]]],
    [121, 18, 12, 26, [[[], []], [[[:sw, 571]], [[375, [], 2]]]]],
    [121, 19, 12, 24, [[[], []], [[[:sw, 571]], [[375, []]]]]],
    [121, 28, 11, 1, [[[], [[269, []]]]]],
    [121, 29, 12, 1, [[[], [[269, []]]]]],
    [121, 30, 13, 1, [[[], [[269, []]]]]],
    [121, 53, 12, 4, [[[], [[373, []]]]]],
    [122, 2, 16, 5, [[[], [[124, []]]]]],
    [122, 9, 16, 25, [[[], [[123, []]]]]],
    [122, 10, 17, 25, [[[], [[123, []]]]]],
    [122, 3, 17, 5, [[[], [[124, []]]]]],
    [123, 7, 11, 6, [[[], [[122, []]]]]],
    [123, 8, 12, 6, [[[], [[122, []]]]]],
    [123, 10, 12, 17, [[[], [[373, []]]]]],
    [123, 9, 11, 17, [[[], [[373, []]]]]],
    [124, 11, 23, 18, [[[], [[122, []]]]]],
    [124, 12, 24, 18, [[[], [[122, []]]]]],
    [124, 24, 36, 5, [[[], [[114, []]]], [[[:ss, 124, 24, "A"]], [[114, []]]]]],
    [125, 12, 13, 21, [[[], [[298, []]]]]],
    [125, 25, 50, 14, [[[], [[205, []]]]]],
    [126, 209, 72, 31, [[[], [[117, []]]]]],
    [126, 181, 35, 15, [[[], [[103, []]]]]],
    [126, 158, 16, 40, [[[], [[146, []]]]]],
    [126, 164, 16, 41, [[[], [[146, []]]]]],
    [126, 175, 16, 39, [[[], [[146, []]]]]],
    [126, 176, 58, 12, [[[], [[89, []]]]]],
    [126, 177, 57, 12, [[[], [[89, []]]]]],
    [126, 178, 59, 12, [[[], [[89, []]]]]],
    [126, 37, 48, 16, [[[], [[203, []]]]]],
    [126, 38, 49, 16, [[[], [[203, []]]]]],
    [127, 29, 14, 8, [[[], [[282, []]]]]],
    [127, 30, 15, 8, [[[], [[282, []]]]]],
    [128, 12, 9, 3, [[[], [[129, [], 2]]]]],
    [129, 14, 12, 9, [[[], []], [[[:item, 132]], [[130, []]]]]],
    [129, 22, 13, 16, [[[], [[378, []]]]]],
    [129, 15, 13, 9, [[[], []], [[[:item, 132]], [[130, []]]]]],
    [129, 21, 12, 16, [[[], [[378, []]]]]],
    [130, 12, 9, 3, [[[], [[82, [], 2]]]]],
    [131, 1, 28, 15, [[[], [[132, []]]]]],
    [131, 30, 22, 41, [[[], [[345, []]]]]],
    [132, 6, 18, 18, [[[], [[131, []]]]]],
    [134, 25, 23, 23, [[[], [[135, []]]]]],
    [134, 26, 22, 23, [[[], [[135, []]]]]],
    [134, 27, 24, 23, [[[], [[135, []]]]]],
    [135, 1, 14, 10, [[[], [[134, []]]]]],
    [135, 17, 14, 26, [[[], [[37, []]]]]],
    [135, 18, 13, 26, [[[], [[37, []]]]]],
    [135, 19, 15, 26, [[[], [[37, []]]]]],
    [136, 78, 9, 16, [[[], [[139, []]]]]],
    [136, 83, 60, 38, [[[], [[283, []]]]]],
    [136, 101, 50, 10, [[[], [[138, []]]]]],
    [136, 102, 50, 9, [[[], [[138, []]]]]],
    [136, 103, 50, 8, [[[], [[138, []]]]]],
    [136, 41, 9, 31, [[[], [[139, []]]]]],
    [136, 28, 9, 30, [[[], [[139, []]]]]],
    [136, 29, 9, 32, [[[], [[139, []]]]]],
    [136, 42, 60, 37, [[[], [[283, []]]]]],
    [136, 46, 60, 39, [[[], [[283, []]]]]],
    [136, 79, 9, 17, [[[], [[139, []]]]]],
    [136, 77, 9, 15, [[[], [[139, []]]]]],
    [137, 11, 40, 17, [[[], [[151, []]]]]],
    [137, 16, 40, 35, [[[], [[140, []]]]]],
    [137, 14, 39, 35, [[[], [[140, []]]]]],
    [137, 15, 38, 35, [[[], [[140, []]]]]],
    [137, 17, 41, 35, [[[], [[140, []]]]]],
    [137, 18, 42, 35, [[[], [[140, []]]]]],
    [138, 1, 13, 0, [[[], [[87, []]]]]],
    [138, 7, 8, 11, [[[], [[136, []]]]]],
    [138, 8, 8, 12, [[[], [[136, []]]]]],
    [138, 9, 18, 11, [[[], [[140, [[:item, 140]]]]], [[[:ss, 138, 9, "A"]], [[140, []]]]]],
    [138, 10, 18, 12, [[[], [[140, [[:item, 140]]]]], [[[:ss, 138, 10, "A"]], [[140, []]]]]],
    [139, 10, 35, 11, [[[], [[136, []]]]]],
    [139, 11, 35, 12, [[[], [[136, []]]]]],
    [139, 12, 35, 13, [[[], [[136, []]]]]],
    [139, 82, 23, 6, [[[], [[87, []]]], [[[:sw, 68]], [[87, []]]]]],
    [139, 9, 35, 29, [[[], [[136, []]]]]],
    [139, 48, 35, 30, [[[], [[136, []]]]]],
    [139, 49, 35, 31, [[[], [[136, []]]]]],
    [140, 22, 7, 17, [[[], [[138, [[:item, 140]]]]], [[[:ss, 140, 22, "A"]], [[138, []]]]]],
    [140, 24, 25, 38, [[[], [[141, []]]]]],
    [140, 25, 24, 38, [[[], [[141, []]]]]],
    [140, 26, 23, 38, [[[], [[141, []]]]]],
    [140, 27, 32, 38, [[[], [[141, []]]]]],
    [140, 28, 33, 38, [[[], [[141, []]]]]],
    [140, 29, 34, 38, [[[], [[141, []]]]]],
    [140, 70, 56, 7, [[[], [[137, []]]]]],
    [140, 71, 57, 7, [[[], [[137, []]]]]],
    [140, 72, 58, 7, [[[], [[137, []]]]]],
    [140, 82, 38, 10, [[[], [[87, []]]]]],
    [140, 23, 7, 18, [[[], [[138, [[:item, 140]]]]], [[[:ss, 140, 23, "A"]], [[138, []]]]]],
    [140, 21, 7, 16, [[[], [[138, [[:item, 140]]]]], [[[:ss, 140, 21, "A"]], [[138, []]]]]],
    [141, 6, 21, 14, [[[], [[140, []]]]]],
    [141, 7, 22, 14, [[[], [[140, []]]]]],
    [141, 8, 23, 14, [[[], [[140, []]]]]],
    [141, 9, 30, 14, [[[], [[140, []]]]]],
    [141, 10, 31, 14, [[[], [[140, []]]]]],
    [141, 11, 32, 14, [[[], [[140, []]]]]],
    [141, 21, 43, 28, [[[], [[142, []]]]]],
    [141, 20, 43, 27, [[[], [[142, []]]]]],
    [141, 22, 43, 29, [[[], [[142, []]]]]],
    [142, 1, 6, 15, [[[], [[141, []]]]]],
    [142, 2, 6, 16, [[[], [[141, []]]]]],
    [142, 3, 6, 17, [[[], [[141, []]]]]],
    [143, 377, 27, 55, [[[], [[45, []]]]]],
    [143, 210, 100, 35, [[[], [[106, []]]]]],
    [143, 211, 101, 35, [[[], [[106, []]]]]],
    [143, 9, 82, 40, [[[], [[7, []]]]]],
    [143, 8, 82, 41, [[[], [[7, []]]]]],
    [143, 47, 82, 42, [[[], [[7, []]]]]],
    [143, 11, 82, 43, [[[], [[7, []]]]]],
    [143, 68, 117, 26, [[[], [[302, []]]]]],
    [143, 69, 116, 26, [[[], [[302, []]]]]],
    [143, 70, 115, 26, [[[], [[302, []]]]]],
    [143, 71, 118, 26, [[[], [[302, []]]]]],
    [143, 72, 119, 26, [[[], [[302, []]]]]],
    [143, 57, 28, 55, [[[], [[45, []]]]]],
    [146, 12, 23, 14, [[[], [[126, []]]]]],
    [146, 13, 23, 13, [[[], [[126, []]]]]],
    [146, 14, 23, 15, [[[], [[126, []]]]]],
    [146, 15, 23, 16, [[[], [[126, []]]]]],
    [146, 16, 23, 17, [[[], [[126, []]]]]],
    [146, 17, 23, 18, [[[], [[126, []]]]]],
    [146, 18, 23, 19, [[[], [[126, []]]]]],
    [147, 3, 9, 13, [[[], [[115, []]]]]],
    [147, 14, 25, 0, [[[], [[434, []]]]]],
    [148, 12, 12, 22, [[[], [[366, []]]]]],
    [148, 13, 13, 22, [[[], [[366, []]]]]],
    [148, 14, 14, 22, [[[], [[366, []]]]]],
    [149, 29, 9, 15, [[[], [[105, []]]]]],
    [149, 16, 32, 13, [[[], [[436, []]]]]],
    [149, 19, 32, 12, [[[], [[436, []]]]]],
    [149, 2, 32, 14, [[[], [[436, []]]]]],
    [149, 21, 32, 15, [[[], [[436, []]]]]],
    [149, 22, 32, 16, [[[], [[436, []]]]]],
    [149, 23, 32, 17, [[[], [[436, []]]]]],
    [149, 24, 32, 18, [[[], [[436, []]]]]],
    [150, 22, 10, 16, [[[], [[29, []]]]]],
    [150, 23, 9, 16, [[[], [[29, []]]]]],
    [150, 24, 11, 16, [[[], [[29, []]]]]],
    [150, 25, 25, 16, [[[], [[29, []]]]]],
    [150, 26, 26, 16, [[[], [[29, []]]]]],
    [150, 27, 27, 16, [[[], [[29, []]]]]],
    [150, 28, 10, 32, [[[], [[29, []]]]]],
    [150, 37, 26, 32, [[[], [[29, []]]]]],
    [150, 29, 9, 32, [[[], [[29, []]]]]],
    [150, 30, 11, 32, [[[], [[29, []]]]]],
    [150, 38, 25, 32, [[[], [[29, []]]]]],
    [150, 39, 27, 32, [[[], [[29, []]]]]],
    [151, 6, 12, 15, [[[], [[137, []]]]]],
    [151, 7, 10, 6, [[[], [[182, []]]]]],
    [152, 30, 15, 31, [[[], [[344, []]]]]],
    [153, 17, 12, 5, [[[], [[313, []]]]]],
    [153, 18, 12, 27, [[[], [[313, []]]]]],
    [153, 19, 11, 27, [[[], [[313, []]]]]],
    [153, 20, 10, 27, [[[], [[313, []]]]]],
    [153, 21, 13, 27, [[[], [[313, []]]]]],
    [153, 22, 14, 27, [[[], [[313, []]]]]],
    [154, 32, 33, 49, [[[], [[158, []]]]]],
    [154, 33, 32, 49, [[[], [[158, []]]]]],
    [154, 34, 34, 49, [[[], [[158, []]]]]],
    [154, 44, 35, 27, [[[], [[161, []]]]]],
    [154, 45, 36, 27, [[[], [[161, []]]]]],
    [154, 39, 43, 13, [[[], [[162, []]]]]],
    [154, 54, 52, 15, [[[], [[163, []]]]]],
    [154, 55, 52, 14, [[[], [[163, []]]]]],
    [154, 56, 52, 16, [[[], [[163, []]]]]],
    [154, 57, 52, 17, [[[], [[163, []]]]]],
    [154, 52, 8, 14, [[[], [[302, []]]]]],
    [154, 51, 8, 15, [[[], [[302, []]]]]],
    [154, 50, 8, 16, [[[], [[302, []]]]]],
    [154, 48, 8, 17, [[[], [[302, []]]]]],
    [155, 4, 15, 17, [[[], [[313, []]]]]],
    [155, 10, 6, 17, [[[], [[344, []]]]]],
    [155, 5, 17, 8, [[[], [[345, []]]]]],
    [155, 9, 12, 8, [[[], [[345, []]]]]],
    [155, 3, 7, 17, [[[], [[344, []]]]]],
    [156, 17, 19, 27, [[[], [[313, []]]]]],
    [156, 16, 18, 27, [[[], [[313, []]]]]],
    [156, 18, 20, 27, [[[], [[313, []]]]]],
    [158, 11, 17, 3, [[[], [[154, []]]]]],
    [158, 12, 18, 3, [[[], [[154, []]]]]],
    [158, 13, 19, 3, [[[], [[154, []]]]]],
    [158, 53, 18, 41, [[[], [[159, []]]]]],
    [158, 54, 17, 41, [[[], [[159, []]]]]],
    [158, 55, 16, 41, [[[], [[159, []]]]]],
    [158, 56, 15, 41, [[[], [[159, []]]]]],
    [158, 57, 14, 41, [[[], [[159, []]]]]],
    [158, 58, 19, 41, [[[], [[159, []]]]]],
    [158, 59, 20, 41, [[[], [[159, []]]]]],
    [158, 60, 21, 41, [[[], [[159, []]]]]],
    [158, 61, 22, 41, [[[], [[159, []]]]]],
    [159, 8, 35, 8, [[[], [[158, []]]]]],
    [159, 9, 34, 8, [[[], [[158, []]]]]],
    [159, 10, 33, 8, [[[], [[158, []]]]]],
    [159, 11, 32, 8, [[[], [[158, []]]]]],
    [159, 12, 31, 8, [[[], [[158, []]]]]],
    [159, 13, 36, 8, [[[], [[158, []]]]]],
    [159, 14, 37, 8, [[[], [[158, []]]]]],
    [159, 15, 38, 8, [[[], [[158, []]]]]],
    [159, 16, 39, 8, [[[], [[158, []]]]]],
    [159, 74, 35, 28, [[[], [[177, []]]], [[[:ss, 159, 74, "A"]], [[177, []]]]]],
    [159, 6, 46, 10, [[[], [[163, []]]]]],
    [160, 9, 12, 12, [[[[:sw, 172]], []], [[[:ss, 160, 9, "A"]], [[61, [], 2]]], [[[:ss, 160, 9, "B"]], [[61, []]]]]],
    [160, 12, 12, 23, [[[], [[221, []]]]]],
    [160, 11, 11, 23, [[[], [[221, []]]]]],
    [160, 13, 13, 23, [[[], [[221, []]]]]],
    [161, 6, 9, 15, [[[], [[154, []]]]]],
    [161, 7, 10, 15, [[[], [[154, []]]]]],
    [162, 12, 12, 35, [[[], [[154, []]]]]],
    [163, 6, 6, 12, [[[], [[154, []]]]]],
    [163, 7, 6, 11, [[[], [[154, []]]]]],
    [163, 8, 6, 13, [[[], [[154, []]]]]],
    [163, 9, 6, 14, [[[], [[154, []]]]]],
    [163, 17, 15, 6, [[[], [[168, []]]]]],
    [163, 18, 16, 6, [[[], [[168, []]]]]],
    [163, 19, 17, 6, [[[], [[168, []]]]]],
    [163, 44, 16, 20, [[[], [[159, []]]]]],
    [163, 45, 16, 21, [[[], [[159, []]]]]],
    [164, 20, 15, 0, [[[[:sw, 129]], [[54, [], 2], [54, [], 2]]]]],
    [165, 20, 15, 0, [[[[:sw, 129]], [[54, [], 2], [54, [], 2]]]]],
    [166, 20, 15, 0, [[[[:sw, 129]], [[54, [], 2], [54, [], 2]]]]],
    [167, 21, 10, 27, [[[], [[53, []]]]]],
    [167, 22, 11, 27, [[[], [[53, []]]]]],
    [167, 23, 12, 27, [[[], [[53, []]]]]],
    [167, 24, 13, 27, [[[], [[53, []]]]]],
    [167, 25, 14, 27, [[[], [[53, []]]]]],
    [168, 12, 39, 34, [[[], [[169, []]]]]],
    [168, 20, 17, 48, [[[], [[163, []]]]]],
    [168, 13, 39, 35, [[[], [[169, []]]]]],
    [168, 52, 0, 16, [[[], [[171, []]]]]],
    [168, 58, 28, 5, [[[], [[174, []]]]]],
    [168, 59, 24, 5, [[[], [[173, []]]]]],
    [168, 53, 0, 17, [[[], [[171, []]]]]],
    [168, 57, 15, 5, [[[], [[174, []]]]]],
    [168, 56, 11, 5, [[[], [[174, []]]]]],
    [168, 21, 18, 48, [[[], [[163, []]]]]],
    [168, 22, 19, 48, [[[], [[163, []]]]]],
    [168, 23, 20, 48, [[[], [[163, []]]]]],
    [168, 24, 21, 48, [[[], [[163, []]]]]],
    [168, 67, 19, 2, [[[], [[175, []]]]]],
    [168, 74, 18, 2, [[[], [[175, []]]]]],
    [168, 75, 20, 2, [[[], [[175, []]]]]],
    [168, 76, 21, 2, [[[], [[175, []]]]]],
    [169, 3, 4, 12, [[[], [[168, []]]]]],
    [169, 4, 4, 13, [[[], [[168, []]]]]],
    [169, 2, 4, 11, [[[], [[168, []]]]]],
    [169, 5, 4, 14, [[[], [[168, []]]]]],
    [169, 24, 24, 8, [[[], []], [[[:ss, 169, 24, "A"]], [[176, []]]]]],
    [170, 17, 11, 21, [[[], [[173, []]]]]],
    [170, 18, 12, 21, [[[], [[173, []]]]]],
    [170, 19, 13, 21, [[[], [[173, []]]]]],
    [171, 23, 20, 17, [[[], [[172, []]]]]],
    [171, 29, 31, 10, [[[], [[168, []]]]]],
    [171, 30, 31, 9, [[[], [[168, []]]]]],
    [171, 28, 31, 11, [[[], [[168, []]]]]],
    [171, 27, 31, 12, [[[], [[168, []]]]]],
    [171, 26, 31, 13, [[[], [[168, []]]]]],
    [172, 20, 17, 8, [[[], [[171, []]]]]],
    [172, 18, 5, 9, [[[], [[173, []]]]]],
    [173, 4, 10, 3, [[[], [[170, []]]]]],
    [173, 6, 10, 14, [[[], [[172, []]]]]],
    [174, 12, 39, 13, [[[], [[168, []]]]]],
    [174, 13, 11, 13, [[[], [[168, []]]]]],
    [174, 14, 6, 13, [[[], [[168, []]]]]],
    [175, 20, 15, 25, [[[], [[168, []]]]]],
    [175, 30, 15, 12, [[[], [[27, []]]], [[[:sw, 66]], [[27, []]]]]],
    [175, 10, 14, 25, [[[], [[168, []]]]]],
    [175, 19, 13, 25, [[[], [[168, []]]]]],
    [175, 21, 16, 25, [[[], [[168, []]]]]],
    [175, 22, 17, 25, [[[], [[168, []]]]]],
    [176, 10, 10, 30, [[[], [[169, []]]]]],
    [176, 11, 11, 30, [[[], [[169, []]]]]],
    [176, 12, 12, 30, [[[], [[169, []]]]]],
    [176, 13, 13, 30, [[[], [[169, []]]]]],
    [176, 14, 14, 30, [[[], [[169, []]]]]],
    [177, 5, 12, 17, [[[], [[159, []]]]]],
    [178, 1, 16, 18, [[[], [[179, []]]]]],
    [178, 60, 25, 8, [[[], [[52, []]]]]],
    [178, 61, 24, 8, [[[], [[52, []]]]]],
    [178, 62, 26, 8, [[[], [[52, []]]]]],
    [178, 75, 42, 22, [[[], [[180, []]]]]],
    [178, 76, 42, 23, [[[], [[180, []]]]]],
    [178, 77, 42, 24, [[[], [[180, []]]]]],
    [178, 80, 26, 41, [[[], [[78, []]]]]],
    [179, 9, 9, 17, [[[], [[178, []]]]]],
    [179, 41, 40, 24, [[[], [[234, []]]]]],
    [179, 46, 3, 12, [[[], [[244, []]]]]],
    [179, 42, 40, 25, [[[], [[234, []]]]]],
    [180, 1, 16, 12, [[[], [[181, [[:item, 224]]]]]]],
    [180, 48, 7, 22, [[[], [[178, []]]]]],
    [180, 49, 7, 23, [[[], [[178, []]]]]],
    [180, 50, 7, 24, [[[], [[178, []]]]]],
    [180, 92, 43, 32, [[[], [[210, []]]]]],
    [181, 8, 19, 9, [[[], [[52, []]]]]],
    [181, 9, 19, 10, [[[], [[52, []]]]]],
    [181, 10, 11, 16, [[[], [[180, [[:item, 224]]]]], [[[:ss, 181, 10, "A"]], [[180, []]]]]],
    [182, 86, 41, 11, [[[], [[70, []]]]]],
    [182, 100, 3, 19, [[[], [[85, []]]]]],
    [182, 102, 3, 21, [[[], [[36, []]]]]],
    [182, 106, 24, 47, [[[], [[151, []]]]]],
    [182, 165, 48, 22, [[[], [[209, []]]]]],
    [182, 166, 48, 23, [[[], [[209, []]]]]],
    [182, 167, 48, 24, [[[], [[209, []]]]]],
    [182, 168, 48, 25, [[[], [[209, []]]]]],
    [182, 169, 48, 26, [[[], [[209, []]]]]],
    [182, 170, 28, 6, [[[], [[240, []]]]]],
    [182, 101, 3, 20, [[[], [[85, []]]]]],
    [184, 75, 10, 6, [[[], [[224, []]]]]],
    [184, 91, 11, 6, [[[], [[224, []]]]]],
    [184, 92, 12, 6, [[[], [[224, []]]]]],
    [184, 93, 13, 6, [[[], [[224, []]]]]],
    [184, 85, 10, 39, [[[], [[240, []]]]]],
    [184, 100, 17, 6, [[[], []], [[[:sw, 182]], [[334, []]]]]],
    [184, 82, 11, 39, [[[], [[240, []]]]]],
    [184, 84, 12, 39, [[[], [[240, []]]]]],
    [184, 86, 13, 39, [[[], [[240, []]]]]],
    [184, 87, 14, 39, [[[], [[240, []]]]]],
    [185, 10, 19, 10, [[[], [[86, []]]]]],
    [185, 11, 19, 11, [[[], [[86, []]]]]],
    [185, 12, 19, 12, [[[], [[86, []]]]]],
    [185, 15, 6, 10, [[[], [[186, []]]]]],
    [185, 16, 6, 11, [[[], [[186, []]]]]],
    [185, 17, 6, 12, [[[], [[186, []]]]]],
    [186, 54, 17, 19, [[[], [[187, []]]]]],
    [186, 55, 18, 19, [[[], [[187, []]]]]],
    [186, 56, 19, 19, [[[], [[187, []]]]]],
    [186, 63, 46, 9, [[[], [[185, []]]]]],
    [186, 64, 46, 10, [[[], [[185, []]]]]],
    [186, 65, 46, 11, [[[], [[185, []]]]]],
    [186, 70, 6, 6, [[[], [[188, []]]]]],
    [186, 71, 30, 6, [[[], [[188, []]]]]],
    [186, 72, 42, 6, [[[], [[188, []]]]]],
    [187, 11, 11, 4, [[[], [[186, []]]]]],
    [187, 12, 12, 4, [[[], [[186, []]]]]],
    [187, 13, 13, 4, [[[], [[186, []]]]]],
    [187, 15, 12, 15, [[[], [[115, []]]]]],
    [187, 14, 11, 15, [[[], [[115, []]]]]],
    [187, 16, 13, 15, [[[], [[115, []]]]]],
    [188, 17, 10, 16, [[[], [[186, []]]]]],
    [188, 23, 31, 16, [[[], [[186, []]]]]],
    [188, 32, 57, 7, [[[], [[189, []]]]]],
    [188, 33, 58, 7, [[[], [[189, []]]]]],
    [188, 41, 77, 15, [[[], [[186, []]]]]],
    [188, 42, 77, 8, [[[], [[258, []]]]]],
    [189, 14, 10, 8, [[[], []], [[[:ss, 189, 14, "A"]], [[384, []]]]]],
    [189, 23, 13, 19, [[[], [[188, []]]]]],
    [189, 24, 12, 19, [[[], [[188, []]]]]],
    [189, 25, 14, 19, [[[], [[188, []]]]]],
    [190, 8, 12, 17, [[[], [[191, []]]]]],
    [190, 12, 12, 4, [[[], [[313, []]]]]],
    [190, 11, 11, 4, [[[], [[313, []]]]]],
    [190, 13, 13, 4, [[[], [[313, []]]]]],
    [191, 4, 12, 5, [[[], [[190, []]]]]],
    [191, 5, 11, 5, [[[], [[190, []]]]]],
    [191, 6, 13, 5, [[[], [[190, []]]]]],
    [191, 38, 12, 24, [[[], [[192, []]]]]],
    [191, 39, 11, 24, [[[], [[192, []]]]]],
    [191, 40, 10, 24, [[[], [[192, []]]]]],
    [191, 41, 9, 24, [[[], [[192, []]]]]],
    [191, 42, 13, 24, [[[], [[192, []]]]]],
    [191, 43, 14, 24, [[[], [[192, []]]]]],
    [191, 44, 15, 24, [[[], [[192, []]]]]],
    [192, 114, 31, 118, [[[], [[193, []]]]]],
    [192, 115, 32, 118, [[[], [[193, []]]]]],
    [192, 116, 33, 118, [[[], [[193, []]]]]],
    [192, 18, 32, 4, [[[], [[191, []]]]]],
    [192, 19, 31, 4, [[[], [[191, []]]]]],
    [192, 20, 33, 4, [[[], [[191, []]]]]],
    [193, 12, 9, 4, [[[], [[192, []]]]]],
    [193, 13, 10, 4, [[[], [[192, []]]]]],
    [193, 14, 11, 4, [[[], [[192, []]]]]],
    [193, 15, 9, 16, [[[], [[199, []]]]]],
    [193, 16, 10, 16, [[[], [[199, []]]]]],
    [193, 17, 11, 16, [[[], [[199, []]]]]],
    [193, 19, 18, 10, [[[], []], [[[:sw, 198]], [[230, []]]]]],
    [196, 12, 14, 22, [[[], []], [[[:item, 259]], []], [[[:ss, 196, 12, "A"]], [[199, []]]]]],
    [197, 33, 29, 12, [[[], [[20, []]]]]],
    [197, 19, 29, 13, [[[], [[20, []]]]]],
    [197, 31, 29, 14, [[[], [[20, []]]]]],
    [197, 32, 29, 15, [[[], [[20, []]]]]],
    [197, 34, 29, 16, [[[], [[20, []]]]]],
    [197, 35, 29, 17, [[[], [[20, []]]]]],
    [197, 103, 24, 18, [[[], []], [[[:ss, 197, 103, "A"]], [[387, []]]]]],
    [197, 105, 24, 19, [[[[:sw, 268]], [[387, []]]]]],
    [197, 100, 26, 12, [[[[:var, 72, 1], [:item, 17]], [[31, [], 1]]], [[[:sw, 471], [:var, 72, 1], [:item, 17]], []], [[[:sw, 471], [:sw, 843], [:item, 17]], []]]],
    [197, 106, 20, 12, [[[[:sw, 498], [:item, 17]], [[107, [], 1]]], [[[:sw, 471], [:sw, 498], [:item, 17]], []], [[[:sw, 498], [:var, 125, 1], [:item, 17]], []], [[[:sw, 498], [:sw, 494], [:item, 17]], [[391, [], 1]]], [[[:sw, 500], [:item, 17]], []], [[[:sw, 435], [:item, 17]], []], [[[:sw, 471], [:sw, 494], [:item, 17]], []]]],
    [197, 108, 23, 14, [[[[:sw, 517], [:item, 17]], [[46, [], 1]]], [[[:sw, 471], [:sw, 517], [:item, 17]], []]]],
    [197, 109, 19, 14, [[[[:sw, 518], [:item, 17]], [[24, [], 1]]], [[[:sw, 471], [:sw, 518], [:item, 17]], []]]],
    [197, 110, 16, 12, [[[[:sw, 519], [:item, 17]], [[17, [], 1]]], [[[:sw, 471], [:sw, 519], [:item, 17]], []], [[[:sw, 471], [:sw, 845], [:item, 17]], []]]],
    [197, 111, 12, 13, [[[[:var, 71, 1], [:item, 17]], [[134, [], 1]]], [[[:sw, 471], [:var, 71, 1], [:item, 17]], []]]],
    [197, 112, 24, 12, [[[[:sw, 522], [:item, 17]], [[114, [], 1]]], [[[:sw, 471], [:sw, 522], [:item, 17]], []]]],
    [197, 113, 15, 14, [[[[:sw, 516], [:item, 17]], [[258, [], 1]]], [[[:sw, 471], [:sw, 516], [:item, 17]], []]]],
    [197, 114, 10, 14, [[[[:var, 80, 1], [:item, 17]], [[189, [[:vcmp, 80, 4, 1]], 1], [177, [], 1]]], [[[:sw, 471], [:var, 80, 1], [:item, 17]], []], [[[:sw, 471], [:sw, 356], [:item, 17]], []]]],
    [197, 115, 1, 12, [[[[:sw, 76], [:item, 17]], [[272, [], 1]]], [[[:sw, 471], [:sw, 76], [:item, 17]], []], [[[:sw, 471], [:sw, 441], [:item, 17]], []]]],
    [197, 116, 7, 16, [[[[:var, 79, 1], [:item, 17]], [[321, [[:vcmp, 79, 5, 1]], 1], [170, [], 1]]], [[[:sw, 471], [:var, 79, 1], [:item, 17]], []], [[[:sw, 471], [:sw, 842], [:item, 17]], []]]],
    [197, 117, 5, 17, [[[[:sw, 523], [:item, 17]], [[161, [], 1]]], [[[:sw, 471], [:sw, 523], [:item, 17]], []]]],
    [197, 118, 4, 13, [[[[:sw, 524], [:item, 17]], [[60, [], 1]]], [[[:sw, 471], [:sw, 524], [:item, 17]], []]]],
    [197, 119, 2, 16, [[[[:sw, 525], [:item, 17]], [[359, [], 1]]], [[[:sw, 471], [:sw, 525], [:item, 17]], []]]],
    [197, 120, 11, 12, [[[[:sw, 526], [:item, 17]], [[59, [], 1]]], [[[:sw, 471], [:item, 17]], []]]],
    [197, 121, 12, 18, [[[[:sw, 527], [:item, 17]], [[281, [], 1]]], [[[:sw, 471], [:sw, 527], [:item, 17]], []]]],
    [197, 122, 14, 11, [[[[:sw, 521], [:item, 17]], [[79, [], 1]]], [[[:sw, 471]], []], [[[:sw, 440]], []]]],
    [197, 124, 22, 13, [[[[:sw, 499], [:item, 17]], [[262, [], 1]]], [[[:sw, 540], [:sw, 499], [:item, 17]], []], [[[:sw, 471], [:sw, 499], [:item, 17]], []], [[[:sw, 495], [:sw, 499], [:item, 17]], []]]],
    [197, 125, 28, 12, [[[[:sw, 528], [:item, 17]], [[179, [], 1]]], [[[:sw, 471], [:sw, 528], [:item, 17]], []]]],
    [197, 126, 9, 17, [[[[:var, 122, 1], [:item, 17]], [[207, [[:sw, 530]], 1], [125, [], 1]]], [[[:sw, 471], [:var, 122, 1], [:item, 17]], []], [[[:sw, 471], [:sw, 844], [:item, 17]], []]]],
    [197, 127, 24, 17, [[[[:var, 70, 1], [:item, 17]], [[249, [[:vcmp, 70, 7, 1]], 1], [184, [[:vcmp, 70, 5, 1], [:sw, 226]], 1], [282, [[:vcmp, 70, 5, 4]], 1], [282, [[:vcmp, 70, 4, 1]], 1], [35, [], 1]]], [[[:sw, 471], [:var, 70, 1], [:item, 17]], []]]],
    [197, 128, 8, 20, [[[[:sw, 532], [:item, 17]], [[103, [], 1]]], [[[:sw, 471], [:sw, 532], [:item, 17]], []]]],
    [197, 129, 26, 18, [[[[:var, 124, 1], [:item, 17]], [[447, [[:vcmp, 124, 6, 1]], 1], [121, [[:vcmp, 124, 4, 1]], 1], [152, [], 1]]], [[[:sw, 471], [:var, 124, 1], [:item, 17]], []], [[[:sw, 471], [:sw, 847], [:item, 17]], []]]],
    [197, 130, 13, 19, [[[[:var, 134, 1], [:item, 17]], [[432, [[:vcmp, 134, 4, 1]], 1], [289, [[:sw, 196]], 1], [281, [[:vcmp, 134, 2, 1]], 1], [68, [], 1]]], [[[:sw, 471], [:var, 134, 1], [:item, 17]], []], [[[:sw, 471], [:sw, 846], [:item, 17]], []]]],
    [197, 131, 13, 14, [[[[:var, 138, 1], [:item, 17]], [[180, [[:vcmp, 321, 1, 0]], 1], [346, [[:vcmp, 321, 2, 0]], 1], [18, [[:vcmp, 321, 3, 0]], 1], [319, [], 1]]], [[[:sw, 471], [:var, 138, 1], [:item, 17]], []], [[[:var, 138, 4]], []]]],
    [197, 132, 27, 17, [[[[:sw, 534], [:item, 17]], [[136, [[:sw, 535]], 1], [379, [[:sw, 534]], 1]]], [[[:sw, 535], [:item, 17]], [[136, [[:sw, 535]], 1], [379, [[:sw, 534]], 1]]], [[[:sw, 471], [:sw, 534], [:item, 17]], []], [[[:sw, 471], [:sw, 535], [:item, 17]], []]]],
    [197, 133, 18, 17, [[[[:var, 77, 1], [:item, 17]], [[250, [[:sw, 626]], 1]]], [[[:sw, 471], [:var, 77, 1], [:item, 17]], []], [[[:sw, 471], [:sw, 632], [:item, 17]], []]]],
    [197, 135, 25, 13, [[[[:var, 121, 1], [:item, 17]], [[132, [], 1]]], [[[:sw, 360]], []]]],
    [198, 2, 0, 43, [[[], [[20, []]]]]],
    [198, 12, 0, 44, [[[], [[20, []]]]]],
    [198, 3, 0, 45, [[[], [[20, []]]]]],
    [199, 3, 7, 11, [[[], [[193, []]]]]],
    [199, 11, 40, 8, [[[], [[196, []]]]]],
    [199, 27, 61, 4, [[[], [[204, []]]]]],
    [199, 34, 11, 11, [[[], [[77, []]]]]],
    [199, 35, 15, 11, [[[], [[77, []]]]]],
    [199, 36, 19, 11, [[[], [[77, []]]]]],
    [199, 37, 28, 8, [[[], [[77, []]]]]],
    [199, 38, 36, 8, [[[], [[77, []]]]]],
    [199, 39, 44, 8, [[[], [[77, []]]]]],
    [199, 40, 48, 8, [[[], [[77, []]]]]],
    [199, 41, 52, 8, [[[], [[77, []]]]]],
    [199, 42, 56, 8, [[[], [[77, []]]]]],
    [199, 28, 60, 4, [[[], [[204, []]]]]],
    [199, 29, 59, 4, [[[], [[204, []]]]]],
    [199, 30, 62, 4, [[[], [[204, []]]]]],
    [199, 31, 63, 4, [[[], [[204, []]]]]],
    [200, 17, 9, 19, [[[], [[313, []]]]]],
    [200, 57, 67, 16, [[[], [[313, []]]]]],
    [200, 18, 10, 19, [[[], [[313, []]]]]],
    [201, 5, 5, 24, [[[], [[345, []]]]]],
    [201, 4, 30, 21, [[[], [[206, []]]]]],
    [201, 20, 30, 22, [[[], [[206, []]]]]],
    [202, 38, 15, 30, [[[], [[204, []]]]]],
    [202, 45, 16, 30, [[[], [[204, []]]]]],
    [202, 46, 17, 30, [[[], [[204, []]]]]],
    [202, 47, 18, 30, [[[], [[204, []]]]]],
    [202, 48, 19, 30, [[[], [[204, []]]]]],
    [202, 49, 20, 30, [[[], [[204, []]]]]],
    [202, 50, 21, 30, [[[], [[204, []]]]]],
    [202, 39, 14, 30, [[[], [[204, []]]]]],
    [202, 40, 13, 30, [[[], [[204, []]]]]],
    [202, 41, 12, 30, [[[], [[204, []]]]]],
    [202, 42, 11, 30, [[[], [[204, []]]]]],
    [202, 43, 10, 30, [[[], [[204, []]]]]],
    [202, 44, 9, 30, [[[], [[204, []]]]]],
    [202, 64, 15, 7, [[[], [[47, []]]]]],
    [203, 7, 12, 16, [[[], [[350, []]]]]],
    [203, 9, 11, 10, [[[], [[75, []]]]]],
    [203, 8, 13, 16, [[[], [[350, []]]]]],
    [204, 23, 9, 2, [[[], [[202, []]]]]],
    [204, 24, 8, 2, [[[], [[202, []]]]]],
    [204, 25, 7, 2, [[[], [[202, []]]]]],
    [204, 26, 6, 2, [[[], [[202, []]]]]],
    [204, 27, 10, 2, [[[], [[202, []]]]]],
    [204, 28, 11, 2, [[[], [[202, []]]]]],
    [204, 29, 12, 2, [[[], [[202, []]]]]],
    [204, 30, 6, 27, [[[], [[199, []]]]]],
    [204, 31, 7, 27, [[[], [[199, []]]]]],
    [204, 32, 8, 27, [[[], [[199, []]]]]],
    [204, 33, 9, 27, [[[], [[199, []]]]]],
    [204, 34, 10, 27, [[[], [[199, []]]]]],
    [204, 35, 11, 27, [[[], [[199, []]]]]],
    [204, 36, 12, 27, [[[], [[199, []]]]]],
    [205, 1, 16, 3, [[[], [[125, []]]]]],
    [205, 3, 17, 3, [[[], [[125, []]]]]],
    [205, 4, 18, 3, [[[], [[125, []]]]]],
    [205, 10, 7, 21, [[[], [[298, []]]]]],
    [205, 2, 6, 21, [[[], [[298, []]]]]],
    [205, 5, 8, 21, [[[], [[298, []]]]]],
    [206, 23, 0, 27, [[[], [[201, []]]]]],
    [206, 24, 0, 26, [[[], [[201, []]]]]],
    [206, 25, 0, 28, [[[], [[201, []]]]]],
    [206, 26, 0, 29, [[[], [[201, []]]]]],
    [206, 28, 10, 25, [[[], [[211, []]]]]],
    [206, 37, 19, 28, [[[], [[12, []]]]]],
    [207, 28, 15, 19, [[[], [[378, []]]]]],
    [207, 31, 19, 8, [[[], [[208, []]]]]],
    [207, 29, 16, 19, [[[], [[378, []]]]]],
    [207, 30, 17, 19, [[[], [[378, []]]]]],
    [208, 9, 22, 14, [[[], [[207, []]]]]],
    [209, 38, 0, 21, [[[], [[182, []]]]]],
    [209, 39, 0, 22, [[[], [[182, []]]]]],
    [209, 40, 0, 23, [[[], [[182, []]]]]],
    [209, 41, 9, 12, [[[], [[70, []]]]]],
    [210, 43, 13, 19, [[[], [[180, []]]]]],
    [211, 39, 32, 44, [[[], [[206, []]]]]],
    [211, 144, 48, 9, [[[], [[78, []]]]]],
    [211, 258, 54, 10, [[[], [[274, []]]]]],
    [211, 283, 9, 13, [[[], [[319, []]]]]],
    [211, 153, 10, 13, [[[], [[319, []]]]]],
    [211, 284, 11, 13, [[[], [[319, []]]]]],
    [212, 9, 11, 2, [[[], [[27, []]]]]],
    [212, 10, 12, 2, [[[], [[27, []]]]]],
    [212, 11, 13, 2, [[[], [[27, []]]]]],
    [213, 11, 25, 27, [[[], [[27, []]]]]],
    [213, 12, 24, 27, [[[], [[27, []]]]]],
    [213, 13, 23, 27, [[[], [[27, []]]]]],
    [213, 21, 0, 23, [[[], [[215, []]]]]],
    [213, 22, 0, 24, [[[], [[215, []]]]]],
    [213, 23, 0, 25, [[[], [[215, []]]]]],
    [213, 25, 29, 23, [[[], [[217, []]]]]],
    [213, 26, 29, 24, [[[], [[217, []]]]]],
    [213, 27, 29, 25, [[[], [[217, []]]]]],
    [214, 2, 19, 4, [[[], [[115, []]]]]],
    [214, 3, 20, 4, [[[], [[115, []]]]]],
    [214, 4, 21, 4, [[[], [[115, []]]]]],
    [214, 34, 20, 11, [[[], [[292, [[:sw, 197]]]]]]],
    [214, 42, 40, 13, [[[], [[221, []]]]]],
    [214, 43, 40, 14, [[[], [[221, []]]]]],
    [214, 44, 40, 15, [[[], [[221, []]]]]],
    [215, 61, 22, 7, [[[], []], [[[:sw, 576]], [[248, []]]]]],
    [215, 63, 21, 32, [[[], [[241, []]]]]],
    [215, 79, 42, 20, [[[], [[213, []]]]]],
    [215, 80, 42, 19, [[[], [[213, []]]]]],
    [215, 81, 42, 18, [[[], [[213, []]]]]],
    [215, 64, 22, 32, [[[], [[241, []]]]]],
    [215, 65, 23, 32, [[[], [[241, []]]]]],
    [215, 132, 21, 6, [[[], []], [[[:sw, 577]], []], [[[:sw, 576]], [[248, []]]]]],
    [215, 133, 22, 6, [[[], []], [[[:sw, 577]], []], [[[:sw, 576]], [[248, []]]]]],
    [215, 134, 23, 6, [[[], []], [[[:sw, 577]], []], [[[:sw, 576]], [[248, []]]]]],
    [215, 60, 21, 7, [[[], []], [[[:sw, 576]], [[248, []]]]]],
    [215, 62, 23, 7, [[[], []], [[[:sw, 576]], [[248, []]]]]],
    [215, 1, 38, 17, [[[], [[361, []]]]]],
    [216, 75, 8, 14, [[[], [[281, []]]]]],
    [216, 93, 41, 42, [[[], [[218, []]]]]],
    [216, 94, 40, 42, [[[], [[218, []]]]]],
    [216, 95, 42, 42, [[[], [[218, []]]]]],
    [216, 54, 24, 42, [[[], [[69, []]]]]],
    [216, 76, 9, 14, [[[], [[281, []]]]]],
    [216, 134, 7, 40, [[[], [[68, []]]], [[[:ss, 216, 134, "A"]], [[68, []]]]]],
    [216, 51, 23, 42, [[[], [[69, []]]]]],
    [216, 52, 22, 42, [[[], [[69, []]]]]],
    [216, 53, 21, 42, [[[], [[69, []]]]]],
    [216, 55, 25, 42, [[[], [[69, []]]]]],
    [216, 56, 26, 42, [[[], [[69, []]]]]],
    [216, 57, 27, 42, [[[], [[69, []]]]]],
    [216, 108, 22, 2, [[[], [[285, []]]]]],
    [216, 91, 23, 2, [[[], [[285, []]]]]],
    [216, 109, 24, 2, [[[], [[285, []]]]]],
    [216, 110, 25, 2, [[[], [[285, []]]]]],
    [216, 111, 26, 2, [[[], [[285, []]]]]],
    [217, 4, 2, 12, [[[], [[213, []]]]]],
    [217, 5, 2, 13, [[[], [[213, []]]]]],
    [217, 6, 2, 14, [[[], [[213, []]]]]],
    [218, 2, 13, 0, [[[], [[216, []]]]]],
    [218, 3, 14, 0, [[[], [[216, []]]]]],
    [218, 4, 15, 0, [[[], [[216, []]]]]],
    [218, 24, 13, 27, [[[], [[219, []]]]]],
    [218, 25, 14, 27, [[[], [[219, []]]]]],
    [218, 26, 15, 27, [[[], [[219, []]]]]],
    [219, 2, 12, 7, [[[], [[218, []]]]]],
    [219, 11, 12, 41, [[[], [[377, []]]]]],
    [220, 29, 13, 25, [[[], [[289, []]]]]],
    [220, 52, 12, 5, [[[], [[287, []]]]]],
    [220, 53, 14, 5, [[[], [[287, []]]]]],
    [220, 30, 12, 25, [[[], [[289, []]]]]],
    [220, 31, 14, 25, [[[], [[289, []]]]]],
    [221, 12, 23, 12, [[[], [[160, []]]]]],
    [221, 18, 5, 14, [[[], [[214, []]]]]],
    [221, 19, 5, 15, [[[], [[214, []]]]]],
    [221, 20, 5, 16, [[[], [[214, []]]]]],
    [223, 4, 10, 33, [[[], [[108, []]]]]],
    [223, 5, 11, 33, [[[], [[108, []]]]]],
    [223, 6, 12, 33, [[[], [[108, []]]]]],
    [223, 31, 11, 2, [[[], [[75, []]]]]],
    [223, 32, 10, 2, [[[], [[75, []]]]]],
    [223, 33, 12, 2, [[[], [[75, []]]]]],
    [224, 30, 13, 24, [[[], [[184, []]]]]],
    [224, 53, 28, 24, [[[], [[227, []]]]]],
    [224, 54, 25, 24, [[[], [[228, []]]]]],
    [224, 56, 15, 4, [[[], [[229, []]]]]],
    [224, 57, 16, 4, [[[], [[229, []]]]]],
    [224, 58, 17, 4, [[[], [[229, []]]]]],
    [224, 59, 18, 4, [[[], [[229, []]]]]],
    [224, 47, 22, 18, [[[], [[228, []]]]]],
    [224, 29, 12, 24, [[[], [[184, []]]]]],
    [224, 31, 14, 24, [[[], [[184, []]]]]],
    [225, 5, 12, 23, [[[], [[29, []]]]]],
    [226, 75, 21, 9, [[[], [[99, []]]]]],
    [227, 19, 19, 29, [[[], [[256, []]]]]],
    [228, 23, 11, 0, [[[], [[254, []]]]]],
    [228, 22, 10, 0, [[[], [[254, []]]]]],
    [228, 24, 12, 0, [[[], [[254, []]]]]],
    [229, 68, 8, 14, [[[], [[251, []]]]]],
    [229, 76, 20, 39, [[[], [[224, []]]]]],
    [229, 77, 19, 39, [[[], [[224, []]]]]],
    [229, 78, 18, 39, [[[], [[224, []]]]]],
    [229, 79, 21, 39, [[[], [[224, []]]]]],
    [229, 80, 22, 39, [[[], [[224, []]]]]],
    [229, 135, 23, 0, [[[], [[252, []]]]]],
    [229, 140, 12, 4, [[[], [[252, []]]]]],
    [229, 141, 11, 4, [[[], [[252, []]]]]],
    [229, 142, 10, 4, [[[], [[252, []]]]]],
    [229, 139, 13, 4, [[[], [[252, []]]]]],
    [229, 67, 22, 0, [[[], [[252, []]]]]],
    [229, 106, 24, 0, [[[], [[252, []]]]]],
    [229, 107, 25, 0, [[[], [[252, []]]]]],
    [230, 2, 5, 6, [[[], []], [[[:ss, 230, 2, "A"]], [[193, [], 2]]], [[[:sw, 198], [:ss, 230, 2, "A"]], [[193, []]]]]],
    [232, 2, 10, 10, [[[], [[233, [], 2]]]]],
    [233, 49, 29, 12, [[[], [[235, []]]]]],
    [233, 50, 29, 13, [[[], [[235, []]]]]],
    [233, 51, 29, 14, [[[], [[235, []]]]]],
    [233, 52, 29, 15, [[[], [[235, []]]]]],
    [234, 44, 0, 20, [[[], [[179, []]]]]],
    [234, 45, 0, 21, [[[], [[179, []]]]]],
    [234, 46, 0, 22, [[[], [[179, []]]]]],
    [234, 47, 0, 23, [[[], [[179, []]]]]],
    [234, 68, 42, 10, [[[], [[243, []]]]]],
    [234, 83, 27, 14, [[[], [[243, []]]]]],
    [234, 147, 42, 11, [[[], [[243, []]]]]],
    [235, 112, 0, 20, [[[], [[233, []]]]]],
    [235, 113, 0, 21, [[[], [[233, []]]]]],
    [235, 114, 0, 22, [[[], [[233, []]]]]],
    [235, 115, 0, 23, [[[], [[233, []]]]]],
    [235, 116, 0, 24, [[[], [[233, []]]]]],
    [235, 138, 34, 20, [[[], [[275, []]]]]],
    [235, 139, 34, 21, [[[], [[275, []]]]]],
    [235, 140, 34, 22, [[[], [[275, []]]]]],
    [235, 141, 34, 23, [[[], [[275, []]]]]],
    [235, 142, 34, 24, [[[], [[275, []]]]]],
    [237, 1, 0, 14, [[[], [[405, [], 2]]]]],
    [240, 8, 11, 23, [[[], [[182, []]]]]],
    [240, 18, 11, 1, [[[], [[184, []]]]]],
    [240, 7, 10, 23, [[[], [[182, []]]]]],
    [240, 6, 9, 23, [[[], [[182, []]]]]],
    [240, 9, 12, 23, [[[], [[182, []]]]]],
    [240, 10, 13, 23, [[[], [[182, []]]]]],
    [240, 17, 10, 1, [[[], [[184, []]]]]],
    [240, 16, 9, 1, [[[], [[184, []]]]]],
    [240, 19, 12, 1, [[[], [[184, []]]]]],
    [240, 20, 13, 1, [[[], [[184, []]]]]],
    [241, 1, 12, 7, [[[], [[215, []]]]]],
    [242, 14, 22, 12, [[[], [[326, []]]]]],
    [242, 49, 22, 47, [[[], [[286, []]]]]],
    [242, 50, 21, 47, [[[], [[286, []]]]]],
    [242, 51, 23, 47, [[[], [[286, []]]]]],
    [242, 68, 4, 2, [[[[:sw, 469]], [[326, [], 2]]], [[[:ss, 242, 68, "A"]], []]]],
    [242, 30, 21, 12, [[[], [[326, []]]]]],
    [242, 29, 23, 12, [[[], [[326, []]]]]],
    [243, 151, 9, 53, [[[], [[234, []]]]]],
    [243, 152, 10, 53, [[[], [[234, []]]]]],
    [243, 153, 11, 53, [[[], [[234, []]]]]],
    [243, 133, 0, 29, [[[], [[451, []]]]]],
    [244, 54, 26, 18, [[[], [[179, []]]]]],
    [244, 56, 14, 26, [[[], [[245, []]]]]],
    [245, 72, 10, 37, [[[], [[78, []]]]]],
    [245, 73, 11, 37, [[[], [[78, []]]]]],
    [245, 74, 12, 37, [[[], [[78, []]]]]],
    [245, 75, 11, 7, [[[], [[244, []]]]]],
    [246, 47, 7, 33, [[[], [[271, []]]]]],
    [246, 48, 8, 33, [[[], [[271, []]]]]],
    [246, 49, 9, 33, [[[], [[271, []]]]]],
    [246, 51, 46, 0, [[[], [[286, []]]]]],
    [246, 19, 14, 30, [[[], []], [[[:sw, 180]], [[286, []]]]]],
    [246, 37, 45, 0, [[[], [[286, []]]]]],
    [246, 50, 47, 0, [[[], [[286, []]]]]],
    [246, 52, 48, 0, [[[], [[286, []]]]]],
    [246, 53, 49, 0, [[[], [[286, []]]]]],
    [246, 97, 29, 35, [[[], [[322, []]]]]],
    [246, 81, 37, 26, [[[], [[322, []]]]]],
    [246, 26, 28, 9, [[[], [[324, []]]]]],
    [247, 28, 18, 12, [[[], [[5, []]]]]],
    [247, 29, 19, 12, [[[], [[5, []]]]]],
    [247, 30, 20, 12, [[[], [[5, []]]]]],
    [248, 12, 21, 18, [[[], [[260, []]]]]],
    [248, 53, 13, 38, [[[], [[215, []]]]]],
    [248, 54, 14, 38, [[[], [[215, []]]]]],
    [248, 55, 15, 38, [[[], [[215, []]]]]],
    [248, 56, 16, 38, [[[], [[215, []]]]]],
    [248, 57, 17, 38, [[[], [[215, []]]]]],
    [248, 58, 18, 38, [[[], [[215, []]]]]],
    [248, 59, 19, 38, [[[], [[215, []]]]]],
    [248, 13, 27, 18, [[[], [[260, []]]]]],
    [248, 16, 21, 29, [[[], [[260, []]]]]],
    [248, 101, 31, 7, [[[], [[27, [[:item, 227]]]]]]],
    [248, 117, 27, 7, [[[], [[260, []]]]]],
    [248, 14, 5, 29, [[[], [[260, []]]]]],
    [248, 15, 11, 29, [[[], [[260, []]]]]],
    [248, 109, 13, 6, [[[], []], [[[:sw, 574], [:sw, 573]], [[263, []]]]]],
    [248, 3, 14, 6, [[[], []], [[[:sw, 574], [:sw, 573]], [[263, []]]]]],
    [248, 19, 15, 6, [[[], []], [[[:sw, 574], [:sw, 573]], [[263, []]]]]],
    [248, 68, 16, 6, [[[], []], [[[:sw, 574], [:sw, 573]], [[263, []]]]]],
    [248, 110, 17, 6, [[[], []], [[[:sw, 574], [:sw, 573]], [[263, []]]]]],
    [248, 111, 18, 6, [[[], []], [[[:sw, 574], [:sw, 573]], [[263, []]]]]],
    [248, 112, 19, 6, [[[], []], [[[:sw, 574], [:sw, 573]], [[263, []]]]]],
    [249, 2, 15, 25, [[[], [[273, []]]]]],
    [250, 26, 19, 5, [[[], [[254, []]]]]],
    [251, 16, 9, 13, [[[], [[229, []]]]]],
    [252, 116, 34, 28, [[[], [[253, []]]]]],
    [252, 117, 34, 29, [[[], [[253, []]]]]],
    [252, 158, 24, 34, [[[], [[229, []]]]]],
    [252, 174, 8, 34, [[[], [[229, []]]]]],
    [252, 177, 0, 28, [[[], [[254, []]]]]],
    [252, 178, 0, 29, [[[], [[254, []]]]]],
    [252, 157, 23, 34, [[[], [[229, []]]]]],
    [252, 156, 22, 34, [[[], [[229, []]]]]],
    [252, 159, 25, 34, [[[], [[229, []]]]]],
    [252, 160, 26, 34, [[[], [[229, []]]]]],
    [253, 8, 3, 9, [[[], [[252, []]]]]],
    [253, 9, 3, 10, [[[], [[252, []]]]]],
    [253, 17, 12, 7, [[[], []], [[[:ss, 253, 17, "A"]], [[431, []]]]]],
    [254, 60, 32, 20, [[[], [[252, []]]]]],
    [254, 61, 32, 21, [[[], [[252, []]]]]],
    [254, 62, 32, 22, [[[], [[252, []]]]]],
    [254, 63, 32, 23, [[[], [[252, []]]]]],
    [254, 91, 4, 45, [[[], [[250, []]]]]],
    [254, 107, 27, 45, [[[], [[320, []]]]]],
    [254, 184, 34, 47, [[[], [[256, []]]]]],
    [254, 185, 34, 48, [[[], [[256, []]]]]],
    [254, 186, 0, 47, [[[], [[255, []]]]]],
    [254, 187, 0, 48, [[[], [[255, []]]]]],
    [254, 189, 10, 1, [[[], [[257, []]]]]],
    [254, 217, 0, 21, [[[], [[262, []]]]]],
    [254, 216, 0, 20, [[[], [[262, []]]]]],
    [254, 218, 0, 22, [[[], [[262, []]]]]],
    [254, 219, 0, 23, [[[], [[262, []]]]]],
    [254, 203, 0, 10, [[[], [[426, []]]]]],
    [254, 190, 9, 1, [[[], [[257, []]]]]],
    [254, 191, 8, 1, [[[], [[257, []]]]]],
    [254, 192, 11, 1, [[[], [[257, []]]]]],
    [254, 193, 12, 1, [[[], [[257, []]]]]],
    [254, 265, 10, 45, [[[], [[228, []]]]]],
    [254, 204, 0, 9, [[[], [[426, []]]]]],
    [254, 202, 0, 11, [[[], [[426, []]]]]],
    [255, 43, 24, 29, [[[], [[254, []]]]]],
    [255, 44, 24, 30, [[[], [[254, []]]]]],
    [255, 45, 24, 31, [[[], [[254, []]]]]],
    [255, 48, 14, 11, [[[], [[262, []]]]]],
    [255, 49, 13, 12, [[[], [[262, []]]]]],
    [255, 50, 12, 12, [[[], [[262, []]]]]],
    [255, 51, 11, 12, [[[], [[262, []]]]]],
    [255, 52, 15, 12, [[[], [[262, []]]]]],
    [256, 9, 0, 19, [[[], [[254, []]]]]],
    [256, 10, 0, 20, [[[], [[254, []]]]]],
    [256, 11, 0, 21, [[[], [[254, []]]]]],
    [256, 21, 11, 0, [[[], [[227, []]]]]],
    [257, 16, 13, 27, [[[], [[254, []]]]]],
    [257, 53, 14, 27, [[[], [[254, []]]]]],
    [257, 54, 15, 27, [[[], [[254, []]]]]],
    [257, 55, 16, 27, [[[], [[254, []]]]]],
    [257, 56, 17, 27, [[[], [[254, []]]]]],
    [257, 57, 15, 1, [[[], [[316, []]]]]],
    [257, 58, 14, 1, [[[], [[316, []]]]]],
    [257, 59, 13, 1, [[[], [[316, []]]]]],
    [257, 60, 12, 1, [[[], [[316, []]]]]],
    [257, 61, 16, 1, [[[], [[316, []]]]]],
    [257, 62, 17, 1, [[[], [[316, []]]]]],
    [258, 20, 14, 7, [[[], []], [[[:ss, 258, 20, "A"]], [[268, [], 1], [268, [], 1], [268, [], 1], [268, [], 1], [268, [], 1], [268, [], 1]]], [[[:sw, 471]], []]]],
    [258, 21, 12, 23, [[[], [[188, []]]]]],
    [260, 32, 7, 11, [[[], [[248, []]]]]],
    [260, 33, 7, 29, [[[], [[248, []]]]]],
    [260, 34, 22, 29, [[[], [[248, []]]]]],
    [260, 40, 22, 11, [[[], [[248, []]]]]],
    [260, 66, 7, 65, [[[], [[261, []]]]]],
    [260, 67, 7, 47, [[[], [[248, []]]]]],
    [260, 72, 22, 47, [[[], [[248, []]]]]],
    [261, 2, 14, 15, [[[], [[260, []]]]]],
    [262, 12, 19, 20, [[[], [[254, []]]]]],
    [262, 13, 19, 21, [[[], [[254, []]]]]],
    [262, 15, 13, 0, [[[], [[426, []]]]]],
    [262, 23, 6, 24, [[[], [[255, []]]]]],
    [262, 24, 5, 24, [[[], [[255, []]]]]],
    [262, 25, 7, 24, [[[], [[255, []]]]]],
    [262, 26, 8, 24, [[[], [[255, []]]]]],
    [262, 27, 9, 24, [[[], [[255, []]]]]],
    [262, 14, 12, 0, [[[], [[426, []]]]]],
    [262, 16, 14, 0, [[[], [[426, []]]]]],
    [262, 17, 15, 0, [[[], [[426, []]]]]],
    [263, 75, 12, 16, [[[], []], [[[:sw, 352]], []], [[[:sw, 572]], [[264, []]]]]],
    [263, 48, 6, 34, [[[], [[248, []]]]]],
    [263, 49, 5, 34, [[[], [[248, []]]]]],
    [263, 50, 7, 34, [[[], [[248, []]]]]],
    [263, 51, 8, 34, [[[], [[248, []]]]]],
    [263, 52, 9, 34, [[[], [[248, []]]]]],
    [263, 53, 10, 34, [[[], [[248, []]]]]],
    [263, 54, 11, 34, [[[], [[248, []]]]]],
    [263, 40, 19, 34, [[[], [[248, []]]]]],
    [263, 41, 18, 34, [[[], [[248, []]]]]],
    [263, 42, 17, 34, [[[], [[248, []]]]]],
    [263, 43, 16, 34, [[[], [[248, []]]]]],
    [263, 44, 15, 34, [[[], [[248, []]]]]],
    [263, 45, 14, 34, [[[], [[248, []]]]]],
    [263, 46, 13, 34, [[[], [[248, []]]]]],
    [263, 47, 12, 34, [[[], [[248, []]]]]],
    [264, 34, 23, 34, [[[], [[263, []]]]]],
    [264, 35, 22, 34, [[[], [[263, []]]]]],
    [264, 36, 24, 34, [[[], [[263, []]]]]],
    [264, 56, 22, 0, [[[], [[380, []]]]]],
    [264, 57, 23, 0, [[[], [[380, []]]]]],
    [264, 62, 24, 0, [[[], [[380, []]]]]],
    [265, 77, 12, 23, [[[], [[267, []]]]]],
    [265, 76, 11, 23, [[[], [[267, []]]]]],
    [265, 85, 13, 23, [[[], [[267, []]]]]],
    [267, 24, 11, 0, [[[], [[265, []]]]]],
    [267, 25, 12, 0, [[[], [[265, []]]]]],
    [267, 26, 13, 0, [[[], [[265, []]]]]],
    [267, 61, 12, 24, [[[], [[376, []]]]]],
    [267, 50, 11, 4, [[[], [[375, []]]]]],
    [267, 51, 12, 4, [[[], [[375, []]]]]],
    [267, 52, 13, 4, [[[], [[375, []]]]]],
    [267, 62, 11, 24, [[[], [[376, []]]]]],
    [267, 72, 10, 24, [[[], [[376, []]]]]],
    [267, 63, 13, 24, [[[], [[376, []]]]]],
    [267, 73, 14, 24, [[[], [[376, []]]]]],
    [268, 8, 1, 23, [[[], [[258, [], 2]]]]],
    [269, 62, 24, 8, [[[], [[373, []]]]]],
    [269, 17, 24, 9, [[[], [[373, []]]]]],
    [269, 36, 24, 10, [[[], [[373, []]]]]],
    [269, 42, 9, 13, [[[], [[121, []]]]]],
    [269, 43, 10, 13, [[[], [[121, []]]]]],
    [269, 44, 11, 13, [[[], [[121, []]]]]],
    [270, 54, 12, 27, [[[], [[271, []]]]]],
    [270, 55, 11, 27, [[[], [[271, []]]]]],
    [270, 56, 14, 27, [[[], [[271, []]]]]],
    [270, 57, 15, 27, [[[], [[271, []]]]]],
    [270, 58, 13, 27, [[[], []], [[[:sw, 228]], [[271, []]]]]],
    [270, 60, 13, 4, [[[], [[376, []]]]]],
    [270, 65, 21, 7, [[[], [[272, []]]]]],
    [271, 13, 11, 0, [[[], [[270, []]]]]],
    [271, 14, 10, 0, [[[], [[270, []]]]]],
    [271, 15, 12, 0, [[[], [[270, []]]]]],
    [271, 16, 11, 24, [[[], [[246, []]]]]],
    [271, 17, 10, 24, [[[], [[246, []]]]]],
    [271, 18, 12, 24, [[[], [[246, []]]]]],
    [271, 19, 13, 11, [[[], [[447, []]]]]],
    [272, 12, 11, 22, [[[], [[270, []]]]]],
    [273, 17, 10, 3, [[[], [[249, []]]]]],
    [273, 18, 11, 3, [[[], [[249, []]]]]],
    [273, 19, 12, 3, [[[], [[249, []]]]]],
    [273, 20, 11, 23, [[[], [[274, []]]]]],
    [273, 21, 10, 23, [[[], [[274, []]]]]],
    [273, 22, 12, 23, [[[], [[274, []]]]]],
    [274, 5, 10, 4, [[[], [[273, []]]]]],
    [274, 6, 11, 4, [[[], [[273, []]]]]],
    [274, 7, 9, 20, [[[], [[211, []]]]]],
    [275, 36, 0, 14, [[[], [[235, []]]]]],
    [275, 37, 0, 15, [[[], [[235, []]]]]],
    [275, 38, 0, 16, [[[], [[235, []]]]]],
    [275, 39, 0, 17, [[[], [[235, []]]]]],
    [275, 46, 34, 24, [[[], [[276, []]]]]],
    [275, 48, 34, 25, [[[], [[276, []]]]]],
    [275, 49, 34, 26, [[[], [[276, []]]]]],
    [275, 50, 34, 27, [[[], [[276, []]]]]],
    [275, 51, 34, 28, [[[], [[276, []]]]]],
    [276, 16, 0, 15, [[[], [[275, []]]]]],
    [276, 32, 34, 15, [[[], [[278, []]]]]],
    [276, 33, 34, 16, [[[], [[278, []]]]]],
    [276, 34, 34, 17, [[[], [[278, []]]]]],
    [276, 35, 34, 18, [[[], [[278, []]]]]],
    [276, 47, 34, 36, [[[], [[278, []]]]]],
    [276, 48, 34, 37, [[[], [[278, []]]]]],
    [276, 12, 0, 16, [[[], [[275, []]]]]],
    [276, 13, 0, 17, [[[], [[275, []]]]]],
    [276, 17, 0, 18, [[[], [[275, []]]]]],
    [278, 2, 0, 34, [[[], [[276, []]]]]],
    [278, 68, 0, 57, [[[], [[276, []]]]]],
    [278, 69, 0, 58, [[[], [[276, []]]]]],
    [278, 92, 16, 78, [[[], [[290, []]]]]],
    [278, 204, 39, 56, [[[], [[371, []]]]]],
    [278, 207, 39, 35, [[[], [[382, []]]]]],
    [278, 208, 39, 36, [[[], [[382, []]]]]],
    [278, 209, 39, 37, [[[], [[382, []]]]]],
    [278, 3, 0, 35, [[[], [[276, []]]]]],
    [278, 4, 0, 36, [[[], [[276, []]]]]],
    [278, 5, 0, 37, [[[], [[276, []]]]]],
    [278, 205, 39, 57, [[[], [[371, []]]]]],
    [278, 206, 39, 58, [[[], [[371, []]]]]],
    [278, 93, 15, 78, [[[], [[290, []]]]]],
    [278, 94, 17, 78, [[[], [[290, []]]]]],
    [279, 3, 15, 49, [[[], [[280, []]]]]],
    [279, 6, 16, 49, [[[], [[280, []]]]]],
    [279, 7, 17, 49, [[[], [[280, []]]]]],
    [279, 30, 16, 17, [[[[:sw, 360]], [[406, []], [420, []], [421, []], [420, []], [408, []], [420, []]]]]],
    [280, 3, 15, 0, [[[], [[279, []]]]]],
    [280, 57, 15, 34, [[[], [[381, []]]]]],
    [280, 53, 14, 34, [[[], [[381, []]]]]],
    [280, 55, 13, 34, [[[], [[381, []]]]]],
    [280, 59, 16, 34, [[[], [[381, []]]]]],
    [280, 43, 17, 34, [[[], [[381, []]]]]],
    [280, 4, 14, 0, [[[], [[279, []]]]]],
    [280, 5, 13, 0, [[[], [[279, []]]]]],
    [280, 6, 16, 0, [[[], [[279, []]]]]],
    [280, 7, 17, 0, [[[], [[279, []]]]]],
    [281, 10, 16, 26, [[[], [[216, []]]]]],
    [281, 11, 17, 26, [[[], [[216, []]]]]],
    [282, 3, 8, 29, [[[], [[307, [[:sw, 119]]]]]]],
    [282, 7, 0, 15, [[[], [[39, []]]]]],
    [282, 8, 0, 16, [[[], [[39, []]]]]],
    [282, 9, 0, 17, [[[], [[39, []]]]]],
    [282, 10, 0, 18, [[[], [[39, []]]]]],
    [282, 13, 16, 19, [[[], [[73, []]]]]],
    [282, 14, 17, 19, [[[], [[73, []]]]]],
    [282, 35, 28, 7, [[[], [[41, []]]]]],
    [282, 40, 50, 22, [[[], [[74, []]]]]],
    [282, 68, 70, 14, [[[], [[72, []]]]]],
    [282, 69, 70, 15, [[[], [[72, []]]]]],
    [282, 70, 70, 16, [[[], [[72, []]]]]],
    [282, 71, 60, 30, [[[], [[127, []]]]]],
    [282, 72, 61, 30, [[[], [[127, []]]]]],
    [282, 4, 9, 29, [[[], [[307, [[:sw, 119]]]]]]],
    [282, 2, 7, 29, [[[], [[307, [[:sw, 119]]]]]]],
    [282, 87, 33, 29, [[[], [[308, []]]]]],
    [283, 2, 2, 12, [[[], [[136, []]]]]],
    [283, 1, 2, 11, [[[], [[136, []]]]]],
    [283, 3, 2, 13, [[[], [[136, []]]]]],
    [284, 12, 11, 19, [[[], [[377, []]]]]],
    [284, 13, 12, 19, [[[], [[377, []]]]]],
    [284, 14, 13, 19, [[[], [[377, []]]]]],
    [285, 10, 11, 24, [[[], [[216, []]]]]],
    [285, 11, 10, 24, [[[], [[216, []]]]]],
    [285, 12, 9, 24, [[[], [[216, []]]]]],
    [285, 13, 12, 24, [[[], [[216, []]]]]],
    [285, 14, 13, 24, [[[], [[216, []]]]]],
    [285, 43, 10, 5, [[[], [[289, []]]]]],
    [285, 44, 12, 5, [[[], [[289, []]]]]],
    [286, 3, 10, 10, [[[], []], [[[:sw, 180]], []], [[[:ss, 286, 3, "A"]], [[246, []]]]]],
    [286, 5, 16, 19, [[[], [[246, []]]]]],
    [286, 8, 24, 10, [[[], []], [[[:sw, 181]], []], [[[:ss, 286, 8, "A"]], [[246, []]]]]],
    [286, 9, 17, 19, [[[], [[246, []]]]]],
    [286, 10, 18, 19, [[[], [[246, []]]]]],
    [286, 11, 16, 0, [[[], [[242, []]]]]],
    [286, 12, 17, 0, [[[], [[242, []]]]]],
    [286, 13, 18, 0, [[[], [[242, []]]]]],
    [286, 16, 17, 10, [[[], []], [[[:sw, 227]], [[326, []]]]]],
    [287, 9, 15, 13, [[[], [[288, []]]]]],
    [287, 26, 15, 36, [[[], [[220, []]]]]],
    [287, 27, 14, 36, [[[], [[220, []]]]]],
    [287, 28, 13, 36, [[[], [[220, []]]]]],
    [287, 29, 12, 36, [[[], [[220, []]]]]],
    [287, 30, 11, 36, [[[], [[220, []]]]]],
    [287, 31, 16, 36, [[[], [[220, []]]]]],
    [287, 32, 17, 36, [[[], [[220, []]]]]],
    [287, 33, 18, 36, [[[], [[220, []]]]]],
    [287, 34, 19, 36, [[[], [[220, []]]]]],
    [288, 2, 10, 48, [[[], [[287, []]]]]],
    [288, 3, 9, 48, [[[], [[287, []]]]]],
    [288, 4, 8, 48, [[[], [[287, []]]]]],
    [288, 5, 7, 48, [[[], [[287, []]]]]],
    [288, 6, 6, 48, [[[], [[287, []]]]]],
    [288, 7, 11, 48, [[[], [[287, []]]]]],
    [288, 8, 12, 48, [[[], [[287, []]]]]],
    [288, 9, 13, 48, [[[], [[287, []]]]]],
    [288, 10, 14, 48, [[[], [[287, []]]]]],
    [289, 5, 15, 20, [[[], [[432, [[:vcmp, 134, 3, 1]]]]]]],
    [289, 33, 5, 47, [[[], [[385, []]]]]],
    [289, 36, 10, 6, [[[], [[220, []]]]]],
    [289, 37, 40, 0, [[[], [[291, []]]]]],
    [289, 59, 24, 54, [[[], [[285, []]]]]],
    [289, 60, 23, 54, [[[], [[285, []]]]]],
    [289, 62, 27, 54, [[[], [[285, []]]]]],
    [289, 61, 26, 54, [[[], [[285, []]]]]],
    [289, 58, 25, 54, [[[], [[285, []]]]]],
    [289, 101, 49, 30, [[[], [[293, []]]]]],
    [289, 102, 49, 31, [[[], [[293, []]]]]],
    [289, 103, 49, 32, [[[], [[293, []]]]]],
    [289, 104, 49, 33, [[[], [[293, []]]]]],
    [290, 12, 9, 29, [[[], [[383, []]]]]],
    [290, 16, 9, 0, [[[], [[278, []]]]]],
    [290, 11, 8, 29, [[[], [[383, []]]]]],
    [290, 13, 10, 29, [[[], [[383, []]]]]],
    [290, 14, 8, 0, [[[], [[278, []]]]]],
    [290, 15, 10, 0, [[[], [[278, []]]]]],
    [291, 52, 10, 59, [[[], [[289, []]]]]],
    [291, 54, 10, 0, [[[], [[292, []]]]]],
    [292, 16, 11, 19, [[[], [[291, []]]]]],
    [292, 17, 11, 0, [[[], [[214, []]]], [[[:sw, 197]], [[214, []]]]]],
    [293, 16, 0, 11, [[[], [[289, []]]]]],
    [293, 17, 0, 12, [[[], [[289, []]]]]],
    [293, 18, 0, 10, [[[], [[289, []]]]]],
    [294, 9, 5, 23, [[[], [[434, []]]]]],
    [294, 13, 23, 12, [[[], [[295, []]]]]],
    [294, 23, 0, 12, [[[], [[296, []]]]]],
    [294, 31, 0, 19, [[[], [[296, []]]]]],
    [294, 35, 11, 9, [[[], [[82, []]]]]],
    [294, 36, 12, 9, [[[], [[82, []]]]]],
    [294, 7, 4, 23, [[[], [[434, []]]]]],
    [294, 10, 6, 23, [[[], [[434, []]]]]],
    [294, 14, 23, 13, [[[], [[295, []]]]]],
    [294, 15, 23, 14, [[[], [[295, []]]]]],
    [294, 24, 0, 11, [[[], [[296, []]]]]],
    [294, 25, 0, 13, [[[], [[296, []]]]]],
    [294, 26, 0, 14, [[[], [[296, []]]]]],
    [294, 32, 0, 20, [[[], [[296, []]]]]],
    [294, 33, 0, 21, [[[], [[296, []]]]]],
    [294, 34, 0, 22, [[[], [[296, []]]]]],
    [294, 48, 0, 18, [[[], [[296, []]]]]],
    [294, 53, 23, 11, [[[], [[295, []]]]]],
    [295, 4, 0, 9, [[[], [[294, []]]]]],
    [295, 3, 0, 8, [[[], [[294, []]]]]],
    [295, 2, 0, 7, [[[], [[294, []]]]]],
    [295, 39, 0, 6, [[[], [[294, []]]]]],
    [296, 24, 15, 9, [[[], [[294, []]]]]],
    [296, 25, 15, 10, [[[], [[294, []]]]]],
    [296, 26, 15, 8, [[[], [[294, []]]]]],
    [296, 27, 15, 7, [[[], [[294, []]]]]],
    [296, 33, 2, 15, [[[], [[298, []]]]]],
    [296, 34, 2, 16, [[[], [[298, []]]]]],
    [296, 35, 2, 17, [[[], [[298, []]]]]],
    [296, 36, 2, 18, [[[], [[298, []]]]]],
    [296, 37, 16, 15, [[[], [[294, []]]]]],
    [296, 38, 16, 16, [[[], [[294, []]]]]],
    [296, 39, 16, 17, [[[], [[294, []]]]]],
    [296, 40, 16, 18, [[[], [[294, []]]]]],
    [297, 35, 22, 14, [[[], [[298, []]]]]],
    [297, 60, 1, 0, [[[], [[299, [[:sw, 57], [:vcmp, 10, 16, 0], [:vcmp, 11, 31, 0]], 2]]]]],
    [297, 63, 6, 37, [[[], [[300, []]]]]],
    [297, 64, 5, 37, [[[], [[300, []]]]]],
    [297, 65, 4, 37, [[[], [[300, []]]]]],
    [297, 24, 22, 15, [[[], [[298, []]]]]],
    [297, 36, 22, 16, [[[], [[298, []]]]]],
    [297, 38, 22, 17, [[[], [[298, []]]]]],
    [297, 39, 22, 18, [[[], [[298, []]]]]],
    [297, 40, 22, 19, [[[], [[298, []]]]]],
    [297, 41, 22, 20, [[[], [[298, []]]]]],
    [297, 42, 22, 21, [[[], [[298, []]]]]],
    [297, 43, 22, 22, [[[], [[298, []]]]]],
    [297, 44, 22, 23, [[[], [[298, []]]]]],
    [298, 1, 14, 7, [[[], [[125, [[:item, 233]]]]], [[[:var, 122, 1]], [[125, []]]], [[[:ss, 298, 1, "A"]], [[125, []]]]]],
    [298, 16, 0, 8, [[[], [[297, []]]]]],
    [298, 15, 0, 9, [[[], [[297, []]]]]],
    [298, 14, 0, 10, [[[], [[297, []]]]]],
    [298, 9, 0, 15, [[[], [[297, []]]]]],
    [298, 8, 0, 16, [[[], [[297, []]]]]],
    [298, 5, 0, 17, [[[], [[297, []]]]]],
    [298, 13, 0, 11, [[[], [[297, []]]]]],
    [298, 12, 0, 12, [[[], [[297, []]]]]],
    [298, 11, 0, 13, [[[], [[297, []]]]]],
    [298, 10, 0, 14, [[[], [[297, []]]]]],
    [298, 25, 11, 36, [[[], [[205, []]]]]],
    [298, 125, 24, 11, [[[], [[296, []]]]]],
    [298, 126, 24, 12, [[[], [[296, []]]]]],
    [298, 127, 24, 13, [[[], [[296, []]]]]],
    [298, 128, 24, 14, [[[], [[296, []]]]]],
    [298, 129, 24, 15, [[[], [[296, []]]]]],
    [298, 130, 24, 16, [[[], [[296, []]]]]],
    [298, 131, 24, 10, [[[], [[296, []]]]]],
    [298, 132, 24, 9, [[[], [[296, []]]]]],
    [298, 133, 24, 8, [[[], [[296, []]]]]],
    [298, 134, 24, 7, [[[], [[296, []]]]]],
    [299, 24, 10, 0, [[[], []], [[[:sw, 49]], [[297, []]]]]],
    [299, 53, 16, 26, [[[], [[29, []]]]]],
    [300, 12, 9, 8, [[[], [[297, []]]]]],
    [300, 13, 8, 8, [[[], [[297, []]]]]],
    [300, 14, 10, 8, [[[], [[297, []]]]]],
    [300, 18, 36, 31, [[[], [[434, []]]]]],
    [300, 10, 36, 32, [[[], [[434, []]]]]],
    [300, 11, 36, 33, [[[], [[434, []]]]]],
    [302, 21, 16, 8, [[[], [[154, []]]]]],
    [302, 22, 16, 9, [[[], [[154, []]]]]],
    [302, 23, 16, 10, [[[], [[154, []]]]]],
    [302, 24, 16, 11, [[[], [[154, []]]]]],
    [302, 25, 16, 12, [[[], [[154, []]]]]],
    [302, 26, 16, 13, [[[], [[154, []]]]]],
    [302, 28, 9, 19, [[[], [[435, []]]]]],
    [302, 27, 8, 19, [[[], [[435, []]]]]],
    [302, 29, 10, 19, [[[], [[435, []]]]]],
    [303, 61, 54, 18, [[[], [[33, []]]]]],
    [303, 62, 54, 19, [[[], [[33, []]]]]],
    [303, 63, 54, 20, [[[], [[33, []]]]]],
    [303, 65, 8, 16, [[[], [[35, []]]]]],
    [303, 96, 14, 28, [[[], [[104, []]]]]],
    [303, 100, 26, 43, [[[], []], [[[:ss, 303, 100, "A"]], [[81, []]]], [[[:sw, 41]], [[81, []]]]]],
    [303, 137, 26, 38, [[[], [[305, []]]]]],
    [304, 16, 12, 0, [[[], [[33, []]]]]],
    [305, 30, 60, 14, [[[], [[303, []]]]]],
    [305, 36, 9, 14, [[[], [[303, []]]]]],
    [307, 1, 7, 11, [[[], []], [[[:sw, 119]], [[282, []]]]]],
    [307, 2, 8, 11, [[[], []], [[[:sw, 119]], [[282, []]]]]],
    [307, 12, 34, 28, [[[], [[35, []]]]]],
    [307, 14, 34, 11, [[[], [[37, []]]]]],
    [307, 28, 17, 20, [[[], [[35, []]]]]],
    [307, 30, 34, 21, [[[], [[35, []]]]]],
    [308, 2, 9, 5, [[[], [[282, []]]]]],
    [309, 7, 1, 12, [[[], [[45, []]]]]],
    [309, 10, 8, 4, [[[], [[434, []]]]]],
    [309, 9, 7, 4, [[[], [[434, []]]]]],
    [309, 11, 9, 4, [[[], [[434, []]]]]],
    [309, 12, 10, 4, [[[], [[434, []]]]]],
    [310, 12, 12, 0, [[[], [[434, []]]]]],
    [310, 24, 24, 11, [[[], [[311, []]]]]],
    [310, 23, 24, 12, [[[], [[311, []]]]]],
    [310, 25, 24, 13, [[[], [[311, []]]]]],
    [310, 26, 24, 14, [[[], [[311, []]]]]],
    [310, 27, 24, 15, [[[], [[311, []]]]]],
    [310, 28, 24, 16, [[[], [[311, []]]]]],
    [310, 29, 24, 17, [[[], [[311, []]]]]],
    [310, 30, 24, 18, [[[], [[311, []]]]]],
    [310, 31, 24, 19, [[[], [[311, []]]]]],
    [310, 13, 11, 0, [[[], [[434, []]]]]],
    [310, 14, 13, 0, [[[], [[434, []]]]]],
    [311, 11, 8, 29, [[[], [[92, []]]]]],
    [311, 12, 9, 29, [[[], [[92, []]]]]],
    [311, 13, 10, 29, [[[], [[92, []]]]]],
    [311, 14, 0, 9, [[[], [[310, []]]]]],
    [311, 15, 0, 10, [[[], [[310, []]]]]],
    [311, 16, 0, 11, [[[], [[310, []]]]]],
    [311, 17, 0, 12, [[[], [[310, []]]]]],
    [311, 18, 0, 13, [[[], [[310, []]]]]],
    [311, 19, 0, 14, [[[], [[310, []]]]]],
    [311, 20, 0, 15, [[[], [[310, []]]]]],
    [311, 21, 0, 16, [[[], [[310, []]]]]],
    [311, 22, 0, 17, [[[], [[310, []]]]]],
    [311, 23, 0, 18, [[[], [[310, []]]]]],
    [311, 43, 3, 25, [[[], [[312, []]]]]],
    [312, 2, 9, 6, [[[], []], [[[:ss, 312, 2, "A"]], [[311, []]]], [[[:ss, 312, 2, "B"]], [[311, []]]]]],
    [313, 113, 70, 29, [[[], [[153, []]]]]],
    [313, 215, 39, 23, [[[], [[156, []]]]]],
    [313, 216, 38, 23, [[[], [[156, []]]]]],
    [313, 217, 40, 23, [[[], [[156, []]]]]],
    [313, 225, 97, 15, [[[], [[314, []]]]]],
    [313, 74, 51, 17, [[[], [[200, []]]]]],
    [313, 75, 52, 17, [[[], [[200, []]]]]],
    [313, 50, 75, 8, [[[], [[200, []]]]]],
    [313, 132, 24, 29, [[[], [[155, []]]]]],
    [313, 187, 44, 53, [[[], [[190, []]]]]],
    [313, 310, 43, 53, [[[], [[190, []]]]]],
    [313, 315, 45, 53, [[[], [[190, []]]]]],
    [313, 316, 46, 53, [[[], [[190, []]]]]],
    [313, 25, 69, 29, [[[], [[153, []]]]]],
    [313, 26, 71, 29, [[[], [[153, []]]]]],
    [313, 37, 45, 13, [[[], [[378, []]]]]],
    [313, 44, 95, 0, [[[], [[378, []]]]]],
    [313, 46, 96, 15, [[[], [[314, []]]]]],
    [313, 47, 98, 15, [[[], [[314, []]]]]],
    [313, 63, 87, 46, [[[], [[314, []]]]]],
    [313, 65, 87, 47, [[[], [[314, []]]]]],
    [313, 67, 87, 48, [[[], [[314, []]]]]],
    [313, 89, 69, 35, [[[], [[153, []]]]]],
    [313, 38, 44, 13, [[[], [[378, []]]]]],
    [313, 39, 46, 13, [[[], [[378, []]]]]],
    [313, 42, 94, 0, [[[], [[378, []]]]]],
    [313, 45, 96, 0, [[[], [[378, []]]]]],
    [314, 22, 6, 3, [[[], [[313, []]]]]],
    [314, 23, 0, 14, [[[], [[313, []]]]]],
    [314, 28, 22, 22, [[[], [[346, []]]]]],
    [314, 27, 23, 22, [[[], [[346, []]]]]],
    [314, 29, 24, 22, [[[], [[346, []]]]]],
    [314, 19, 5, 3, [[[], [[313, []]]]]],
    [314, 25, 7, 3, [[[], [[313, []]]]]],
    [314, 24, 0, 15, [[[], [[313, []]]]]],
    [314, 12, 0, 16, [[[], [[313, []]]]]],
    [315, 21, 14, 4, [[[], [[330, []]]]]],
    [315, 32, 13, 28, [[[], [[334, []]]]]],
    [315, 51, 21, 2, [[[], [[390, []]]]]],
    [316, 10, 11, 24, [[[], [[257, []]]]]],
    [316, 11, 12, 24, [[[], [[257, []]]]]],
    [316, 12, 13, 24, [[[], [[257, []]]]]],
    [316, 21, 5, 5, [[[], [[317, []]]]]],
    [316, 22, 6, 5, [[[], [[317, []]]]]],
    [316, 23, 4, 5, [[[], [[317, []]]]]],
    [316, 24, 19, 5, [[[], [[333, []]]]]],
    [316, 25, 18, 5, [[[], [[333, []]]]]],
    [316, 26, 20, 5, [[[], [[333, []]]]]],
    [317, 13, 27, 11, [[[], [[318, []]]]]],
    [317, 27, 28, 33, [[[], [[316, []]]]]],
    [317, 34, 4, 11, [[[], [[327, []]]]]],
    [317, 37, 34, 24, [[[], [[330, []]]]]],
    [317, 38, 34, 25, [[[], [[330, []]]]]],
    [317, 45, 11, 8, [[[], [[389, []]]]]],
    [318, 10, 11, 29, [[[], [[317, []]]]]],
    [318, 31, 32, 20, [[[], [[329, []]]]]],
    [318, 41, 33, 0, [[[], [[332, []]]]]],
    [318, 42, 34, 0, [[[], [[332, []]]]]],
    [318, 43, 35, 0, [[[], [[332, []]]]]],
    [318, 110, 21, 29, [[[], [[330, []]]], [[[:ss, 318, 110, "A"]], [[330, []]]]]],
    [319, 7, 14, 5, [[[], [[336, []]]]]],
    [319, 13, 14, 28, [[[], [[211, []]]]]],
    [320, 4, 10, 13, [[[], [[254, []]]]]],
    [320, 5, 10, 8, [[[], [[321, []]]]]],
    [321, 2, 10, 7, [[[[:var, 79, 4]], [[360, [], 1]]], [[[:sw, 558]], []], [[[:sw, 471]], []]]],
    [321, 3, 1, 0, [[[], [[320, []]]]]],
    [321, 4, 21, 5, [[[], [[360, [[:sw, 558]]]]]]],
    [321, 5, 22, 5, [[[], [[360, [[:sw, 558]]]]]]],
    [322, 53, 10, 22, [[[], [[246, []]]]]],
    [322, 30, 29, 26, [[[], [[323, []]]]]],
    [322, 31, 29, 27, [[[], [[323, []]]]]],
    [322, 39, 16, 1, [[[], [[246, []]]]]],
    [323, 53, 52, 10, [[[], [[246, []]]]]],
    [323, 3, 5, 13, [[[], [[322, []]]]]],
    [323, 4, 5, 14, [[[], [[322, []]]]]],
    [323, 27, 29, 6, [[[], [[325, []]]]]],
    [323, 38, 8, 7, [[[], [[324, []]]]]],
    [323, 39, 9, 7, [[[], [[324, []]]]]],
    [323, 40, 10, 7, [[[], [[324, []]]]]],
    [324, 2, 6, 1, [[[], [[246, []]]]]],
    [324, 23, 6, 32, [[[], [[323, []]]]]],
    [324, 24, 7, 32, [[[], [[323, []]]]]],
    [324, 25, 8, 32, [[[], [[323, []]]]]],
    [324, 22, 9, 32, [[[], [[323, []]]]]],
    [324, 26, 10, 32, [[[], [[323, []]]]]],
    [324, 27, 11, 32, [[[], [[323, []]]]]],
    [324, 28, 12, 32, [[[], [[323, []]]]]],
    [325, 12, 10, 15, [[[], [[323, []]]]]],
    [327, 4, 18, 33, [[[], [[317, []]]]]],
    [328, 3, 12, 4, [[[], [[335, []]]]]],
    [329, 3, 11, 16, [[[], [[318, []]]]]],
    [329, 4, 10, 16, [[[], [[318, []]]]]],
    [329, 5, 12, 16, [[[], [[318, []]]]]],
    [329, 6, 13, 16, [[[], [[318, []]]]]],
    [329, 7, 14, 16, [[[], [[318, []]]]]],
    [329, 8, 5, 0, [[[], [[367, []]]]]],
    [330, 2, 19, 15, [[[], [[315, []]]]]],
    [330, 25, 3, 11, [[[], [[317, []]]]]],
    [330, 27, 3, 12, [[[], [[317, []]]]]],
    [330, 40, 15, 22, [[[], [[333, []]]]]],
    [330, 41, 15, 10, [[[[:sw, 255]], [[318, []]]]]],
    [331, 5, 2, 0, [[[], [[328, [], 2]]]]],
    [332, 16, 12, 24, [[[], [[318, []]]]]],
    [332, 17, 11, 24, [[[], [[318, []]]]]],
    [332, 18, 13, 24, [[[], [[318, []]]]]],
    [332, 19, 12, 13, [[[], [[331, []]]], [[[:sw, 222]], []]]],
    [332, 2, 0, 24, [[[], [[331, []]]]]],
    [332, 39, 12, 11, [[[], [[331, []]]]]],
    [333, 9, 12, 6, [[[], [[330, []]]]]],
    [333, 10, 11, 21, [[[], [[316, []]]], [[[:sw, 184]], [[316, []]]]]],
    [333, 11, 12, 21, [[[], [[316, []]]], [[[:sw, 184]], [[316, []]]]]],
    [333, 12, 13, 21, [[[], [[316, []]]], [[[:sw, 184]], [[316, []]]]]],
    [334, 3, 7, 0, [[[], [[315, []]]]]],
    [334, 4, 7, 29, [[[], [[184, []]]], [[[:ss, 334, 4, "A"]], [[184, []]]]]],
    [335, 54, 17, 31, [[[], [[328, []]]]]],
    [335, 55, 18, 31, [[[], [[328, []]]]]],
    [335, 56, 19, 31, [[[], [[328, []]]]]],
    [336, 43, 27, 16, [[[], [[338, []]]]]],
    [336, 47, 14, 31, [[[], [[319, []]]]]],
    [336, 48, 13, 31, [[[], [[319, []]]]]],
    [336, 49, 15, 31, [[[], [[319, []]]]]],
    [336, 93, 13, 4, [[[], [[428, []]]]]],
    [336, 94, 14, 4, [[[], [[428, []]]]]],
    [336, 95, 15, 4, [[[], [[428, []]]]]],
    [337, 15, 13, 18, [[[], [[369, []]]]]],
    [337, 16, 5, 17, [[[], [[429, []]]]]],
    [337, 20, 12, 26, [[[], [[342, []]]]]],
    [337, 21, 13, 26, [[[], [[342, []]]]]],
    [337, 22, 14, 26, [[[], [[342, []]]]]],
    [337, 30, 21, 17, [[[], [[392, []]]]]],
    [337, 31, 21, 18, [[[], [[392, []]]]]],
    [337, 32, 21, 19, [[[], [[392, []]]]]],
    [337, 17, 5, 18, [[[], [[429, []]]]]],
    [337, 18, 5, 19, [[[], [[429, []]]]]],
    [338, 12, 32, 17, [[[], [[336, []]]]]],
    [338, 11, 24, 3, [[[], [[342, []]]]]],
    [338, 39, 25, 3, [[[], [[342, []]]]]],
    [338, 40, 26, 3, [[[], [[342, []]]]]],
    [338, 41, 4, 20, [[[], [[339, []]]]]],
    [338, 98, 0, 26, [[[], [[430, []]]]]],
    [338, 99, 0, 27, [[[], [[430, []]]]]],
    [339, 21, 8, 21, [[[], [[340, []]]]]],
    [339, 26, 18, 20, [[[], [[341, []]]]]],
    [339, 30, 13, 24, [[[], [[343, []]]]]],
    [339, 31, 12, 24, [[[], [[343, []]]]]],
    [339, 32, 14, 24, [[[], [[343, []]]]]],
    [340, 49, 10, 5, [[[], [[339, []]]]]],
    [340, 5, 14, 13, [[[], [[379, []]]]]],
    [341, 13, 11, 7, [[[], [[339, []]]]]],
    [341, 14, 10, 7, [[[], [[339, []]]]]],
    [341, 16, 12, 7, [[[], [[339, []]]]]],
    [341, 17, 13, 7, [[[], [[339, []]]]]],
    [342, 3, 10, 29, [[[], [[338, []]]]]],
    [342, 4, 11, 29, [[[], [[338, []]]]]],
    [342, 5, 12, 29, [[[], [[338, []]]]]],
    [342, 6, 13, 29, [[[], [[338, []]]]]],
    [342, 7, 14, 29, [[[], [[338, []]]]]],
    [342, 8, 10, 0, [[[], [[337, []]]]]],
    [342, 9, 11, 0, [[[], [[337, []]]]]],
    [342, 10, 12, 0, [[[], [[337, []]]]]],
    [342, 11, 13, 0, [[[], [[337, []]]]]],
    [342, 12, 14, 0, [[[], [[337, []]]]]],
    [343, 2, 11, 6, [[[], [[339, []]]]]],
    [343, 36, 11, 12, [[[], []], [[[:ss, 343, 36, "A"]], [[364, [], 2]]], [[[:ss, 343, 36, "B"]], [[364, []]]]]],
    [344, 114, 29, 14, [[[], [[152, []]]]]],
    [344, 182, 19, 6, [[[], [[155, []]]]]],
    [344, 142, 20, 6, [[[], [[155, []]]]]],
    [345, 120, 19, 42, [[[], []], [[[:ss, 345, 120, "A"]], [[131, []]]]]],
    [345, 279, 14, 32, [[[], [[155, []]]]]],
    [345, 280, 19, 32, [[[], [[155, []]]]]],
    [345, 121, 14, 42, [[[], [[201, []]]]]],
    [346, 51, 5, 0, [[[], [[314, []]]]]],
    [346, 52, 6, 0, [[[], [[314, []]]]]],
    [346, 53, 7, 0, [[[], [[314, []]]]]],
    [346, 64, 15, 9, [[[], [[87, []]]]]],
    [347, 31, 0, 10, [[[], [[72, []]]]]],
    [347, 32, 0, 11, [[[], [[72, []]]]]],
    [347, 33, 0, 12, [[[], [[72, []]]]]],
    [347, 102, 40, 30, [[[], [[349, []]]]]],
    [347, 103, 41, 30, [[[], [[349, []]]]]],
    [347, 104, 42, 30, [[[], [[349, []]]]]],
    [347, 105, 43, 30, [[[], [[349, []]]]]],
    [347, 106, 44, 30, [[[], [[349, []]]]]],
    [347, 172, 34, 8, [[[], []], [[[:ss, 347, 172, "A"]], [[349, []]]]]],
    [347, 242, 5, 22, [[[], []], [[[:ss, 347, 242, "A"]], [[425, []]]]]],
    [349, 45, 3, 18, [[[], [[347, []]]]]],
    [349, 46, 2, 18, [[[], [[347, []]]]]],
    [349, 47, 1, 18, [[[], [[347, []]]]]],
    [349, 76, 9, 0, [[[[:sw, 1]], []], [[[:sw, 244]], [[347, []]]]]],
    [349, 88, 27, 20, [[[], [[352, []]]]]],
    [349, 92, 28, 20, [[[], [[352, []]]]]],
    [349, 93, 7, 6, [[[], [[103, []]]]]],
    [349, 94, 8, 6, [[[], [[103, []]]]]],
    [349, 97, 19, 14, [[[], []], [[[:sw, 249]], [[351, []]]]]],
    [349, 105, 19, 8, [[[], [[353, []]]]]],
    [349, 106, 20, 8, [[[], [[353, []]]]]],
    [349, 107, 15, 26, [[[], [[350, []]]]]],
    [349, 98, 20, 14, [[[], []], [[[:sw, 249]], [[351, []]]]]],
    [350, 51, 5, 19, [[[], [[203, []]]]]],
    [350, 52, 26, 20, [[[], [[93, []]]]]],
    [350, 53, 27, 20, [[[], [[93, []]]]]],
    [350, 54, 28, 20, [[[], [[93, []]]]]],
    [350, 94, 8, 3, [[[], [[351, []]]]]],
    [350, 96, 9, 3, [[[], [[351, []]]]]],
    [350, 97, 1, 0, [[[], [[349, []]]]]],
    [351, 9, 21, 12, [[[], [[352, []]]]]],
    [351, 16, 13, 21, [[[], [[350, []]]]]],
    [351, 7, 8, 5, [[[], []], [[[:item, 179]], [[349, []]]], [[[:sw, 249]], [[349, []]]]]],
    [351, 18, 16, 8, [[[], [[354, []]]]]],
    [352, 4, 11, 14, [[[], [[349, []]]]]],
    [352, 5, 11, 10, [[[], [[351, []]]]]],
    [353, 16, 9, 15, [[[], [[349, []]]]]],
    [353, 17, 10, 15, [[[], [[349, []]]]]],
    [353, 24, 17, 9, [[[], [[355, []]]]]],
    [354, 5, 17, 18, [[[], [[351, []]]]]],
    [354, 6, 16, 18, [[[], [[351, []]]]]],
    [354, 7, 18, 18, [[[], [[351, []]]]]],
    [355, 11, 9, 2, [[[], [[353, []]]]]],
    [356, 23, 23, 9, [[[], [[105, []]]]]],
    [356, 24, 24, 9, [[[], [[105, []]]]]],
    [356, 4, 24, 23, [[[], []], [[[:var, 88, 2]], [[357, []]]]]],
    [356, 3, 23, 23, [[[], []], [[[:var, 88, 2]], [[357, []]]]]],
    [357, 7, 4, 9, [[[], [[437, []]]]]],
    [357, 10, 10, 6, [[[], [[356, []]]]]],
    [357, 11, 11, 6, [[[], [[356, []]]]]],
    [357, 8, 4, 10, [[[], [[437, []]]]]],
    [357, 9, 4, 11, [[[], [[437, []]]]]],
    [358, 4, 3, 17, [[[], [[48, []]]]]],
    [358, 5, 3, 18, [[[], [[48, []]]]]],
    [358, 6, 21, 17, [[[], [[359, []]]]]],
    [358, 7, 21, 18, [[[], [[359, []]]]]],
    [359, 2, 12, 8, [[[], [[75, []]]]]],
    [359, 4, 2, 12, [[[], [[358, []]]]]],
    [359, 5, 2, 13, [[[], [[358, []]]]]],
    [359, 7, 12, 19, [[[], []], [[[:ss, 359, 7, "A"]], [[28, []]]]]],
    [360, 5, 0, 0, [[[], [[321, [], 2]]], [[[:ss, 360, 5, "A"]], []]]],
    [360, 6, 12, 14, [[[], [[321, []]]]]],
    [360, 7, 13, 14, [[[], [[321, []]]]]],
    [361, 7, 12, 15, [[[], [[215, []]]]]],
    [361, 12, 1, 0, [[[], [[215, [], 2]]], [[[:ss, 361, 12, "A"]], []], [[[:sw, 352]], []]]],
    [362, 24, 36, 14, [[[], [[56, []]]]]],
    [362, 10, 41, 11, [[[], []], [[[:sw, 18]], [[20, []]]]]],
    [362, 12, 41, 10, [[[], []], [[[:sw, 18]], [[20, []]]]]],
    [362, 11, 41, 12, [[[], []], [[[:sw, 18]], [[20, []]]]]],
    [363, 2, 0, 57, [[[], [[20, []]]]]],
    [363, 12, 0, 58, [[[], [[20, []]]]]],
    [363, 3, 0, 59, [[[], [[20, []]]]]],
    [364, 56, 11, 4, [[[], [[338, []]]]]],
    [364, 57, 12, 4, [[[], [[338, []]]]]],
    [366, 8, 14, 10, [[[], [[367, []]]]]],
    [366, 59, 10, 21, [[[], [[56, []]]]]],
    [366, 62, 10, 2, [[[[:sw, 57], [:actor, 7]], [[362, []]]]]],
    [366, 64, 10, 10, [[[], [[148, []]]]]],
    [366, 65, 6, 10, [[[], [[57, []]]]]],
    [367, 70, 9, 18, [[[], [[329, []]]]]],
    [367, 15, 9, 4, [[[], [[366, []]]]]],
    [369, 29, 22, 18, [[[[:sw, 266]], [[337, []]]]]],
    [371, 19, 0, 21, [[[], [[278, []]]]]],
    [371, 20, 0, 22, [[[], [[278, []]]]]],
    [371, 21, 0, 23, [[[], [[278, []]]]]],
    [372, 1, 0, 0, [[[], [[11, [[:sw, 306]], 2], [44, [], 2]]]]],
    [373, 30, 13, 5, [[[], [[123, []]]]]],
    [373, 31, 14, 5, [[[], [[123, []]]]]],
    [373, 102, 36, 39, [[[], [[119, []]]]]],
    [373, 103, 0, 28, [[[], [[269, []]]]]],
    [373, 104, 0, 29, [[[], [[269, []]]]]],
    [373, 105, 0, 30, [[[], [[269, []]]]]],
    [373, 106, 0, 31, [[[], [[269, []]]]]],
    [373, 107, 36, 24, [[[], [[119, []]]]]],
    [373, 109, 44, 40, [[[], [[374, []]]]]],
    [373, 110, 44, 41, [[[], [[374, []]]]]],
    [373, 111, 44, 42, [[[], [[374, []]]]]],
    [373, 132, 16, 9, [[[], []], [[[:sw, 544]], [[121, []]]]]],
    [374, 28, 1, 11, [[[], [[373, []]]]]],
    [374, 29, 1, 12, [[[], [[373, []]]]]],
    [375, 46, 11, 21, [[[], [[267, []]]]]],
    [375, 47, 12, 21, [[[], [[267, []]]]]],
    [375, 48, 13, 21, [[[], [[267, []]]]]],
    [376, 98, 13, 3, [[[], [[267, []]]]]],
    [376, 99, 14, 3, [[[], [[267, []]]]]],
    [376, 100, 15, 3, [[[], [[267, []]]]]],
    [376, 110, 14, 26, [[[], [[270, []]]]]],
    [376, 107, 13, 26, [[[], [[270, []]]]]],
    [376, 108, 12, 26, [[[], [[270, []]]]]],
    [376, 109, 11, 26, [[[], [[270, []]]]]],
    [376, 111, 15, 26, [[[], [[270, []]]]]],
    [376, 112, 16, 26, [[[], [[270, []]]]]],
    [376, 113, 17, 26, [[[], [[270, []]]]]],
    [377, 15, 9, 2, [[[], [[219, []]]]]],
    [377, 16, 10, 2, [[[], [[219, []]]]]],
    [377, 17, 11, 2, [[[], [[219, []]]]]],
    [377, 18, 12, 2, [[[], [[219, []]]]]],
    [377, 19, 13, 2, [[[], [[219, []]]]]],
    [377, 20, 9, 23, [[[], [[68, []]]]]],
    [377, 21, 10, 23, [[[], [[68, []]]]]],
    [377, 22, 11, 23, [[[], [[68, []]]]]],
    [377, 23, 12, 23, [[[], [[68, []]]]]],
    [377, 24, 13, 23, [[[], [[68, []]]]]],
    [377, 50, 6, 4, [[[], [[284, []]]]]],
    [377, 51, 5, 4, [[[], [[284, []]]]]],
    [377, 52, 7, 4, [[[], [[284, []]]]]],
    [378, 15, 5, 9, [[[], []], [[[:sw, 25]], [[12, []]]]]],
    [378, 19, 38, 8, [[[], [[207, [[:vcmp, 122, 3, 1]]], [207, [[:item, 186]]]]], [[[:ss, 378, 19, "A"]], [[207, []]]]]],
    [378, 29, 6, 30, [[[], [[313, []]]]]],
    [378, 30, 5, 30, [[[], [[313, []]]]]],
    [378, 31, 4, 30, [[[], [[313, []]]]]],
    [378, 43, 36, 30, [[[], [[313, []]]]]],
    [378, 44, 37, 30, [[[], [[313, []]]]]],
    [378, 45, 38, 30, [[[], [[313, []]]]]],
    [378, 64, 25, 7, [[[], [[129, []]]]]],
    [378, 65, 26, 7, [[[], [[129, []]]]]],
    [378, 92, 34, 8, [[[], []], [[[:ss, 378, 92, "A"]], [[424, []]]]]],
    [379, 3, 0, 16, [[[], [[340, []]]]]],
    [380, 4, 12, 24, [[[], [[264, []]]]]],
    [381, 5, 12, 15, [[[], [[280, []]]]]],
    [381, 6, 11, 15, [[[], [[280, []]]]]],
    [381, 7, 13, 15, [[[], [[280, []]]]]],
    [381, 8, 11, 24, [[[], [[383, []]]]]],
    [381, 9, 12, 24, [[[], [[383, []]]]]],
    [381, 10, 13, 24, [[[], [[383, []]]]]],
    [382, 52, 0, 21, [[[], [[278, []]]]]],
    [382, 53, 0, 22, [[[], [[278, []]]]]],
    [382, 54, 0, 23, [[[], [[278, []]]]]],
    [382, 55, 0, 24, [[[], [[278, []]]]]],
    [382, 56, 0, 25, [[[], [[278, []]]]]],
    [382, 57, 0, 26, [[[], [[278, []]]]]],
    [383, 4, 4, 7, [[[], [[290, []]]]]],
    [383, 5, 5, 7, [[[], [[290, []]]]]],
    [383, 6, 6, 7, [[[], [[290, []]]]]],
    [383, 11, 10, 12, [[[], [[381, []]]]]],
    [383, 10, 9, 12, [[[], [[381, []]]]]],
    [383, 12, 11, 12, [[[], [[381, []]]]]],
    [384, 5, 6, 7, [[[], [[189, []]]]]],
    [385, 7, 21, 31, [[[], [[386, []]]]]],
    [385, 8, 22, 31, [[[], [[386, []]]]]],
    [385, 64, 6, 3, [[[], [[289, []]]]]],
    [385, 54, 4, 29, [[[], []], [[[:sw, 275]], [[388, []]]]]],
    [386, 19, 12, 20, [[[], [[385, []]]]]],
    [387, 2, 8, 5, [[[], [[197, []]]]]],
    [388, 15, 5, 6, [[[], [[385, []]]]]],
    [389, 20, 9, 15, [[[], [[317, []]]]]],
    [390, 2, 15, 25, [[[], [[315, []]]]]],
    [390, 3, 14, 25, [[[], [[315, []]]]]],
    [390, 4, 13, 25, [[[], [[315, []]]]]],
    [390, 5, 16, 25, [[[], [[315, []]]]]],
    [390, 6, 17, 25, [[[], [[315, []]]]]],
    [390, 11, 15, 3, [[[], [[391, []]]]]],
    [391, 65, 10, 29, [[[], [[390, []]]]]],
    [391, 66, 11, 29, [[[], [[390, []]]]]],
    [391, 67, 12, 29, [[[], [[390, []]]]]],
    [391, 81, 19, 1, [[[], [[427, []]]]]],
    [392, 27, 18, 7, [[[], [[396, []]]]]],
    [392, 42, 0, 11, [[[], [[337, []]]]]],
    [392, 43, 0, 12, [[[], [[337, []]]]]],
    [392, 44, 0, 13, [[[], [[337, []]]]]],
    [393, 63, 10, 20, [[[], [[392, []]]]]],
    [393, 66, 10, 0, [[[], [[394, []]]]]],
    [394, 78, 5, 29, [[[], [[393, []]]]]],
    [394, 79, 4, 29, [[[], [[393, []]]]]],
    [394, 80, 7, 29, [[[], [[393, []]]]]],
    [394, 81, 6, 29, [[[], [[393, []]]]]],
    [394, 117, 34, 15, [[[], [[395, []]]]]],
    [394, 118, 34, 16, [[[], [[395, []]]]]],
    [394, 119, 34, 12, [[[], [[395, []]]]]],
    [394, 120, 34, 18, [[[], [[395, []]]]]],
    [394, 143, 15, 15, [[[], []], [[[:ss, 394, 143, "A"]], [[441, []]]]]],
    [395, 41, 29, 17, [[[], [[397, []]]]]],
    [395, 58, 0, 15, [[[], [[394, []]]]]],
    [395, 59, 0, 16, [[[], [[394, []]]]]],
    [395, 60, 0, 17, [[[], [[394, []]]]]],
    [395, 61, 29, 16, [[[], [[397, []]]]]],
    [395, 62, 29, 15, [[[], [[397, []]]]]],
    [396, 5, 12, 24, [[[], [[392, []]]]]],
    [396, 6, 11, 24, [[[], [[392, []]]]]],
    [396, 7, 10, 24, [[[], [[392, []]]]]],
    [396, 8, 9, 24, [[[], [[392, []]]]]],
    [396, 9, 13, 24, [[[], [[392, []]]]]],
    [396, 10, 14, 24, [[[], [[392, []]]]]],
    [396, 11, 15, 24, [[[], [[392, []]]]]],
    [396, 12, 12, 20, [[[], [[393, [[:item, 240]]]]]]],
    [397, 2, 0, 13, [[[], [[395, []]]]]],
    [397, 3, 0, 14, [[[], [[395, []]]]]],
    [397, 4, 0, 15, [[[], [[395, []]]]]],
    [397, 54, 35, 25, [[[], [[398, []]]]]],
    [397, 73, 35, 24, [[[], [[398, []]]]]],
    [397, 74, 35, 26, [[[], [[398, []]]]]],
    [397, 75, 35, 27, [[[], [[398, []]]]]],
    [397, 76, 35, 23, [[[], [[398, []]]]]],
    [397, 77, 35, 28, [[[], [[398, []]]]]],
    [397, 132, 32, 22, [[[[:sw, 629]], [[444, []]]]]],
    [398, 82, 3, 20, [[[], [[397, []]]]]],
    [398, 86, 3, 5, [[[], [[446, []]]]]],
    [399, 19, 19, 13, [[[], [[446, []]]]]],
    [399, 35, 0, 13, [[[], [[400, []]]]]],
    [399, 36, 0, 14, [[[], [[400, []]]]]],
    [399, 37, 0, 15, [[[], [[400, []]]]]],
    [399, 38, 0, 12, [[[], [[400, []]]]]],
    [399, 39, 0, 11, [[[], [[400, []]]]]],
    [399, 40, 0, 10, [[[], [[400, []]]]]],
    [399, 41, 0, 9, [[[], [[400, []]]]]],
    [399, 20, 19, 12, [[[], [[446, []]]]]],
    [399, 18, 19, 14, [[[], [[446, []]]]]],
    [399, 17, 19, 15, [[[], [[446, []]]]]],
    [399, 16, 19, 16, [[[], [[446, []]]]]],
    [399, 15, 19, 17, [[[], [[446, []]]]]],
    [399, 14, 19, 18, [[[], [[446, []]]]]],
    [399, 21, 19, 19, [[[], [[446, []]]]]],
    [400, 22, 2, 5, [[[], [[401, []]]]]],
    [400, 23, 3, 5, [[[], [[401, []]]]]],
    [400, 24, 4, 5, [[[], [[401, []]]]]],
    [400, 25, 24, 13, [[[], [[399, []]]]]],
    [400, 26, 24, 14, [[[], [[399, []]]]]],
    [400, 27, 24, 15, [[[], [[399, []]]]]],
    [400, 30, 0, 13, [[[], [[442, []]]]]],
    [400, 31, 0, 12, [[[], [[442, []]]]]],
    [400, 32, 0, 14, [[[], [[442, []]]]]],
    [400, 33, 0, 15, [[[], [[442, []]]]]],
    [400, 34, 0, 16, [[[], [[442, []]]]]],
    [401, 5, 2, 0, [[[], [[402, []]]]]],
    [401, 18, 2, 24, [[[], [[400, []]]]]],
    [401, 22, 4, 24, [[[], [[400, []]]]]],
    [401, 23, 5, 24, [[[], [[400, []]]]]],
    [401, 24, 3, 24, [[[], [[400, []]]]]],
    [401, 25, 3, 0, [[[], [[402, []]]]]],
    [401, 26, 4, 0, [[[], [[402, []]]]]],
    [401, 27, 5, 0, [[[], [[402, []]]]]],
    [402, 12, 5, 14, [[[], [[401, []]]]]],
    [402, 13, 19, 9, [[[], [[403, []]]]]],
    [402, 16, 19, 10, [[[], [[403, []]]]]],
    [403, 13, 0, 11, [[[], [[402, []]]]]],
    [403, 14, 0, 12, [[[], [[402, []]]]]],
    [403, 15, 0, 13, [[[], [[402, []]]]]],
    [403, 16, 2, 12, [[[], [[434, []]]]]],
    [405, 1, 0, 0, [[[], [[404, [], 2]]]]],
    [406, 45, 12, 18, [[[], []], [[[:ss, 406, 45, "A"]], [[407, [], 2]]]]],
    [407, 22, 15, 10, [[[], [[419, []]]], [[[:ss, 407, 22, "A"]], []]]],
    [408, 19, 1, 0, [[[], [[410, [], 2]]]]],
    [409, 16, 0, 1, [[[], [[238, [], 2]]]]],
    [410, 59, 1, 0, [[[], [[411, [], 2]]]]],
    [411, 5, 12, 12, [[[], [[236, [], 2]]]]],
    [413, 1, 1, 0, [[[], [[409, [], 2]]]]],
    [419, 5, 0, 0, [[[], [[237, [], 2]]]]],
    [420, 2, 13, 10, [[[], [[440, [[:sw, 924]]]]]]],
    [420, 15, 11, 12, [[[], [[372, []]]]]],
    [421, 28, 1, 0, [[[], [[413, [], 2]]]]],
    [422, 28, 15, 16, [[[], [[51, []]]]]],
    [422, 31, 8, 16, [[[], [[52, []]]]]],
    [422, 32, 7, 16, [[[], [[52, []]]]]],
    [422, 33, 6, 16, [[[], [[52, []]]]]],
    [422, 34, 5, 16, [[[], [[52, []]]]]],
    [422, 35, 4, 16, [[[], [[52, []]]]]],
    [422, 27, 16, 16, [[[], [[51, []]]]]],
    [422, 26, 17, 16, [[[], [[51, []]]]]],
    [422, 29, 18, 16, [[[], [[51, []]]]]],
    [422, 30, 19, 16, [[[], [[51, []]]]]],
    [423, 30, 11, 23, [[[], [[430, []]]]]],
    [424, 5, 9, 13, [[[], [[378, []]]]]],
    [424, 6, 8, 13, [[[], [[378, []]]]]],
    [424, 7, 10, 13, [[[], [[378, []]]]]],
    [425, 5, 9, 17, [[[], [[347, []]]]]],
    [425, 4, 10, 17, [[[], [[347, []]]]]],
    [425, 3, 11, 17, [[[], [[347, []]]]]],
    [426, 14, 3, 19, [[[], [[262, []]]]]],
    [426, 15, 4, 19, [[[], [[262, []]]]]],
    [426, 16, 5, 19, [[[], [[262, []]]]]],
    [426, 17, 19, 13, [[[], [[254, []]]]]],
    [426, 18, 19, 14, [[[], [[254, []]]]]],
    [427, 15, 9, 28, [[[], [[391, []]]]]],
    [428, 8, 18, 19, [[[], [[336, []]]]]],
    [428, 9, 17, 19, [[[], [[336, []]]]]],
    [428, 10, 16, 19, [[[], [[336, []]]]]],
    [428, 11, 19, 19, [[[], [[336, []]]]]],
    [428, 12, 20, 19, [[[], [[336, []]]]]],
    [428, 60, 36, 9, [[[], [[429, []]]]]],
    [428, 61, 36, 8, [[[], [[429, []]]]]],
    [428, 62, 36, 7, [[[], [[429, []]]]]],
    [428, 63, 36, 6, [[[], [[429, []]]]]],
    [428, 64, 36, 10, [[[], [[429, []]]]]],
    [428, 65, 36, 11, [[[], [[429, []]]]]],
    [428, 66, 36, 12, [[[], [[429, []]]]]],
    [428, 67, 36, 13, [[[], [[429, []]]]]],
    [429, 7, 39, 9, [[[], [[337, []]]]]],
    [429, 8, 39, 10, [[[], [[337, []]]]]],
    [429, 9, 39, 11, [[[], [[337, []]]]]],
    [429, 19, 0, 9, [[[], [[428, []]]]]],
    [429, 20, 0, 8, [[[], [[428, []]]]]],
    [429, 21, 0, 10, [[[], [[428, []]]]]],
    [430, 3, 15, 24, [[[], [[423, []]]]]],
    [430, 4, 19, 13, [[[], [[338, []]]]]],
    [430, 5, 19, 12, [[[], [[338, []]]]]],
    [430, 6, 19, 14, [[[], [[338, []]]]]],
    [430, 7, 19, 15, [[[], [[338, []]]]]],
    [431, 5, 9, 15, [[[], [[253, []]]]]],
    [432, 12, 9, 17, [[[], [[289, []]]]]],
    [432, 19, 13, 15, [[[], [[433, []]]]]],
    [432, 20, 14, 15, [[[], [[433, []]]]]],
    [433, 1, 6, 4, [[[], [[432, []]]]]],
    [433, 2, 7, 4, [[[], [[432, []]]]]],
    [434, 8, 20, 4, [[[], [[294, []]]]]],
    [434, 9, 21, 4, [[[], [[294, []]]]]],
    [434, 10, 22, 4, [[[], [[294, []]]]]],
    [434, 11, 14, 29, [[[], [[108, []]]]]],
    [434, 12, 35, 33, [[[], [[8, []]]]]],
    [434, 13, 36, 33, [[[], [[8, []]]]]],
    [434, 14, 37, 33, [[[], [[8, []]]]]],
    [434, 15, 23, 34, [[[], [[79, []]]]]],
    [434, 16, 54, 34, [[[], [[24, []]]]]],
    [434, 47, 48, 24, [[[], [[99, []]]]]],
    [434, 48, 49, 24, [[[], [[99, []]]]]],
    [434, 49, 50, 24, [[[], [[99, []]]]]],
    [434, 50, 8, 35, [[[], [[300, []]]]]],
    [434, 51, 8, 36, [[[], [[300, []]]]]],
    [434, 52, 8, 37, [[[], [[300, []]]]]],
    [434, 53, 8, 38, [[[], [[300, []]]]]],
    [434, 54, 8, 39, [[[], [[300, []]]]]],
    [434, 55, 8, 40, [[[], [[300, []]]]]],
    [434, 56, 35, 51, [[[], [[115, []]]]]],
    [434, 57, 36, 51, [[[], [[115, []]]]]],
    [434, 58, 37, 51, [[[], [[115, []]]]]],
    [434, 59, 47, 48, [[[], [[309, []]]]]],
    [434, 60, 48, 48, [[[], [[309, []]]]]],
    [434, 61, 49, 48, [[[], [[309, []]]]]],
    [434, 65, 17, 46, [[[], [[310, []]]]]],
    [434, 66, 16, 46, [[[], [[310, []]]]]],
    [434, 67, 15, 46, [[[], [[310, []]]]]],
    [434, 68, 18, 46, [[[], [[310, []]]]]],
    [434, 69, 19, 46, [[[], [[310, []]]]]],
    [434, 77, 22, 24, [[[], [[109, []]]]]],
    [434, 78, 41, 43, [[[], []], [[[:sw, 73]], [[147, []]]]]],
    [434, 107, 57, 36, [[[], [[435, []]]]]],
    [434, 108, 57, 35, [[[], [[435, []]]]]],
    [434, 109, 57, 37, [[[], [[435, []]]]]],
    [434, 110, 57, 38, [[[], [[435, []]]]]],
    [434, 111, 57, 39, [[[], [[435, []]]]]],
    [434, 112, 57, 40, [[[], [[435, []]]]]],
    [435, 6, 12, 10, [[[], [[106, []]]]]],
    [435, 7, 13, 10, [[[], [[106, []]]]]],
    [435, 18, 2, 14, [[[], [[434, []]]]]],
    [435, 20, 2, 15, [[[], [[434, []]]]]],
    [435, 21, 2, 16, [[[], [[434, []]]]]],
    [435, 22, 2, 17, [[[], [[434, []]]]]],
    [435, 23, 2, 18, [[[], [[434, []]]]]],
    [435, 24, 31, 5, [[[], [[302, []]]]]],
    [435, 25, 32, 5, [[[], [[302, []]]]]],
    [435, 26, 33, 5, [[[], [[302, []]]]]],
    [435, 27, 34, 5, [[[], [[302, []]]]]],
    [435, 28, 35, 5, [[[], [[302, []]]]]],
    [435, 51, 25, 13, [[[], [[107, []]]]]],
    [436, 25, 0, 7, [[[], [[149, []]]]]],
    [436, 26, 0, 6, [[[], [[149, []]]]]],
    [436, 27, 0, 5, [[[], [[149, []]]]]],
    [436, 28, 0, 4, [[[], [[149, []]]]]],
    [436, 41, 23, 5, [[[], [[19, []]]]]],
    [436, 55, 25, 5, [[[], [[19, []]]]]],
    [436, 56, 24, 5, [[[], [[19, []]]]]],
    [437, 52, 30, 31, [[[], [[438, []]]]]],
    [437, 53, 31, 31, [[[], [[438, []]]]]],
    [437, 54, 32, 31, [[[], [[438, []]]]]],
    [437, 55, 33, 31, [[[], [[438, []]]]]],
    [437, 56, 34, 31, [[[], [[438, []]]]]],
    [437, 62, 0, 10, [[[], [[56, []]]]]],
    [437, 95, 11, 5, [[[], [[6, []]]]]],
    [437, 96, 12, 5, [[[], [[6, []]]]]],
    [437, 103, 44, 10, [[[], [[357, []]]]]],
    [437, 63, 0, 11, [[[], [[56, []]]]]],
    [437, 64, 0, 12, [[[], [[56, []]]]]],
    [437, 104, 44, 11, [[[], [[357, []]]]]],
    [437, 105, 44, 12, [[[], [[357, []]]]]],
    [438, 10, 9, 5, [[[], [[437, []]]]]],
    [439, 16, 10, 4, [[[], [[29, []]]]]],
    [441, 1, 10, 7, [[[], [[394, []]]]]],
    [442, 55, 0, 9, [[[], [[443, []]]]]],
    [442, 56, 0, 10, [[[], [[443, []]]]]],
    [442, 57, 0, 11, [[[], [[443, []]]]]],
    [442, 59, 45, 9, [[[], [[400, []]]]]],
    [442, 60, 45, 10, [[[], [[400, []]]]]],
    [442, 61, 45, 11, [[[], [[400, []]]]]],
    [443, 8, 23, 14, [[[], [[442, []]]]]],
    [443, 9, 23, 15, [[[], [[442, []]]]]],
    [443, 10, 23, 16, [[[], [[442, []]]]]],
    [443, 11, 23, 17, [[[], [[442, []]]]]],
    [443, 12, 23, 18, [[[], [[442, []]]]]],
    [443, 13, 23, 19, [[[], [[442, []]]]]],
    [443, 16, 5, 16, [[[], [[445, []]]]]],
    [443, 15, 5, 15, [[[], [[445, []]]]]],
    [443, 14, 5, 14, [[[], [[445, []]]]]],
    [443, 17, 5, 17, [[[], [[445, []]]]]],
    [443, 18, 5, 18, [[[], [[445, []]]]]],
    [443, 19, 5, 19, [[[], [[445, []]]]]],
    [444, 1, 13, 12, [[[], [[445, []]]]]],
    [444, 2, 14, 12, [[[], [[445, []]]]]],
    [444, 3, 15, 12, [[[], [[445, []]]]]],
    [444, 7, 14, 29, [[[], [[397, []]]]]],
    [444, 22, 13, 29, [[[], [[397, []]]]]],
    [444, 23, 15, 29, [[[], [[397, []]]]]],
    [445, 12, 23, 8, [[[], [[443, []]]]]],
    [445, 10, 8, 11, [[[], [[444, []]]]]],
    [446, 11, 19, 9, [[[], [[398, []]]]]],
    [446, 12, 19, 10, [[[], [[398, []]]]]],
    [446, 13, 1, 9, [[[], [[399, []]]]]],
    [446, 14, 1, 10, [[[], [[399, []]]]]],
    [447, 9, 8, 16, [[[], [[271, []]]]]],
    [447, 15, 9, 4, [[[], [[448, []]]]]],
    [447, 8, 9, 16, [[[], [[271, []]]]]],
    [447, 10, 10, 16, [[[], [[271, []]]]]],
    [448, 3, 9, 19, [[[], [[447, []]]]]],
    [448, 4, 10, 19, [[[], [[447, []]]]]],
    [448, 5, 11, 19, [[[], [[447, []]]]]],
    [451, 10, 16, 13, [[[], [[243, []]]]]],
    [451, 11, 16, 14, [[[], [[243, []]]]]],
    [451, 12, 16, 15, [[[], [[243, []]]]]],
    [451, 13, 16, 16, [[[], [[243, []]]]]],
  ]

  # Switches that open a door: which boss it waits for, or a shortcut.
  SWITCH_NOTES = {
    25 => "Shortcut: open it from the other side first",
    36 => "Shortcut: open it from the other side first",
    41 => "Shortcut: open it from the other side first",
    66 => "After defeating Shadow of the Stars' Mana",
    68 => "Shortcut: open it from the other side first",
    73 => "Shortcut: open it from the other side first",
    77 => "Shortcut: open it from the other side first",
    119 => "After defeating Corpse Collector",
    180 => "Shortcut: open it from the other side first",
    181 => "Shortcut: open it from the other side first",
    182 => "Shortcut: open it from the other side first",
    184 => "Shortcut: open it from the other side first",
    198 => "Shortcut: open it from the other side first",
    222 => "After defeating Black Moth and Poison Wasp",
    226 => "After defeating The Great Alchemist",
    227 => "After defeating Corpse Collector of the Abyss",
    228 => "After defeating Phantom of the Great Ocean",
    252 => "Shortcut: open it from the other side first",
    261 => "After defeating Dream of Nightly Butterflies | Dolores",
    266 => "After defeating Guardian of the Meridian",
    352 => "After defeating Narora | Merry, the Moonbathed One",
    356 => "After defeating Narora | The White Crow",
    360 => "After defeating Beacon of The End",
    440 => "After defeating Dream of Gluttony | Victorique",
    495 => "After defeating Narora | Lord of Thorns",
    544 => "Shortcut: open it from the other side first",
    629 => "Shortcut: open it from the other side first",
  }

  # [boss, section, map, room, note] (same bosses and rooms as the Boss Tracker)
  BOSSES = [
    ["Stained Echo of the Void", "Stage 1", 20, "Ashen Ballroom", nil],
    ["Neck Lover", "Stage 1", 99, "Big Public Bathroom", nil],
    ["Drowned Infant", "Stage 1", 64, "Room No. 1", nil],
    ["Night Owl", "Stage 1", 158, "Staircase", nil],
    ["Wrapped Agony", "Stage 1", 198, "Your Treasured Seaside", nil],
    ["Centipedal Cyst", "Stage 1", 143, "Tainted Street", nil],
    ["Polluted Asteroid", "Stage 1", 100, "Side Room", nil],
    ["Suspicious Woman", "Stage 1", 299, "Small Hideout", nil],
    ["Unfaithful Hound", "Stage 1", 15, "Upper Hallway", nil],
    ["Clone Number 17", "Stage 1", 247, "Cold Room B2", nil],
    ["Union Marksman", "Stage 1", 107, "Run-Down Apartment", nil],
    ["Bloodcursed One", "Stage 2", 303, "Grand Cemetery of Coffins", nil],
    ["Obsessed Doctor", "Stage 2", 350, "Foot of the Mountain", nil],
    ["Descended Nightdew Angel", "Stage 2", 175, "Terrace of the Fallen Moon", nil],
    ["Corpse Collector", "Stage 2", 307, "Antechamber of the Abyss", nil],
    ["Fog-Crazed Demon", "Stage 2", 92, "Shallow Pond", nil],
    ["Father of Absolution", "Stage 3", 199, "Corridor", nil],
    ["Ranchmaster", "Stage 3", 439, "Dim-Light Pasture", nil],
    ["Screwhead", "Stage 3", 313, "Town Center", nil],
    ["Escapee", "Stage 3", 19, "Interior Walkway F1", nil],
    ["Clone Number 11", "Stage 3", 53, "Interchange", nil],
    ["Red-Clad Giant", "Stage 3", 202, "Premier's Chamber", nil],
    ["False Dragon of the Depths", "Stage 3", 137, "Den of the Rats", nil],
    ["Young Sculptor", "Stage 4", 10, "Warehouse", nil],
    ["Nameless One of the Vessel", "Stage 4", 376, "Vessel of an Old God", nil],
    ["Sludgeface", "Stage 4", 71, "Sulfur Pool of Corpses", nil],
    ["Expedition Team Member", "Stage 4", 374, "Delicate Arboress", nil],
    ["The Great Alchemist", "Stage 4", 240, "Transit Corridor", nil],
    ["Naive Tree of the Forest", "Stage 4", 93, "Garden of Wondrous Herbs", nil],
    ["Polluted Water Pupa", "Stage 5", 211, "Coastal Vista", nil],
    ["Orchid Blood", "Stage 5", 219, "Swarm of Flies", nil],
    ["Humanoid Collective", "Stage 5", 167, "Mainframe", nil],
    ["Lovecalling Beast", "Stage 5", 433, "Dyeworks", nil],
    ["Electric Lily | Voltaic Security Officer", "Stage 5", 56, "Underground Train Station", nil],
    ["Great Disaster of the Sea", "Stage 5", 243, "Roaring Seaside", nil],
    ["Purity and Addiction", "Stage 5", 72, "Sands of Buried Souls", nil],
    ["Sway Misa", "Stage 5", 216, "Painted World", nil],
    ["Mistress of the Painting", "Stage 5", 220, "Lake of Dyes", nil],
    ["Sulfur King", "Stage 5", 211, "Coastal Vista", nil],
    ["Shadow of the Stars' Mana", "Stage 5", 175, "Terrace of the Fallen Moon", nil],
    ["Neverending Warfare", "Stage 5", 225, "Dark Gate", nil],
    ["Peacock Mound", "Stage 5", 285, "Silent Graveyard", nil],
    ["Incinerator of Flowers | The Red Crow", "Stage 6", 256, "New Tianyan Science Museum", nil],
    ["Coffin of Bitter Resentment", "Stage 6", 316, "Hell of Black Moths", nil],
    ["Lunar Keystone MS07-1103", "Stage 6", 248, "Central Hall", nil],
    ["Champion's Faithful | The Black Crow", "Stage 6", 362, "Third Train", nil],
    ["Dream of Filthy Cicadas | The Assassin", "Stage 6", 327, "Control Room", nil],
    ["Dead Man's Avarice", "Stage 6", 229, "Vanishing Ruins", nil],
    ["Drowned in a Moonlit Dream", "Stage 6", 148, "Lunar Observatory", nil],
    ["Narora | Lord of Thorns", "Stage 6", 391, "Edge of The End", nil],
    ["Raven of the Blade", "Stage 6", 324, "Damp Ruins", nil],
    ["Gunsmoke Swallowtail", "Stage 6", 257, "Gunpowder-Covered Street", nil],
    ["Black Moth and Poison Wasp", "Stage 6", 328, "Artificial Human Testing Grounds", nil],
    ["Narora | Merry, the Moonbathed One", "Stage 6", 263, "Control Room", nil],
    ["Phantom of the Great Ocean", "Stage 6", 270, "Silent Ground of Faint Light", nil],
    ["Corpse Collector of the Abyss", "Stage 6", 242, "Ancient Dark Gate Ruins", nil],
    ["Fortress Colossus", "Stage 7", 342, "Security Station", nil],
    ["Devourer of Flowerbeds | Ave Maria", "Stage 7", 364, "Realm of Dark Thoughts", nil],
    ["Sorceress of the Winter Sea | Qian", "Stage 7", 338, "Sunken Floor", nil],
    ["Guardian of the Meridian", "Stage 7", 369, "Distant Device", nil],
    ["The Eternal Ermerlius", "Stage 7", 379, "Blood-Soaked Extrusion Furnace", nil],
    ["Union Gunblade | Ji-Chang", "Finale", 278, "Sunken Layer", nil],
    ["Eternal Descender", "Finale", 371, "Dream of Eternal Descent", nil],
    ["Huntress of Seeds | Cinnabar Red", "Finale", 276, "Ruins of The End", nil],
    ["Perfect Absorption", "Finale", 382, "Flowing Corpses", nil],
    ["Smoldering Petal | Fang Yu", "Finale", 290, "Further Down, \u25A0\u25A0", nil],
    ["Fly Hospitaller", "Finale", 235, "The End", nil],
    ["Dream of Nightly Butterflies | Dolores", "Finale", 264, "Sea of Stars", nil],
    ["The Champion", "Finale", 280, "Underground Eternal Night", nil],
    ["Narora | The White Crow", "Finale", 382, "Flowing Corpses", nil],
    ["Beacon of The End", "Finale", 279, "Beneath the Spiral of The End", nil],
    ["Mobile Execution Device", "Optional", 115, "Roams several areas", "It roams several areas; this is one of them."],
    ["Dream of Gluttony | Victorique", "Optional", 208, "Locked Room", "An invasion: use a Redstained Wedge Chalk in this room."],
    ["\u25A0\u25A0\u25A0\u25A0 from August 31", "Optional", 197, "Your Past, Your Comfort", "An invasion: use a Redstained Wedge Chalk in this room."],
  ]

  # Flower baskets: [world map event, name, map]
  BASKETS = [
    [9, "Tainted Street", 434],
    [14, "Riverside of the Lost", 87],
    [16, "Incubation Grounds", 59],
    [8, "Suburban Cemetery", 282],
    [22, "Deep Sea", 123],
    [4, "Ashen Ballroom", 20],
    [3, "Cemetery of Coffins", 104],
    [5, "Research Lab", 29],
    [28, "Abandoned Sewer", 142],
    [29, "Train Station", 56],
    [12, "Grand Assembly Stairway", 163],
    [30, "Village Outskirts", 203],
    [31, "Eerie Street", 378],
    [32, "Small Stairwell", 131],
    [7, "Old City's Park", 184],
    [33, "Execution Grounds", 193],
    [10, "Underground Residential Area", 187],
    [34, "Painted World", 61],
    [35, "Lunar Base", 27],
    [6, "Far Street", 300],
    [11, "Nightglow Mines", 9],
    [13, "Gathering Storm", 179],
    [15, "Catacombs Entrance", 33],
    [18, "Mountainside Village", 72],
    [19, "Vanished Ruins", 255],
    [20, "Lingering Phantoms", 270],
    [21, "Sulfur Pool of Corpses", 182],
    [23, "The End", 233],
    [24, "Seaside Fortress", 336],
    [25, "Hell of Black Moths", 316],
    [26, "Gray Passage", 394],
    [36, "Sea of Stars", 264],
    [37, "The Abyss", 246],
    [39, "Lower District", 158],
    [41, "Roaring Seaside", 243],
    [44, "Further Down", 290],
    [45, "Edge of Memories", 397],
    [27, "Last Lament", 279],
    [17, "Point of Miracles", 335],
    [47, "Silent Graveyard", 285],
    [38, "Town Square", 289],
  ]

  WORLD_MAP_ID = 23
  BLOCKED = 100   # cost of a locked door: used only when there's no open way

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name); defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name); end

  #--------------------------------------------------------------------------
  # * Conditions, checked against the current save
  #--------------------------------------------------------------------------
  def self.met?(c)
    case c[0]
    when :sw     then !!$game_switches[c[1]]
    when :swoff  then !$game_switches[c[1]]
    when :var    then $game_variables[c[1]] >= c[2]
    when :vcmp
      v = $game_variables[c[1]]
      case c[3]
      when 0 then v == c[2]
      when 1 then v >= c[2]
      when 2 then v <= c[2]
      when 3 then v > c[2]
      when 4 then v < c[2]
      else v != c[2]
      end
    when :ss     then !!$game_self_switches[[c[1], c[2], c[3]]]
    when :ssoff  then !$game_self_switches[[c[1], c[2], c[3]]]
    when :item   then $game_party.has_item?($data_items[c[1]])
    when :noitem then !$game_party.has_item?($data_items[c[1]])
    when :weapon then $game_party.has_item?($data_weapons[c[1]], true)
    when :noweapon then !$game_party.has_item?($data_weapons[c[1]], true)
    when :armor  then $game_party.has_item?($data_armors[c[1]], true)
    when :noarmor then !$game_party.has_item?($data_armors[c[1]], true)
    when :actor  then $game_party.members.include?($game_actors[c[1]])
    else true
    end
  end

  def self.item_name(list, id)
    o = list[id]
    o ? o.name.sub(/\s*\(DNT\)/, "") : "an item"
  end

  # What to call a condition that isn't met yet.
  def self.why(c, map, ev)
    case c[0]
    when :item     then "Needs #{item_name($data_items, c[1])}"
    when :weapon   then "Needs #{item_name($data_weapons, c[1])}"
    when :armor    then "Needs #{item_name($data_armors, c[1])}"
    when :noitem   then "Closed while you carry #{item_name($data_items, c[1])}"
    when :noweapon then "Closed while you carry #{item_name($data_weapons, c[1])}"
    when :noarmor  then "Closed while you carry #{item_name($data_armors, c[1])}"
    when :sw       then SWITCH_NOTES[c[1]] || "Opens after an event"
    when :swoff    then "Closed after an event"
    when :ss
      if c[1] == map && c[2] == ev then "Use it once first (it unlocks)"
      else "Opens after you do something in #{room_name(c[1])}"
      end
    when :ssoff    then "Closed after an event"
    when :actor    then "Needs #{$game_actors[c[1]].name} with you"
    else "Opens later in the story"
    end
  end

  def self.room_name(m); ROOMS[m] ? ROOMS[m][0] : "another room"; end

  # "Corridor" alone could be any of a dozen; add the region when needed.
  def self.full_name(m)
    return "?" unless ROOMS[m]
    n, reg = ROOMS[m]
    @dupe ||= Hash.new(0).tap { |h| ROOMS.each_value { |r| h[r[0]] += 1 } }
    @dupe[n] > 1 ? "#{n} (#{reg})" : n
  end

  # Where a door is in its room, in screen terms.
  def self.side(m, x, y)
    _, _, w, h = ROOMS[m]
    return "" unless w
    return "at the left edge" if x <= 1
    return "at the right edge" if x >= w - 2
    return "at the top edge" if y <= 1
    return "at the bottom edge" if y >= h - 2
    v = y < h / 3 ? "upper " : (y >= h * 2 / 3 ? "lower " : "")
    hz = x < w / 3 ? "left" : (x >= w * 2 / 3 ? "right" : "middle")
    v.empty? && hz == "middle" ? "in the middle" : "at the #{v}#{hz}"
  end

  #--------------------------------------------------------------------------
  # * The map of doors as it stands in this save.
  #   Each door uses the page RPG Maker would pick right now (the last page
  #   whose conditions are met); its other pages say what's still missing.
  #--------------------------------------------------------------------------
  def self.links
    adj = Hash.new { |h, k| h[k] = {} }
    DOORS.each do |map, ev, x, y, pages|
      active = nil
      pages.each_with_index { |(pc, _), i| active = i if pc.all? { |c| met?(c) } }
      pages.each_with_index do |(pc, trs), i|
        trs.each do |dest, cc, kind|
          if i == active
            un = cc.find { |c| !met?(c) }
            reason = un ? why(un, map, ev) : nil
          else
            un = pc.find { |c| !met?(c) }
            reason = un ? why(un, map, ev) : "Closed for now"   # its conditions hold, but a later page has taken over"
          end
          old = adj[map][dest]
          next if old && (old[1].nil? || reason)   # keep an open door over a locked one
          adj[map][dest] = [[ev, x, y, kind || 0], reason]
        end
      end
    end
    adj
  end

  # Every condition any door depends on, once each, and whether each holds
  # right now. Much cheaper than building the doors again, so it's used to
  # tell whether anything that opens or closes a door has changed.
  def self.door_conds
    @door_conds ||= begin
      all = []
      DOORS.each { |_, _, _, _, pages| pages.each { |pc, trs| all.concat(pc); trs.each { |_, cc, _| all.concat(cc) } } }
      all.uniq
    end
  end

  def self.door_state
    door_conds.map { |c| met?(c) }
  end

  # The doors, built again only when one of their conditions has changed.
  def self.links_now
    st = door_state
    @links = [st, links] unless @links && @links[0] == st
    @links[1]
  end

  # Cheapest ways out from the given rooms: open doors cost 1, locked 100.
  # Rooms are taken cheapest first from buckets of equal cost, so a search
  # touches each door once. With a target it stops as soon as it's reached.
  def self.search(sources, adj = links, target = nil)
    dist = {}
    prev = {}
    buckets = {}
    sources.each do |m, c|
      next unless ROOMS[m]
      dist[m] = c
      (buckets[c] ||= []) << m
    end
    done = {}
    until buckets.empty?
      c = buckets.keys.min
      buckets.delete(c).each do |cur|
        next if done[cur] || dist[cur] != c
        return [dist, prev] if cur == target
        done[cur] = true
        adj[cur].each do |dest, (door, reason)|
          nc = c + (reason ? BLOCKED : 1)
          next if dist[dest] && dist[dest] <= nc
          dist[dest] = nc
          prev[dest] = [cur, door, reason]
          (buckets[nc] ||= []) << dest
        end
      end
    end
    [dist, prev]
  end

  # Steps from a search to a target: [[room, door used to leave it, reason], ...]
  def self.steps(search, target)
    dist, prev = search
    return nil unless dist[target]
    out = [[target, nil, nil]]
    m = target
    while prev[m]
      from, door, reason = prev[m]
      out.unshift([from, door, reason])
      m = from
    end
    out
  end

  #--------------------------------------------------------------------------
  # * Flower baskets you can teleport to (the world map's own page rules)
  #--------------------------------------------------------------------------
  def self.world
    @world ||= load_data(sprintf("Data/Map%03d.rvdata2", WORLD_MAP_ID))
  end

  def self.page_met?(ev, page)
    c = page.condition
    return false if c.switch1_valid && !$game_switches[c.switch1_id]
    return false if c.switch2_valid && !$game_switches[c.switch2_id]
    return false if c.variable_valid && $game_variables[c.variable_id] < c.variable_value
    return false if c.self_switch_valid && !$game_self_switches[[WORLD_MAP_ID, ev.id, c.self_switch_ch]]
    return false if c.item_valid && !$game_party.has_item?($data_items[c.item_id])
    return false if c.actor_valid && !$game_party.members.include?($game_actors[c.actor_id])
    true
  end

  def self.basket_open?(b)
    ev = world.events[b[0]]
    return false unless ev
    page = ev.pages.reverse.find { |pg| page_met?(ev, pg) }
    page && page.trigger == 0 && page.list.any? { |c| c.code == 201 && c.parameters[0] == 0 }
  end

  def self.open_baskets
    BASKETS.select { |b| basket_open?(b) }
  end

  def self.here
    $game_map && ROOMS[$game_map.map_id] ? $game_map.map_id : nil
  end

  #--------------------------------------------------------------------------
  # * Being guided: an arrow over the next door until you get there
  #--------------------------------------------------------------------------
  def self.guide;      $game_system && $game_system.instance_variable_get(:@route_guide); end
  def self.guide=(g);  $game_system.instance_variable_set(:@route_guide, g); @point = nil; end
  def self.forget_point; @point = nil; end

  # Bumped whenever a switch, self switch or item changes: a door may have
  # opened or closed, so the arrow is worked out again (at most once a second).
  def self.changed!; @version = (@version || 0) + 1; end
  def self.version;  @version || 0;                  end

  # [x, y] of the next door on this map, or nil. Worked out again when you
  # enter a room, when something that opens doors changes, and every 10 s.
  def self.guide_point
    g = guide
    return nil unless g && opt(:SHOW_ARROW)
    now = Graphics.frame_count
    room = [$game_map.map_id, g[0], g[1]]
    if @point && @point[0] == room
      age = now - @point[3]
      return @point[2] if age < 600 && (@point[1] == version || age < 60)
      # Switches change all the time in this game; most don't touch a door.
      if age < 600 && (ds = door_state) == @point[4]
        @point[1] = version
        return @point[2]
      end
    end
    pt = nil
    if $game_map.map_id == g[0]
      self.guide = nil            # arrived
    elsif here
      st = steps(search({ here => 0 }, links_now, g[0]), g[0])
      if st && st[0][1]
        ev, x, y = st[0][1]
        e = $game_map.events[ev]
        pt = e ? [e.x, e.y] : [x, y]
      end
    end
    @point = [room, version, pt, now, ds || door_state]
    pt
  end

  def self.arrow_bitmap
    return @arrow if @arrow && !@arrow.disposed?
    @arrow = Bitmap.new(22, 16)
    dark = Color.new(0, 30, 50)
    blue = Color.new(110, 210, 255)
    16.times do |row|
      half = (16 - row) * 11 / 16
      @arrow.fill_rect(11 - half - 1, row, half * 2 + 2, 1, dark)
      @arrow.fill_rect(11 - half + 1, row, [half * 2 - 2, 0].max, 1, blue) if row < 14
    end
    @arrow
  end

  def self.open
    SceneManager.call(Scene_RouteFinder)
  end

  def self.poll_key
    down = ModTrackerUI.plain_press?(opt(:OPEN_KEY))
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)
    @was_down = down
  end
  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

#==============================================================================
# ** The screen
#==============================================================================
class Scene_RouteFinder < Scene_TrackerBase
  include ModFastScene
  RED = Color.new(255, 140, 120)

  def start
    @adj = RouteFinder.links_now
    @from_here = RouteFinder.here ? RouteFinder.search({ RouteFinder.here => 0 }, @adj) : nil
    @baskets = RouteFinder.open_baskets
    @from_basket = RouteFinder.search(Hash[@baskets.map { |b| [b[2], 0] }], @adj)
    super
  end

  def title; "Route Finder"; end
  def tabs; ["Bosses", "Rooms", "Flower baskets"]; end
  def hint; "Up/Down choose   Left/Right tabs   Enter guide me there   Q/W scroll   Esc close"; end

  def summary
    g = RouteFinder.guide
    g ? "Guiding to: #{g[1]}" : "You are in: #{RouteFinder.here ? RouteFinder.full_name(RouteFinder.here) : 'somewhere off the map'}"
  end

  def guided?(m, name)
    g = RouteFinder.guide
    g && g[0] == m && g[1] == name
  end

  def rows
    out = []
    case @tab
    when 0
      sec = nil
      RouteFinder::BOSSES.each do |b|
        name, s, m = b
        (out << [s, :head]; sec = s) if s != sec
        out << [(guided?(m, name) ? "→ " : "") + name, nil, nil, [:boss, m, name, b]]
      end
    when 1
      RouteFinder::REGIONS.each do |reg|
        ms = RouteFinder::ROOMS.keys.select { |k| RouteFinder::ROOMS[k][1] == reg }.sort_by { |k| [RouteFinder::ROOMS[k][0], k] }
        next if ms.empty?
        out << [reg, :head]
        ms.each { |k| n = RouteFinder::ROOMS[k][0]; out << [(guided?(k, n) ? "→ " : "") + n, nil, nil, [:room, k, n]] }
      end
    when 2
      open = @baskets.map(&:first)
      RouteFinder::BASKETS.sort_by { |b| b[1].downcase }.each do |b|
        out << [(guided?(b[2], b[1]) ? "→ " : "") + b[1], open.include?(b[0]), nil, [:basket, b[2], b[1], b]]
      end
    end
    out
  end

  # Each target's page is worked out once per visit to the screen.
  def detail(r)
    return [] if r[1] == :head
    (@pages ||= {})[r[3]] ||= build_detail(r)
  end

  def build_detail(r)
    kind, m, name, extra = r[3]
    l = []
    l << [0, :head, name]
    if kind == :basket
      l << [0, nil, "Flower basket in #{RouteFinder.full_name(m)}"]
      l << [0, nil, @baskets.include?(extra) ? "Unlocked: you can teleport here from any flower basket." : "Not unlocked yet: reach it on foot and rest at it once."]
    else
      if RouteFinder::ROOMS[m]
        l << [0, nil, kind == :room ? "Region: #{RouteFinder::ROOMS[m][1]}" : "In #{RouteFinder::ROOMS[m][0]} (#{RouteFinder::ROOMS[m][1]})"]
      else
        l << [0, nil, "This room isn't on the route map.", ModTrackerUI::GRAY]
      end
      l << [0, nil, extra[4]] if kind == :boss && extra[4]
    end
    l << [0, nil, guided?(m, name) ? "Being guided here. Enter: stop." : "Enter: guide me here (an arrow over each next door)."]
    l << [0, nil, ""]
    if RouteFinder.here == m
      l << [0, :head, "You're here."]
      return l
    end
    here = @from_here && RouteFinder.steps(@from_here, m)
    bask = RouteFinder.steps(@from_basket, m)
    bcost = bask ? @from_basket[0][m] : nil
    hcost = here ? @from_here[0][m] : nil
    if here
      l << [0, :head, "From where you are (#{count(here)})"]
      route(l, here)
    else
      l << [0, :head, "From where you are"]
      l << [1, nil, RouteFinder.here ? "No way found from this room." : "This place isn't part of the normal map (a dream or a scene).", ModTrackerUI::GRAY]
    end
    l << [0, nil, ""]
    if bask && (hcost.nil? || bcost < hcost)
      start = @baskets.find { |b| b[2] == bask[0][0] }
      l << [0, :head, "From a flower basket (#{count(bask)})"]
      l << [1, nil, "Teleport to #{start ? start[1] : RouteFinder.full_name(bask[0][0])}, then:"]
      route(l, bask)
    elsif bask
      l << [0, nil, "No flower basket gets you closer than where you are.", ModTrackerUI::GRAY]
    elsif @baskets.empty?
      l << [0, nil, "No flower baskets unlocked yet.", ModTrackerUI::GRAY]
    end
    l
  end

  def count(st)
    n = st.size - 1
    locked = st.count { |_, _, why| why }
    s = "#{n} room#{n == 1 ? '' : 's'}"
    locked > 0 ? "#{s}, #{locked} locked" : s
  end

  def route(l, st)
    st.each_with_index do |(m, door, why), i|
      last = i == st.size - 1
      l << [1, nil, "#{i + 1}. #{RouteFinder.full_name(m)}#{last ? '  ← here' : ''}", last ? system_color : nil]
      next if last
      ev, x, y, kind = door
      how = case kind
            when 2 then "A scene takes you on from here"
            when 1 then "Talk to someone #{RouteFinder.side(m, x, y)}"
            else "Leave by the way out #{RouteFinder.side(m, x, y)}"
            end
      l << [2, nil, how, ModTrackerUI::GRAY]
      l << [2, nil, "Locked: #{why}", RED] if why
    end
  end

  def system_color; @text.text_color(16); end

  def on_ok(row)
    return if row[1] == :head
    _, m, name = row[3]
    if guided?(m, name)
      RouteFinder.guide = nil
      Sound.play_cancel
    else
      RouteFinder.guide = [m, name]
      Sound.play_ok
    end
    @pages = {}   # the "being guided" line changed
    i = @list.index
    reload
    @list.select(i)
  end
end

#==============================================================================
# Things that can open or close a door
#==============================================================================
class Game_Switches
  alias routefinder_on_change on_change
  def on_change
    routefinder_on_change
    RouteFinder.changed!
  end
end

class Game_SelfSwitches
  alias routefinder_on_change on_change
  def on_change
    routefinder_on_change
    RouteFinder.changed!
  end
end

class Game_Party < Game_Unit
  alias routefinder_gain_item gain_item
  def gain_item(*args)   # the game's own version takes an extra argument
    routefinder_gain_item(*args)
    RouteFinder.changed!
  end
end

# A different save: forget the arrow worked out for the last one.
module DataManager
  class << self
    alias routefinder_extract_save_contents extract_save_contents
    def extract_save_contents(contents)
      routefinder_extract_save_contents(contents)
      RouteFinder.forget_point
    end
  end
end

#==============================================================================
# ** The guiding arrow on the map
#==============================================================================
class Spriteset_Map
  alias routefinder_create_pictures create_pictures
  def create_pictures
    routefinder_create_pictures
    @routefinder_arrow = Sprite.new(@viewport2)
    @routefinder_arrow.bitmap = RouteFinder.arrow_bitmap
    @routefinder_arrow.ox = 11
    @routefinder_arrow.oy = 16
    @routefinder_arrow.z = 9001
    @routefinder_arrow.visible = false
  end

  alias routefinder_dispose_pictures dispose_pictures
  def dispose_pictures
    routefinder_dispose_pictures
    @routefinder_arrow.dispose if @routefinder_arrow
  end

  alias routefinder_update update
  def update
    routefinder_update
    routefinder_update_arrow
  end

  def routefinder_update_arrow
    return unless @routefinder_arrow
    pt = RouteFinder.guide_point rescue nil
    @routefinder_arrow.visible = !!pt
    return unless pt
    @routefinder_arrow.x = ($game_map.adjust_x(pt[0]) * 32 + 16).round
    @routefinder_arrow.y = ($game_map.adjust_y(pt[1]) * 32 - 4 + Math.sin(Graphics.frame_count / 8.0) * 4).round
  end
end

class << Input
  alias routefinder_input_update update
  def update
    routefinder_input_update
    RouteFinder.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias routefinder_update update
  def update
    routefinder_update
    routefinder_check_open
  end

  def routefinder_check_open
    return unless RouteFinder.requested?
    return if scene_changing?
    RouteFinder.clear_request
    return if $game_map.interpreter.running? || $game_message.busy?
    Sound.play_ok
    RouteFinder.open
  end
end
