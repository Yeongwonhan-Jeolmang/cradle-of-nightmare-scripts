#==============================================================================
# ** Bestiary                                   Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    A book of the enemies you've fought, open anytime: their picture, HP,
#    the souls they give, weaknesses and resistances (damage types and
#    statuses), what they drop and how often, every room they're fought
#    in, and how many you've defeated.
#
#    An enemy is added the first time it appears in a battle. Bosses you
#    beat before installing this are added from the game's own records
#    (the same ones the Boss Tracker uses); other enemies are added as
#    you meet them again.
#
#    Press B on the map to open it.
#
#  CONTROLS
#      Up/Down     choose              Left/Right   Bosses / Enemies
#      Q/W         scroll the page     Esc          close
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module Bestiary
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================
  OPEN_KEY    = 0x42    # key that opens it (Windows key code); 0x42 = B, nil = no hotkey
  SHOW_UNSEEN = false   # true = also list enemies you haven't fought (greyed out)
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
# ** Bestiary: the enemies, read from the game's data (generated)
#==============================================================================
module Bestiary
  # map id => [room, region]
  ROOMS = {
    6 => ["Underground Research Lab", "Abandoned Facility"],
    7 => ["Empty Street", "Empty Street"],
    9 => ["Nightglow Mines", "Nightglow Mines"],
    10 => ["Warehouse", "Nightglow Mines"],
    15 => ["Upper Hallway", "Ashen Ballroom & Home"],
    17 => ["Phantoms of Her Tavern", "Suburban Cemetery & Outer Village"],
    19 => ["Interior Walkway F1", "Abandoned Facility"],
    20 => ["Ashen Ballroom", "Ashen Ballroom & Home"],
    24 => ["Old Corner Store", "Empty Street"],
    28 => ["Underground Research Lab", "Abandoned Facility"],
    29 => ["Underground Research Lab", "Abandoned Facility"],
    31 => ["Decrepit Atmosphere", "Ashen Ballroom & Home"],
    33 => ["Cemetery of Coffins", "Cemetery of Coffins"],
    35 => ["Cemetery of Coffins", "Cemetery of Coffins"],
    36 => ["Sulfur Pool of Corpses", "Sulfur Pool of Corpses"],
    37 => ["Antechamber of the Abyss", "Cemetery of Coffins"],
    39 => ["Small Cemetery", "Suburban Cemetery & Outer Village"],
    40 => ["Hidden Passage", "Suburban Cemetery & Outer Village"],
    41 => ["Hidden Passage", "Suburban Cemetery & Outer Village"],
    42 => ["Hidden Passage", "Suburban Cemetery & Outer Village"],
    45 => ["Small Clinic", "Empty Street"],
    51 => ["Waterway", "Suburban Cemetery & Outer Village"],
    52 => ["City of Unending Rain", "City of Unending Rain"],
    53 => ["Interchange", "Abandoned Facility"],
    55 => ["Cave Entrance", "Cemetery of Coffins"],
    56 => ["Underground Train Station", "Abandoned Facility"],
    58 => ["Underground Research Lab", "Abandoned Facility"],
    64 => ["Room No. 1", "Ashen Ballroom & Home"],
    65 => ["Room No. 2", "Ashen Ballroom & Home"],
    66 => ["Room No. 3", "Ashen Ballroom & Home"],
    67 => ["Room No. 4", "Ashen Ballroom & Home"],
    68 => ["Painted World", "Gallery"],
    69 => ["Painted World", "Gallery"],
    70 => ["Circuit Breaker Room", "Sulfur Pool of Corpses"],
    71 => ["Sulfur Pool of Corpses", "Sulfur Pool of Corpses"],
    72 => ["Sands of Buried Souls", "Suburban Cemetery & Outer Village"],
    73 => ["Small Hut", "Suburban Cemetery & Outer Village"],
    74 => ["Small Hut", "Suburban Cemetery & Outer Village"],
    75 => ["Test Subject Mortuary", "Suburban Cemetery & Outer Village"],
    76 => ["Small Mortuary", "Cemetery of Coffins"],
    77 => ["Warm Room", "Eerie Street"],
    78 => ["Massive Waterfall", "City of Unending Rain"],
    81 => ["Darkness-Shrouded Roadway", "Nightglow Mines"],
    85 => ["Residential Area", "Sulfur Pool of Corpses"],
    86 => ["Sewer", "Sulfur Pool of Corpses"],
    87 => ["Riverside of the Lost", "Riverside of the Lost"],
    89 => ["Outer Mountain Village", "Suburban Cemetery & Outer Village"],
    90 => ["Third Train", "Prologue"],
    92 => ["Shallow Pond", "Empty Street"],
    93 => ["Garden of Wondrous Herbs", "Suburban Cemetery & Outer Village"],
    94 => ["Tainted Street", "Empty Street"],
    99 => ["Big Public Bathroom", "Empty Street"],
    100 => ["Side Room", "Empty Street"],
    102 => ["Small Storeroom", "Suburban Cemetery & Outer Village"],
    103 => ["Hunter's Abode", "Suburban Cemetery & Outer Village"],
    105 => ["Connected Building", "Abandoned Facility"],
    106 => ["Front Entrance", "Empty Street"],
    107 => ["Run-Down Apartment", "Empty Street"],
    108 => ["Flower Shop", "Empty Street"],
    109 => ["Flower Shop", "Empty Street"],
    114 => ["Staff Breakroom", "Empty Street"],
    115 => ["Underground Residential Area", "Empty Street"],
    117 => ["Outhouse", "Suburban Cemetery & Outer Village"],
    118 => ["Riverside of the Lost", "Riverside of the Lost"],
    119 => ["Cave of R'lyeh", "Nightglow Mines"],
    122 => ["Deep-Sea City Prototype", "Nightglow Mines"],
    123 => ["Deep-Sea City Prototype", "Nightglow Mines"],
    125 => ["Commercial Storage Area", "Empty Street"],
    126 => ["Outer Mountain Village", "Suburban Cemetery & Outer Village"],
    127 => ["Outsiders' Cemetery", "Suburban Cemetery & Outer Village"],
    136 => ["Sewers", "Riverside of the Lost"],
    137 => ["Den of the Rats", "Riverside of the Lost"],
    139 => ["Sewers", "Riverside of the Lost"],
    140 => ["Sewers", "Riverside of the Lost"],
    141 => ["Sewers", "Riverside of the Lost"],
    143 => ["Tainted Street", "Empty Street"],
    146 => ["Small Backyard", "Suburban Cemetery & Outer Village"],
    148 => ["Lunar Observatory", "Vanishing Ruins"],
    149 => ["Connected Building", "Abandoned Facility"],
    150 => ["Small Test Site", "Abandoned Facility"],
    151 => ["Messy Room", "Riverside of the Lost"],
    153 => ["Small Corridor", "Eerie Street"],
    154 => ["Residential Area", "Empty Street"],
    158 => ["Staircase", "Empty Street"],
    159 => ["Flowers Bloom Here", "Empty Street"],
    161 => ["Beverage Shop", "Empty Street"],
    167 => ["Mainframe", "Abandoned Facility"],
    168 => ["Grand Assembly Stairway", "Empty Street"],
    169 => ["Grand Assembly Stairway", "Empty Street"],
    171 => ["Garbage Pile", "Empty Street"],
    174 => ["House", "Empty Street"],
    175 => ["Terrace of the Fallen Moon", "Empty Street"],
    176 => ["Cold Moonlit Path", "Empty Street"],
    178 => ["City of Unending Rain", "City of Unending Rain"],
    179 => ["Fisherman's House", "City of Unending Rain"],
    180 => ["City of Unending Rain", "City of Unending Rain"],
    181 => ["Warehouse", "City of Unending Rain"],
    182 => ["Sulfur Pool of Corpses", "Sulfur Pool of Corpses"],
    185 => ["Checkpoint", "Sulfur Pool of Corpses"],
    186 => ["Underground Residential Area", "Empty Street"],
    188 => ["Stairwell", "Empty Street"],
    190 => ["Execution Grounds Entrance", "Eerie Street"],
    191 => ["Dilapidated Foyer", "Eerie Street"],
    192 => ["Mass Disposal Area", "Eerie Street"],
    195 => ["Transfer Room", ""],
    196 => ["Crematorium", "Eerie Street"],
    198 => ["Your Treasured Seaside", "Ashen Ballroom & Home"],
    199 => ["Corridor", "Eerie Street"],
    200 => ["Doll Shop", "Eerie Street"],
    201 => ["Before Night Falls", "Eerie Street"],
    202 => ["Premier's Chamber", "Eerie Street"],
    204 => ["Foyer", "Eerie Street"],
    205 => ["Underground Corridor", "Empty Street"],
    207 => ["Adult Shop", "Eerie Street"],
    209 => ["Ecological Zone", "Sulfur Pool of Corpses"],
    211 => ["Coastal Vista", "Coastal Vista"],
    212 => ["Absorption Device", "Lunar Base"],
    214 => ["Lobby", "Empty Street"],
    215 => ["Atrium", "Lunar Base"],
    216 => ["Painted World", "Gallery"],
    217 => ["Conference Room", "Lunar Base"],
    218 => ["Bridge of Buried Dreams", "Gallery"],
    219 => ["Swarm of Flies", "Gallery"],
    220 => ["Lake of Dyes", "Gallery"],
    221 => ["Corridor", "Empty Street"],
    224 => ["Vanishing Ruins", "Vanishing Ruins"],
    225 => ["Dark Gate", "Abandoned Facility"],
    226 => ["Sewer", "Empty Street"],
    228 => ["Origin of Ruination", "Vanishing Ruins"],
    229 => ["Vanishing Ruins", "Vanishing Ruins"],
    230 => ["Corpse Storage", "Eerie Street"],
    231 => ["Locked Room", ""],
    234 => ["City of Unending Rain", "City of Unending Rain"],
    235 => ["The End", "Distant Land of The End"],
    240 => ["Transit Corridor", "Sulfur Pool of Corpses"],
    241 => ["Incubation Room", "Lunar Base"],
    242 => ["Ancient Dark Gate Ruins", "Nightglow Mines"],
    243 => ["Roaring Seaside", "City of Unending Rain"],
    244 => ["Fisherman's House", "City of Unending Rain"],
    245 => ["Reservoir", "City of Unending Rain"],
    246 => ["Floor of Beasts", "Nightglow Mines"],
    247 => ["Cold Room B2", "Basement"],
    248 => ["Central Hall", "Lunar Base"],
    249 => ["Flowering Coast", "Coastal Vista"],
    250 => ["Luo-Qian's Labotory", "Vanishing Ruins"],
    251 => ["Ambush Room", "Vanishing Ruins"],
    252 => ["Rubble Pile", "Vanishing Ruins"],
    254 => ["Battlegrounds", "Vanishing Ruins"],
    255 => ["Slaughter Ground", "Vanishing Ruins"],
    256 => ["New Tianyan Science Museum", "Vanishing Ruins"],
    257 => ["Gunpowder-Covered Street", "Vanishing Ruins"],
    258 => ["Miller's Underground Clinic", "Empty Street"],
    260 => ["Data Monitoring Room", "Lunar Base"],
    261 => ["Fractured Space in Time", "Lunar Base"],
    262 => ["Vertical Path", "Vanishing Ruins"],
    263 => ["Control Room", "Lunar Base"],
    264 => ["Sea of Stars", "Sea of Stars"],
    265 => ["Stomach of a Dead Corpse", "Nightglow Mines"],
    267 => ["Malpositioned Organ", "Nightglow Mines"],
    269 => ["Cave of R'lyeh", "Nightglow Mines"],
    270 => ["Silent Ground of Faint Light", "Nightglow Mines"],
    274 => ["Alleyway", "Coastal Vista"],
    275 => ["Distant End", "Distant Land of The End"],
    276 => ["Ruins of The End", "Distant Land of The End"],
    278 => ["Sunken Layer", "Distant Land of The End"],
    279 => ["Beneath the Spiral of The End", "Distant Land of The End"],
    280 => ["Underground Eternal Night", "Distant Land of The End"],
    281 => ["Bar | ~COLORS~", "Gallery"],
    282 => ["Suburban Cemetery", "Suburban Cemetery & Outer Village"],
    285 => ["Silent Graveyard", "Gallery"],
    286 => ["World's Scar", "Nightglow Mines"],
    289 => ["Town Square", "Gallery"],
    290 => ["Further Down, \u25A0\u25A0", "Distant Land of The End"],
    292 => ["Absorption Device", "Gallery"],
    293 => ["Lumberyard", "Gallery"],
    294 => ["Train Station", "Empty Street"],
    296 => ["Station Work Area", "Empty Street"],
    297 => ["Stagnant Street", "Empty Street"],
    298 => ["Stagnant Street", "Empty Street"],
    299 => ["Small Hideout", "Empty Street"],
    300 => ["Far Street", "Empty Street"],
    303 => ["Grand Cemetery of Coffins", "Cemetery of Coffins"],
    307 => ["Antechamber of the Abyss", "Cemetery of Coffins"],
    308 => ["Poisoned Grounds", "Suburban Cemetery & Outer Village"],
    310 => ["Shrouding Fog", "Empty Street"],
    311 => ["Shrouding Fog", "Empty Street"],
    313 => ["Town Center", "Eerie Street"],
    314 => ["Small Plaza", "Eerie Street"],
    315 => ["Rusting Garden", "Hell of Black Moths"],
    316 => ["Hell of Black Moths", "Hell of Black Moths"],
    317 => ["Derelict Foyer", "Hell of Black Moths"],
    318 => ["Fractured Corridor", "Hell of Black Moths"],
    319 => ["Seaside Fortress Basement", "Seaside Fortress Basement"],
    321 => ["Underground Club", "Vanishing Ruins"],
    322 => ["Floor of Bone-Bound Insects", "Nightglow Mines"],
    323 => ["Floor of Bone-Bound Insects", "Nightglow Mines"],
    324 => ["Damp Ruins", "Nightglow Mines"],
    327 => ["Control Room", "Hell of Black Moths"],
    328 => ["Artificial Human Testing Grounds", "Hell of Black Moths"],
    330 => ["Comms Station", "Hell of Black Moths"],
    333 => ["Checkpoint", "Hell of Black Moths"],
    336 => ["Seaside Fortress", "Seaside Fortress Basement"],
    338 => ["Sunken Floor", "Seaside Fortress Basement"],
    339 => ["Piled Corpses Floor", "Seaside Fortress Basement"],
    340 => ["Disposal Room", "Seaside Fortress Basement"],
    341 => ["Muster Room", "Seaside Fortress Basement"],
    342 => ["Security Station", "Seaside Fortress Basement"],
    344 => ["Hidden Alley", "Eerie Street"],
    345 => ["Stairwell", "Eerie Street"],
    346 => ["River Horizon", "Eerie Street"],
    347 => ["Mountainside Village", "Suburban Cemetery & Outer Village"],
    349 => ["Craggy Path", "Suburban Cemetery & Outer Village"],
    350 => ["Foot of the Mountain", "Suburban Cemetery & Outer Village"],
    353 => ["Stone Quarry", "Suburban Cemetery & Outer Village"],
    356 => ["Embryo Incubation Grounds", "Abandoned Facility"],
    362 => ["Third Train", "Abandoned Facility"],
    364 => ["Realm of Dark Thoughts", "Seaside Fortress Basement"],
    368 => ["Your Past, Your Comfort", ""],
    369 => ["Distant Device", "Seaside Fortress Basement"],
    371 => ["Dream of Eternal Descent", "Distant Land of The End"],
    373 => ["Unforeseen Underground Sea", "Nightglow Mines"],
    374 => ["Delicate Arboress", "Nightglow Mines"],
    375 => ["Stomach of the Corpse", "Nightglow Mines"],
    376 => ["Vessel of an Old God", "Nightglow Mines"],
    377 => ["Death of Calmane", "Gallery"],
    378 => ["Eerie Street", "Eerie Street"],
    379 => ["Blood-Soaked Extrusion Furnace", "Seaside Fortress Basement"],
    382 => ["Flowing Corpses", "Distant Land of The End"],
    385 => ["Chaos of the Human Heart", "Gallery"],
    386 => ["Secret Garden", "Gallery"],
    390 => ["Rusting Garden", "Hell of Black Moths"],
    391 => ["Edge of The End", "Hell of Black Moths"],
    394 => ["City of Gray Passages", "Cobalt Cityscape"],
    397 => ["City of Gray Passages", "Cobalt Cityscape"],
    422 => ["Outfall Drain", "Suburban Cemetery & Outer Village"],
    426 => ["Gate of Hell", "Vanishing Ruins"],
    428 => ["Main Lobby", "Seaside Fortress Basement"],
    432 => ["Dyeworks", "Gallery"],
    433 => ["Dyeworks", "Gallery"],
    434 => ["Tainted Street", "Empty Street"],
    435 => ["Tainted Street", "Empty Street"],
    436 => ["Embryo Incubation Grounds", "Abandoned Facility"],
    437 => ["Embryo Incubation Grounds", "Abandoned Facility"],
    439 => ["Dim-Light Pasture", "Abandoned Facility"],
    443 => ["\u25A0\u25A0 Street", "Cobalt Cityscape"],
    444 => ["\u25A0\u25A0 Street", "Cobalt Cityscape"],
    447 => ["Frozen Depths", "Nightglow Mines"],
    448 => ["Frozen Blood", "Nightglow Mines"],
  }

  # [name, boss?, region, [[drop, chance %], ...], [[enemy id, HP, souls, [rooms]], ...]]
  # One entry per name; the same enemy can have several versions (ids).
  ENEMIES = [
    ["Bolt", false, "Prologue", [], [[197, 50, 0, [90, 115, 174, 188, 205, 122]]]],
    ["Exhaust Port", false, "Prologue", [], [[198, 500, 0, [90, 115, 174, 188, 205, 122]]]],
    ["Left Arm", false, "Prologue", [], [[199, 500, 0, [90, 115, 174, 188, 205, 122]]]],
    ["Right Arm", false, "Prologue", [], [[200, 500, 0, [90, 115, 174, 188, 205, 122]]]],
    ["Rust Golem", false, "Prologue", [["Lonely Soul", 100], ["Iron Fragments", 33]], [[201, 1500, 1000, [90, 115, 174, 188, 205, 122]]]],
    ["Drowned Infant", true, "Ashen Ballroom & Home", [["Lonely Soul", 100]], [[149, 4000, 3000, [64]]]],
    ["Stained Echo of the Void", true, "Ashen Ballroom & Home", [["Humanity", 100]], [[57, 2300, 0, [20]], [67, 2300, 0, [20]]]],
    ["Unfaithful Hound", true, "Ashen Ballroom & Home", [["Soul Crystal", 100], ["Complex Soul", 100]], [[34, 12000, 15000, [15]]]],
    ["Wrapped Agony", true, "Ashen Ballroom & Home", [["Complex Soul", 100]], [[266, 8000, 7500, [198]]]],
    ["Dismembering Fiend", false, "Ashen Ballroom & Home", [["Lonely Soul", 100], ["Necrotic Tissue", 20]], [[80, 1500, 1000, [65, 66, 67]]]],
    ["Gathered Droplet", false, "Ashen Ballroom & Home", [], [[148, 15, 0, [64]]]],
    ["Murder Weapon", false, "Ashen Ballroom & Home", [], [[239, 100, 0, [65, 66, 67]], [240, 750, 0, [65, 66, 67]]]],
    ["Neighbors", false, "Ashen Ballroom & Home", [["Cooperative Soul", 25], ["Gray Clump", 17]], [[6, 2000, 750, [66, 67]]]],
    ["Ocular Sentinel", false, "Ashen Ballroom & Home", [["Lonely Soul", 25]], [[222, 3000, 3000, [31, 24, 114, 125, 161, 258, 17, 103, 87, 151, 207, 225, 346, 81, 179, 249, 281, 432, 321]], [233, 10000, 3000, [286, 447]]]],
    ["\uFF1F\uFF1F\uFF1F", false, "Ashen Ballroom & Home", [], [[17, 999999, 0, [20, 202]]]],
    ["Clone Number 17", true, "Basement", [], [[274, 12500, 15000, [247]]]],
    ["Centipedal Cyst", true, "Empty Street", [["Humanity", 100], ["Complex Soul", 100]], [[253, 8000, 20000, [143, 435]], [254, 8000, 20000, [143, 435]]]],
    ["Descended Nightdew Angel", true, "Empty Street", [["Soul Crystal", 100]], [[70, 14000, 40000, [175]]]],
    ["Fog-Crazed Demon", true, "Empty Street", [["Soul Crystal", 100], ["Humanity", 100], ["Crowded Soul", 100]], [[35, 25000, 60000, [92]]]],
    ["Mobile Execution Device", true, "Empty Street", [["Oozing Soul", 100], ["Nightglow Chunk", 100]], [[78, 7500, 50, [115, 313, 211, 243, 327]]]],
    ["Neck Lover", true, "Empty Street", [["Cooperative Soul", 100]], [[261, 2750, 1000, [99]], [262, 2750, 1000, [99]]]],
    ["Night Owl", true, "Empty Street", [["Complex Soul", 100]], [[267, 6000, 5000, [158]]]],
    ["Polluted Asteroid", true, "Empty Street", [["Crowded Soul", 100]], [[205, 10000, 50, [100]], [207, 10000, 50, [100]]]],
    ["Shadow of the Stars' Mana", true, "Empty Street", [["Crowded Soul", 100]], [[19, 40000, 80000, [175]]]],
    ["Suspicious Woman", true, "Empty Street", [], [[302, 10000, 50000, [299]], [303, 10000, 50000, [299]]]],
    ["Union Marksman", true, "Empty Street", [], [[273, 12500, 20000, [107, 9, 212]]]],
    ["Voidbound Angel", true, "Empty Street", [["Lonely Soul", 100]], [[304, 20000, 50000, [299]]]],
    ["Bisecting Crow", false, "Empty Street", [["Lonely Soul", 20], ["Gray Clump", 10], ["Humanity", 5]], [[23, 2500, 2000, [186, 200]]]],
    ["Born Substance", false, "Empty Street", [], [[341, 2000, 100, [310, 311]]]],
    ["Caged Flower", false, "Empty Street", [["Lonely Soul", 13]], [[83, 1250, 750, [125, 159]]]],
    ["Children's War Machine", false, "Empty Street", [["Soul Crystal", 20], ["Cooperative Soul", 10], ["Lonely Soul", 10]], [[179, 1600, 250, [158, 296, 300]]]],
    ["Colorless Dream", false, "Empty Street", [], [[301, 10000, 0, [299]]]],
    ["Convertor | Subterranean Heart SE-07", false, "Empty Street", [], [[156, 50000, 30000, [107, 9, 212]]]],
    ["Cystic Desire", false, "Empty Street", [], [[74, 6000, 4000, [214]]]],
    ["Dark Dweller", false, "Empty Street", [["Resonant Vial", 25], ["Lonely Soul", 25], ["Gray Clump", 20]], [[8, 1500, 250, [7, 99, 108, 109, 297, 298, 434]]]],
    ["Filthy Ooze", false, "Empty Street", [["Lonely Soul", 17], ["Necrotic Tissue", 17], ["Earthen Darkstone", 2]], [[29, 400, 60, [99]]]],
    ["Flower-Infested Hound", false, "Empty Street", [["Lonely Soul", 13]], [[82, 500, 350, [159, 70]]]],
    ["Flowering Chimera", false, "Empty Street", [["Lonely Soul", 100], ["Soul Crystal", 100]], [[51, 2500, 1000, [108]]]],
    ["Fogged One", false, "Empty Street", [["Cooperative Soul", 20], ["Soul Crystal", 10], ["Humanity", 5]], [[339, 4000, 2500, [310, 311]], [340, 5000, 2750, [310, 311]]]],
    ["Forbidden Scholar", false, "Empty Street", [["Soul Crystal", 33], ["Mysterious Talisman", 25], ["Clean Cloth", 20]], [[4, 725, 150, [7, 94, 99, 115, 143, 298, 300, 434, 435]]]],
    ["Frontier Security Officer", false, "Empty Street", [["Lonely Soul", 100], ["\"Good Crow\" Rifle", 7]], [[47, 4500, 3000, [106, 159, 168, 221, 300, 136]]]],
    ["Giant Human Slug", false, "Empty Street", [["Cherished Soul", 50]], [[61, 4000, 1000, [226, 36, 182]]]],
    ["Human Cocoon", false, "Empty Street", [["Gray Clump", 17], ["Sticky White Substance", 13], ["Cooperative Soul", 7]], [[81, 1500, 600, [154]]]],
    ["Impure Cyst", false, "Empty Street", [["Gray Clump", 20], ["Lonely Soul", 20]], [[3, 300, 50, [7, 294, 297, 298, 300, 434, 435]]]],
    ["Iron Pupa", false, "Empty Street", [["Iron Fragments", 100], ["Soul Crystal", 33], ["Lantern Quartz", 33]], [[2, 650, 200, [115, 205, 221, 294, 298]]]],
    ["KR-5 Detonating Device", false, "Empty Street", [], [[194, 200, 0, [107, 37, 9, 212]]]],
    ["Maniac", false, "Empty Street", [["Void Blossom", 100], ["Lonely Soul", 33], ["Gray Clump", 25]], [[1, 625, 100, [7, 94, 99, 115, 143, 298, 300, 434, 435]], [32, 625, 100, [7, 94, 99, 115, 143, 298, 300, 434, 435]]]],
    ["Manmade Underground Moon", false, "Empty Street", [["Soul Crystal", 20], ["Gray Clump", 13]], [[5, 2000, 500, [176, 9]]]],
    ["Mask", false, "Empty Street", [], [[219, 30, 0, [7, 99, 108, 109, 297, 298, 434]]]],
    ["Mass of the Star", false, "Empty Street", [], [[25, 999999, 0, [175]]]],
    ["Mirage of Smoke", false, "Empty Street", [["Gray Clump", 17], ["Cooperative Soul", 7], ["Sticky White Substance", 5]], [[71, 500, 0, [168, 169, 174, 176, 276]]]],
    ["Mirror Image", false, "Empty Street", [["Soul Crystal", 10], ["Complex Soul", 10], ["Humanity", 5]], [[342, 4000, 3000, [310, 311]]]],
    ["Mumbling Bladedancer", false, "Empty Street", [["Gray Clump", 17], ["Cooperative Soul", 7], ["Sticky White Substance", 5]], [[72, 1600, 800, [168, 169, 174, 176]]]],
    ["Musket Fiend-T", false, "Empty Street", [["Mercury Bullet", 25], ["Bandage", 20], ["Ballistic Shield", 5]], [[221, 7500, 4250, [188, 311, 118, 81, 215]]]],
    ["Mutated Doctor", false, "Empty Street", [["Lonely Soul", 100]], [[50, 2000, 1000, [45]]]],
    ["Nuclear Rat", false, "Empty Street", [["Beast's Fang", 50], ["Gray Clump", 10]], [[22, 100, 50, [7, 205, 297]]]],
    ["Patient", false, "Empty Street", [["Cherished Soul", 100]], [[49, 1500, 500, [45]]]],
    ["Plugged-In Human Bomb", false, "Empty Street", [["Gray Clump", 17], ["Cooperative Soul", 7], ["Sticky White Substance", 5]], [[66, 2500, 300, [196]], [68, 1000, 300, [171]]]],
    ["Puppeted Assassin", false, "Empty Street", [["Lonely Soul", 33], ["Gray Clump", 25], ["Sticky White Substance", 20]], [[41, 1000, 400, [107]]]],
    ["Pus of Humanity", false, "Empty Street", [], [[79, 3000, 2000, [214]]]],
    ["Shell Substance", false, "Empty Street", [["Gray Clump", 17], ["Sticky White Substance", 13], ["Cooperative Soul", 7]], [[73, 1500, 800, [168]]]],
    ["Spiraling Fog", false, "Empty Street", [], [[36, 33333, 0, [92]]]],
    ["Sublimated Madness", false, "Empty Street", [["Gray Clump", 17], ["Sticky White Substance", 13], ["Cooperative Soul", 7]], [[75, 1500, 800, [168]]]],
    ["Tortured Saint", false, "Empty Street", [], [[312, 750, 500, [114, 171, 247, 55, 353, 314, 356, 85, 246, 267, 269, 281, 229, 319]]]],
    ["Void Blossom", false, "Empty Street", [["Void Blossom", 100]], [[218, 5, 0, [7, 94, 99, 115, 143, 298, 300, 434, 435]], [220, 5, 0, [99]]]],
    ["Wires", false, "Empty Street", [], [[232, 99999, 0, [115, 313, 211, 243, 327]]]],
    ["Bloodcursed One", true, "Cemetery of Coffins", [["Lonely Soul", 100], ["Soul Crystal", 100], ["Humanity", 100]], [[58, 6000, 5000, [303]]]],
    ["Corpse Collector", true, "Cemetery of Coffins", [["Oozing Soul", 100]], [[208, 15000, 60000, [37]], [210, 15000, 60000, [37]], [306, 50000, 50, [242]]]],
    ["Chest Mimic", false, "Cemetery of Coffins", [], [[121, 5000, 4500, [76, 102, 123, 234, 255]]]],
    ["Coffin", false, "Cemetery of Coffins", [], [[209, 20000, 0, [37]]]],
    ["Coffin Dweller", false, "Cemetery of Coffins", [["Gray Clump", 17], ["Lonely Soul", 17]], [[59, 2500, 1000, [35, 282]], [60, 2500, 1000, [35, 282]]]],
    ["Cursed Eyeball", false, "Cemetery of Coffins", [["Cherished Soul", 13], ["Cursed Eyeball", 13]], [[204, 1500, 1000, [303]]]],
    ["Seaside Corpse Gel", false, "Cemetery of Coffins", [["Giant Mushroom", 33], ["Cooperative Soul", 20]], [[91, 4000, 2000, [33, 303, 307]]]],
    ["Soul of the Coffin", false, "Cemetery of Coffins", [], [[211, 999999, 80000, [37]]]],
    ["Soul-Infested Mushroom", false, "Cemetery of Coffins", [["Giant Mushroom", 50], ["Cherished Soul", 33], ["Gray Clump", 13]], [[93, 2500, 500, [33, 35, 37, 303]]]],
    ["Subterranean Phantom", false, "Cemetery of Coffins", [["Soul Crystal", 20], ["Lonely Soul", 13], ["Gray Clump", 13]], [[92, 850, 200, [37]]]],
    ["Undead Silk Raven", false, "Cemetery of Coffins", [["Lonely Soul", 33], ["Giant Mushroom", 33]], [[94, 1800, 1400, [33, 35, 76, 303, 307]], [95, 2100, 1400, [33, 35, 37, 76, 303, 307]], [114, 5500, 3500, [33, 35, 303]]]],
    ["Naive Tree of the Forest", true, "Suburban Cemetery & Outer Village", [["Complex Soul", 100]], [[214, 25000, 65000, [93]]]],
    ["Obsessed Doctor", true, "Suburban Cemetery & Outer Village", [["Complex Soul", 100], ["Resonant Vial", 100]], [[108, 11000, 10000, [89, 350]]]],
    ["Purity and Addiction", true, "Suburban Cemetery & Outer Village", [["Complex Soul", 100]], [[406, 30000, 30000, [72]]]],
    ["Attached Soul", false, "Suburban Cemetery & Outer Village", [], [[101, 500, 0, [39, 127, 282]]]],
    ["Beast Spirit", false, "Suburban Cemetery & Outer Village", [["Humanity", 5]], [[391, 5000, 0, [282, 324]]]],
    ["Coffin Biter", false, "Suburban Cemetery & Outer Village", [["Lonely Soul", 17], ["Gray Clump", 17]], [[135, 2222, 1500, [308]]]],
    ["Corpse Fiend", false, "Suburban Cemetery & Outer Village", [["Lonely Soul", 25]], [[116, 1500, 50, [39, 126, 282]], [117, 1500, 50, [39, 126, 282]]]],
    ["Corpse Reviver", false, "Suburban Cemetery & Outer Village", [["Complex Soul", 10], ["Researcher's Cap", 10], ["Humanity", 10]], [[104, 3500, 1800, [39, 126, 282]]]],
    ["Corpse Wolf", false, "Suburban Cemetery & Outer Village", [["Lonely Soul", 20], ["Beast's Fang", 20]], [[177, 1500, 1500, [89, 117, 126, 146, 347, 349, 350]]]],
    ["Cursed Floodbloom", false, "Suburban Cemetery & Outer Village", [["Sticky White Substance", 33], ["Lonely Soul", 17]], [[15, 1000, 750, [51, 422, 52, 178, 180, 181, 244]]]],
    ["Expecting Mother", false, "Suburban Cemetery & Outer Village", [["Humanity", 5]], [[389, 3000, 3500, [282]]]],
    ["Faux Umbilical Cord", false, "Suburban Cemetery & Outer Village", [["Humanity", 5]], [[390, 2000, 0, [282]]]],
    ["God of Humus", false, "Suburban Cemetery & Outer Village", [["Complex Soul", 50]], [[181, 4500, 5000, [89, 102, 126, 146, 349]]]],
    ["God of Salvation", false, "Suburban Cemetery & Outer Village", [["Lonely Soul", 20]], [[180, 1000, 3000, [89, 126]]]],
    ["Head", false, "Suburban Cemetery & Outer Village", [["Complex Soul", 13]], [[112, 750, 250, [282]]]],
    ["Lamp of Slumber", false, "Suburban Cemetery & Outer Village", [["Cherished Soul", 33]], [[110, 500, 100, [39, 127, 282]]]],
    ["Left Hand", false, "Suburban Cemetery & Outer Village", [], [[243, 4000, 0, [89, 350]]]],
    ["Parading Chanter", false, "Suburban Cemetery & Outer Village", [["Soul Crystal", 20], ["Mysterious Talisman", 17], ["Complex Soul", 10]], [[105, 2500, 2000, [39, 127, 282]]]],
    ["Resplendence of the Mountain", false, "Suburban Cemetery & Outer Village", [["Complex Soul", 100]], [[202, 5000, 1000, [93]], [203, 5000, 1000, [93]]]],
    ["Right Hand", false, "Suburban Cemetery & Outer Village", [], [[242, 3000, 0, [89, 350]]]],
    ["Rotten Dream", false, "Suburban Cemetery & Outer Village", [["Cooperative Soul", 25], ["Soul Crystal", 11]], [[106, 2000, 750, [282]]]],
    ["Security Team Captain", false, "Suburban Cemetery & Outer Village", [["Lonely Soul", 33], ["Twofold Judgment", 10]], [[345, 12000, 10000, [282, 228, 254, 330]]]],
    ["Union Medic", false, "Suburban Cemetery & Outer Village", [["Complex Soul", 10], ["Researcher's Cap", 10], ["Humanity", 10]], [[113, 4000, 3500, [73, 74]]]],
    ["Village Hunter", false, "Suburban Cemetery & Outer Village", [["Illusory Teardrop", 50], ["Quiver", 20], ["Bow", 5], ["Spear", 5]], [[175, 2000, 2250, [89, 126, 347, 349, 350]], [176, 2500, 2250, [89, 126, 347, 350]], [178, 5000, 4000, [40, 347, 350]], [184, 2700, 3250, [347, 349, 350]]]],
    ["White Fungal Dweller", false, "Suburban Cemetery & Outer Village", [["Lonely Soul", 25]], [[118, 750, 500, [40, 41, 42]]]],
    ["Worldscorcher", false, "Suburban Cemetery & Outer Village", [["Complex Soul", 100]], [[52, 10000, 10000, [75]], [55, 10000, 10000, [75]]]],
    ["Champion's Faithful | The Black Crow", true, "Abandoned Facility", [["Complex Soul", 100]], [[278, 20000, 40000, [362]]]],
    ["Clone Number 11", true, "Abandoned Facility", [], [[272, 12500, 12000, [53]]]],
    ["Electric Lily | Voltaic Security Officer", true, "Abandoned Facility", [["Lonely Soul", 100]], [[346, 25000, 30000, [56]]]],
    ["Escapee", true, "Abandoned Facility", [["Complex Soul", 100], ["Resonant Vial", 100]], [[269, 12500, 10000, [19]]]],
    ["Humanoid Collective", true, "Abandoned Facility", [], [[37, 22500, 60000, [167]]]],
    ["Neverending Warfare", true, "Abandoned Facility", [], [[413, 40000, 60000, [225]]]],
    ["Ranchmaster", true, "Abandoned Facility", [["Complex Soul", 100]], [[28, 12000, 75000, [439]]]],
    ["Caretaker", false, "Abandoned Facility", [["Gray Clump", 10]], [[39, 1500, 2500, [6, 356, 437]]]],
    ["Cranial Nerves", false, "Abandoned Facility", [], [[252, 7500, 25000, [167]]]],
    ["Half-Insect Fool", false, "Abandoned Facility", [["Lonely Soul", 33], ["Gray Clump", 33], ["Necrotic Tissue", 33]], [[18, 1800, 1500, [356, 436]]]],
    ["Mirage", false, "Abandoned Facility", [], [[251, 999999, 0, [167]]]],
    ["Moving Vessel", false, "Abandoned Facility", [["Gray Clump", 20]], [[26, 800, 500, [436, 437]]]],
    ["Mutagenic Lamp", false, "Abandoned Facility", [], [[40, 350, 0, [6, 356, 437]]]],
    ["Mutated Guard", false, "Abandoned Facility", [["Compressed Air", 33], ["Lonely Soul", 25], ["Mercury Bullet", 17], ["Cooperative Soul", 13]], [[76, 3750, 3000, [29, 53, 58, 150]], [77, 3250, 3000, [28, 29, 53]]]],
    ["Sewage Slime", false, "Abandoned Facility", [["Cooperative Soul", 50], ["Acidic Vial", 33]], [[24, 2250, 1500, [6, 105, 149, 356, 437, 439]]]],
    ["Shedded Shell", false, "Abandoned Facility", [["Cooperative Soul", 25], ["Mask of Personalities", 10]], [[65, 1500, 2000, [28, 29, 150]]]],
    ["Stolen Eyeball", false, "Abandoned Facility", [], [[236, 50, 0, [356, 436]]]],
    ["Father of Absolution", true, "Eerie Street", [["Pure Horror", 50], ["Complex Soul", 10]], [[393, 7500, 5000, [196, 199]]]],
    ["Red-Clad Giant", true, "Eerie Street", [["Soul Crystal", 100], ["Cooperative Soul", 100]], [[183, 27500, 50000, [202]]]],
    ["Screwhead", true, "Eerie Street", [["Complex Soul", 100], ["Resonant Vial", 100]], [[271, 12500, 20000, [313]]]],
    ["Augmentor", false, "Eerie Street", [["Complex Soul", 10]], [[88, 3500, 3500, [192]]]],
    ["Beast of Guidance", false, "Eerie Street", [["Cherished Soul", 100], ["Humanity", 7]], [[102, 8000, 6000, [191, 204, 314]]]],
    ["Conflagrator", false, "Eerie Street", [["Iron Fragments", 33], ["Incendiary Vial", 20]], [[382, 5500, 4500, [196, 224, 229, 252, 254, 426]]]],
    ["Deathcaller Angel", false, "Eerie Street", [["Crowded Soul", 10]], [[12, 5000, 10000, [230, 255, 394, 397]]]],
    ["Devouring Undying", false, "Eerie Street", [["Pure Horror", 50], ["Complex Soul", 10]], [[98, 4000, 3000, [192, 199, 195]]]],
    ["Executioner", false, "Eerie Street", [["Complex Soul", 13], ["Humanity", 7]], [[97, 4000, 2750, [313, 344, 345, 378, 195]]]],
    ["Frenzied Eerie Street Resident", false, "Eerie Street", [["Pure Horror", 50], ["Cooperative Soul", 25], ["Humanity", 7]], [[90, 4000, 2500, [200, 313, 344, 378]]]],
    ["Hideous Doll", false, "Eerie Street", [], [[125, 100, 0, [200, 313]]]],
    ["Human Explosion", false, "Eerie Street", [["Gray Clump", 17], ["Cooperative Soul", 7], ["Sticky White Substance", 5]], [[401, 3000, 2500, [196]]]],
    ["Injector", false, "Eerie Street", [["Intravenous Vial", 17]], [[130, 1000, 0, [200, 313]]]],
    ["Killer Rabbit", false, "Eerie Street", [["Gray Clump", 33], ["Cooperative Soul", 20], ["Lonely Soul", 13]], [[126, 3000, 2000, [200, 313]]]],
    ["Lamp Shadow", false, "Eerie Street", [], [[120, 500, 1000, [204, 313, 344, 378]]]],
    ["Motherly Graveworm", false, "Eerie Street", [["Complex Soul", 10], ["Humanity", 5]], [[103, 2500, 2000, [190, 192, 195]]]],
    ["Premier's Young Squire", false, "Eerie Street", [["Soul Crystal", 100], ["Cooperative Soul", 100]], [[182, 12500, 40000, [202]], [186, 12500, 40000, [202]]]],
    ["Pure Horror", false, "Eerie Street", [["Pure Horror", 50]], [[89, 1500, 0, [200, 313, 344, 378]]]],
    ["Security Officer", false, "Eerie Street", [["Lonely Soul", 33], ["\"Good Crow\" Rifle", 7]], [[48, 7500, 5000, [201, 313, 314, 378, 85, 333]]]],
    ["Smiling Mask", false, "Eerie Street", [], [[122, 10000, 6005, [77, 153, 185]]]],
    ["Special Administration Unit", false, "Eerie Street", [["Complex Soul", 13], ["Serum MAT-D", 10], ["Humanity", 7]], [[99, 3000, 2500, [313, 344, 345, 378]]]],
    ["False Dragon of the Depths", true, "Riverside of the Lost", [["Crowded Soul", 100]], [[160, 28000, 72500, [137]], [161, 28000, 72500, [137]]]],
    ["Arm", false, "Riverside of the Lost", [], [[229, 2000, 100, [87]]]],
    ["Bird Angel", false, "Riverside of the Lost", [["Lonely Soul", 33], ["Pure Horror", 25], ["Complex Soul", 7]], [[134, 4000, 2000, [87]]]],
    ["Crawler", false, "Riverside of the Lost", [["Lonely Soul", 17], ["Pure Horror", 17], ["Gray Clump", 13]], [[159, 3000, 2500, [87]]]],
    ["Exposed Brain", false, "Riverside of the Lost", [], [[230, 500, 0, [87]]]],
    ["Ratman Descendant", false, "Riverside of the Lost", [["Beast's Fang", 50], ["Gray Clump", 10]], [[255, 2500, 2500, [136, 141]]]],
    ["Scavenger Spider", false, "Riverside of the Lost", [["Gray Clump", 20]], [[21, 3333, 1800, [136, 139, 140, 141]]]],
    ["Expedition Team Member", true, "Nightglow Mines", [["Complex Soul", 100]], [[275, 18000, 20000, [374]]]],
    ["Nameless One of the Vessel", true, "Nightglow Mines", [["Cherished Soul", 100]], [[168, 15000, 20000, [376]]]],
    ["Phantom of the Great Ocean", true, "Nightglow Mines", [["Crowded Soul", 100]], [[167, 40000, 100000, [270]]]],
    ["Raven of the Blade", true, "Nightglow Mines", [["Complex Soul", 100]], [[276, 30000, 50000, [324]]]],
    ["Souldbound Thick Fog", true, "Nightglow Mines", [["Crowded Soul", 100]], [[165, 40000, 100000, [270]]]],
    ["Young Sculptor", true, "Nightglow Mines", [["Complex Soul", 100]], [[264, 10000, 7500, [10]]]],
    ["Abyssal Dweller", false, "Nightglow Mines", [["Gray Clump", 17], ["Lonely Soul", 17]], [[294, 7500, 10000, [323]]]],
    ["Abyssal Stargazer", false, "Nightglow Mines", [["Lonely Soul", 100]], [[293, 5000, 0, [246, 322]]]],
    ["Ancient Ant", false, "Nightglow Mines", [["Beast's Fang", 50]], [[295, 10000, 150, [322]]]],
    ["Ancient Beast", false, "Nightglow Mines", [["Beast's Fang", 50]], [[313, 10000, 50, [246]]]],
    ["Ancient Malice", false, "Nightglow Mines", [["Crowded Soul", 100]], [[164, 5000, 0, [270]]]],
    ["Beast's Egg", false, "Nightglow Mines", [["Beast's Fang", 50]], [[314, 4444, 50, [246]]]],
    ["Darkened Humanities", false, "Nightglow Mines", [["Beast's Fang", 50]], [[296, 3000, 150, [246]]]],
    ["Ever-Tearing Car Accident", false, "Nightglow Mines", [["Cooperative Soul", 100]], [[157, 999999, 0, [81]]]],
    ["Frozen Blood of the Mother", false, "Nightglow Mines", [], [[292, 3000, 5000, [448]]]],
    ["Humanoid Embryo", false, "Nightglow Mines", [["Cherished Soul", 100]], [[169, 10000, 5000, [265, 267, 375]]]],
    ["Lingering Souls", false, "Nightglow Mines", [], [[308, 999999, 0, [242]]]],
    ["Magic Golem", false, "Nightglow Mines", [["Lantern Quartz", 50], ["Nightglow Shard", 5]], [[20, 4000, 2250, [9]]]],
    ["Oil Fish", false, "Nightglow Mines", [["Nightglow Shard", 20], ["Soul Crystal", 20]], [[174, 7500, 6000, [119, 373]]]],
    ["R'lyeh Jellyfish", false, "Nightglow Mines", [["Complex Soul", 100]], [[166, 3500, 4000, [119]]]],
    ["Seasmoke", false, "Nightglow Mines", [["Complex Soul", 100], ["Humanity", 10]], [[170, 4000, 4000, [373]], [173, 5000, 4000, [373]]]],
    ["Soon Human", false, "Nightglow Mines", [], [[299, 3000, 50, [246]]]],
    ["Stone Womb", false, "Nightglow Mines", [["Cooperative Soul", 100]], [[265, 3000, 0, [10]]]],
    ["Unfathomable Wet Nurse", false, "Nightglow Mines", [], [[300, 10000, 50, [246]]]],
    ["Sludgeface", true, "Sulfur Pool of Corpses", [["Complex Soul", 100], ["Blissful Soil", 100]], [[268, 15000, 10000, [71]]]],
    ["The Great Alchemist", true, "Sulfur Pool of Corpses", [["Crowded Soul", 100], ["Psychotropic Drug", 100], ["Cradlesong", 100]], [[305, 22000, 75000, [240]]]],
    ["Alchemist", false, "Sulfur Pool of Corpses", [["Cherished Soul", 50], ["Human Liver", 50]], [[45, 3200, 3000, [36, 85, 182]]]],
    ["Corpses of the Pool", false, "Sulfur Pool of Corpses", [["Earthen Darkstone", 20], ["Crowded Soul", 7]], [[46, 8500, 7500, [36, 182]]]],
    ["Human Slug", false, "Sulfur Pool of Corpses", [["Cherished Soul", 50], ["Gray Clump", 20]], [[44, 1000, 1000, [36, 182]]]],
    ["Lingering Lightning", false, "Sulfur Pool of Corpses", [], [[297, 999999, 0, [240]]]],
    ["Musket Fiend", false, "Sulfur Pool of Corpses", [["Mercury Bullet", 25], ["Bandage", 20], ["Tactical Dagger", 5]], [[212, 3000, 3500, [86, 209]]]],
    ["Great Disaster of the Sea", true, "City of Unending Rain", [["Crowded Soul", 100]], [[307, 30000, 75000, [243]]]],
    ["Ever-Singing Fisherman", false, "City of Unending Rain", [["Cooperative Soul", 25], ["Acidic Vial", 20], ["Sticky White Substance", 8]], [[43, 2500, 2500, [179, 211, 243, 245]]]],
    ["Maiden of the Rain", false, "City of Unending Rain", [["Bottled Water", 50], ["Lonely Soul", 17]], [[14, 3000, 1750, [52, 178, 180, 181]]]],
    ["Rain Sprout", false, "City of Unending Rain", [["Lonely Soul", 100]], [[13, 250, 50, [52, 178, 180, 181]]]],
    ["Soaked Cornerstone", false, "City of Unending Rain", [["Lonely Soul", 100], ["Rock", 100], ["Lantern Quartz", 50]], [[16, 5000, 3750, [234]]]],
    ["Tendril from the Abyss", false, "City of Unending Rain", [["Lonely Soul", 100]], [[10, 5000, 2250, [52, 78, 211, 245]], [11, 5000, 2250, [52, 78, 211, 245]]]],
    ["Ulcerated Fishfolk", false, "City of Unending Rain", [["Fish Oil Vial", 33], ["Cooperative Soul", 25], ["Acidic Vial", 20]], [[27, 1000, 750, [234]], [30, 3250, 2500, [243]]]],
    ["Polluted Water Pupa", true, "Coastal Vista", [["Complex Soul", 100], ["Intravenous Vial", 100], ["Gray Clump", 20]], [[409, 20000, 30000, [211]]]],
    ["Sulfur King", true, "Coastal Vista", [], [[215, 40000, 125000, [211]]]],
    ["Depraved Gemini", false, "Coastal Vista", [["Complex Soul", 100], ["Intravenous Vial", 100], ["Gray Clump", 20]], [[287, 10000, 10000, [274]]]],
    ["Tentacle", false, "Coastal Vista", [], [[224, 15000, 10000, [211]], [225, 15000, 10000, [211]]]],
    ["Lovecalling Beast", true, "Gallery", [], [[417, 25000, 60000, [433]]]],
    ["Mistress of the Painting", true, "Gallery", [], [[367, 30000, 125000, [220]], [368, 30000, 125000, [220]]]],
    ["Orchid Blood", true, "Gallery", [], [[376, 20000, 15000, [219]]]],
    ["Peacock Mound", true, "Gallery", [], [[372, 40000, 35000, [285]]]],
    ["Shape of Chaos | Discolored", true, "Gallery", [], [[369, 60000, 125000, [220]], [371, 60000, 125000, [220]]]],
    ["Sway Misa", true, "Gallery", [["Complex Soul", 100]], [[284, 30000, 50000, [216]]]],
    ["Blade of Chaos", false, "Gallery", [], [[111, 100, 0, [385]]]],
    ["Chime Golem", false, "Gallery", [["Paper Dart", 33]], [[109, 7500, 5000, [385]]]],
    ["Cobalt Maniac | Greatsword", false, "Gallery", [["Lonely Soul", 33]], [[445, 25000, 15000, [386]]]],
    ["Cobalt Maniac | Twin Blades", false, "Gallery", [["Lonely Soul", 33]], [[444, 15000, 15000, [386]]]],
    ["Figure of Chaos", false, "Gallery", [], [[123, 15000, 50, [216, 218]]]],
    ["Gargoyle Candle", false, "Gallery", [["Paper Dart", 33]], [[107, 22500, 12500, [385]]]],
    ["His Art", false, "Gallery", [["Frigid Wedgestone", 33], ["Cooperative Soul", 20]], [[285, 999999, 0, [216]]]],
    ["Howling Discolored", false, "Gallery", [], [[373, 13000, 8000, [289, 293]]]],
    ["Painted Cold Raven", false, "Gallery", [["Paper Dart", 33], ["Factory Ice", 33], ["Lonely Soul", 20]], [[56, 3000, 3000, [216]]]],
    ["Painted Mechanical Doll", false, "Gallery", [], [[54, 6000, 7500, [69, 216]]]],
    ["Painted Mite", false, "Gallery", [], [[53, 2222, 500, [69, 216, 289]]]],
    ["Pen of Cloudy Mist", false, "Gallery", [], [[62, 5000, 3000, [68, 69]]]],
    ["Princess of Hell", false, "Gallery", [["Sanguine Tulip", 13]], [[63, 15000, 10000, [377]]]],
    ["Rotten Chaos", false, "Gallery", [["Paper Dart", 33]], [[69, 7500, 3500, [289, 292, 293, 385]]]],
    ["Silverfish", false, "Gallery", [["Paper Dart", 33]], [[64, 5000, 50, [289, 292, 293, 385]]]],
    ["Small Nameless Nightmare", false, "Gallery", [], [[370, 5000, 10000, [220]]]],
    ["Torrential Chaos", false, "Gallery", [["Paper Dart", 33]], [[87, 30000, 30000, [289]]]],
    ["Violet-Tailed Scorpion", false, "Gallery", [["Paper Dart", 33]], [[85, 3000, 3500, [289]]]],
    ["Black Moth and Poison Wasp", true, "Hell of Black Moths", [["Crowded Soul", 100]], [[354, 35000, 100000, [328]], [355, 35000, 100000, [328]]]],
    ["Coffin of Bitter Resentment", true, "Hell of Black Moths", [["Crowded Soul", 100], ["Accrued Soul Remnant", 100]], [[422, 15000, 25000, [316]], [423, 15000, 25000, [316]]]],
    ["Dream of Filthy Cicadas | The Assassin", true, "Hell of Black Moths", [], [[257, 20000, 10000, [327]], [258, 20000, 10000, [327]]]],
    ["Narora | Lord of Thorns", true, "Hell of Black Moths", [["Complex Soul", 100]], [[403, 27500, 60000, [391]]]],
    ["Iron Golem", false, "Hell of Black Moths", [], [[344, 50000, 50000, [390]]]],
    ["Nameless War Fiend", false, "Hell of Black Moths", [], [[322, 6000, 6000, [317, 318, 327, 330]]]],
    ["Roaring Hydra", false, "Hell of Black Moths", [], [[343, 5000, 7500, [315]]]],
    ["Rusted Iron Golem", false, "Hell of Black Moths", [], [[323, 6000, 6000, [317, 318, 327, 330]]]],
    ["Rusting Cloud", false, "Hell of Black Moths", [["Gray Clump", 17], ["Cooperative Soul", 7], ["Sticky White Substance", 5]], [[86, 1500, 0, [317, 318, 327, 330]]]],
    ["Ulcerated Prototype", false, "Hell of Black Moths", [], [[324, 5000, 5000, [317, 318]]]],
    ["Lunar Keystone MS07-1103", true, "Lunar Base", [["Complex Soul", 100]], [[283, 17500, 20000, [248]]]],
    ["Narora | Merry, the Moonbathed One", true, "Lunar Base", [["Crowded Soul", 100]], [[310, 37500, 92500, [263]], [318, 37500, 92500, [263]]]],
    ["Ashen Remains", false, "Lunar Base", [["Umbral Veil", 50]], [[326, 3333, 7500, [261]], [328, 3333, 7500, [263]], [330, 3333, 7500, [263]]]],
    ["Exiled Humanity", false, "Lunar Base", [["Sticky White Substance", 50]], [[277, 100, 0, [212]]]],
    ["Lunar Bride", false, "Lunar Base", [["Frigid Wedgestone", 33], ["Cooperative Soul", 20]], [[154, 3500, 4000, [248]]]],
    ["Lunar Researcher", false, "Lunar Base", [["Frigid Wedgestone", 33], ["Cooperative Soul", 20]], [[155, 3750, 5000, [215, 241, 248]]]],
    ["Moon Fae", false, "Lunar Base", [["Frigid Wedgestone", 33], ["Cooperative Soul", 20]], [[153, 5000, 5000, [215]]]],
    ["Pure White Statue", false, "Lunar Base", [["Humanity", 100], ["Lonely Soul", 100]], [[9, 2500, 0, [215, 250]]]],
    ["Small Reaper", false, "Lunar Base", [["Cooperative Soul", 20]], [[152, 1000, 2000, [217, 241, 260]]]],
    ["Dead Man's Avarice", true, "Vanishing Ruins", [["Complex Soul", 100]], [[454, 22500, 30000, [229]]]],
    ["Drowned in a Moonlit Dream", true, "Vanishing Ruins", [["Complex Soul", 100], ["Intravenous Vial", 100], ["Gray Clump", 20]], [[410, 25000, 50000, [148]], [411, 32500, 50000, [148]]]],
    ["Gunsmoke Swallowtail", true, "Vanishing Ruins", [["Crowded Soul", 100]], [[309, 32500, 80000, [257]], [311, 32500, 80000, [257]]]],
    ["Incinerator of Flowers | The Red Crow", true, "Vanishing Ruins", [["Complex Soul", 100]], [[286, 15000, 30000, [256]]]],
    ["Beast of Human Screams", false, "Vanishing Ruins", [["Gray Clump", 33]], [[379, 7500, 5000, [251, 252]]]],
    ["Blackcloak Soldier", false, "Vanishing Ruins", [["Serum ATK-C", 33], ["Complex Soul", 20], ["Steel Hengdao", 7]], [[383, 6000, 4250, [254, 262]]]],
    ["Gunfire Crow", false, "Vanishing Ruins", [["Iron Fragments", 33], ["Incendiary Vial", 20]], [[380, 2000, 2000, [224, 229, 254]]]],
    ["Hand", false, "Vanishing Ruins", [], [[455, 444, 0, [229]]]],
    ["Highway Tyrant", false, "Vanishing Ruins", [["Complex Soul", 20], ["Crowded Soul", 7], ["Nightglow Chunk", 5]], [[377, 17500, 6000, [229, 254]], [378, 17500, 6000, [229, 254]]]],
    ["Mobile Scorching Ruin", false, "Vanishing Ruins", [["Rock", 50], ["Soul Crystal", 33], ["Cinder Thawstone", 20]], [[381, 1500, 1000, [229, 252, 254, 426]]]],
    ["Mayfly Remnant", false, "Cobalt Cityscape", [["Complex Soul", 100]], [[395, 7500, 50, [443, 444]]]],
    ["Devourer of Flowerbeds | Ave Maria", true, "Seaside Fortress Basement", [["Complex Soul", 100]], [[263, 20000, 40000, [364]]]],
    ["Fortress Colossus", true, "Seaside Fortress Basement", [["Crowded Soul", 7]], [[357, 20000, 10000, [339, 342]]]],
    ["Guardian of the Meridian", true, "Seaside Fortress Basement", [["Lonely Soul", 100]], [[419, 65000, 90000, [369]], [421, 65000, 90000, [369]]]],
    ["Sorceress of the Winter Sea | Qian", true, "Seaside Fortress Basement", [["Complex Soul", 100]], [[364, 30000, 22500, [338]]]],
    ["The Eternal Ermerlius", true, "Seaside Fortress Basement", [], [[412, 75000, 80000, [379]]]],
    ["Afterimage", false, "Seaside Fortress Basement", [["Lonely Soul", 100]], [[420, 999999, 0, [369]]]],
    ["Bronze Knight", false, "Seaside Fortress Basement", [["Lonely Soul", 33]], [[362, 10000, 6000, [338, 340, 428]]]],
    ["Death Wanderer", false, "Seaside Fortress Basement", [["Lonely Soul", 33]], [[352, 5000, 5000, [338]]]],
    ["Defector Witch | Qiu Yun-Zi", false, "Seaside Fortress Basement", [["Lonely Soul", 33]], [[347, 13000, 20000, [319]]]],
    ["Gatekeeper | An-Ran", false, "Seaside Fortress Basement", [["Lonely Soul", 33]], [[348, 16000, 20000, [319]]]],
    ["Layabout | Clayton", false, "Seaside Fortress Basement", [["Lonely Soul", 33]], [[349, 14000, 20000, [319]]]],
    ["Million Corpses", false, "Seaside Fortress Basement", [["Crowded Soul", 7]], [[353, 20000, 8000, [339, 341, 428]]]],
    ["Union Gunner", false, "Seaside Fortress Basement", [["Lonely Soul", 33]], [[350, 8000, 5500, [336, 338]]]],
    ["Union Gunner | Elite", false, "Seaside Fortress Basement", [["Lonely Soul", 33]], [[351, 9000, 6500, [336, 338]]]],
    ["Beacon of The End", true, "Distant Land of The End", [["Crowded Soul", 100]], [[319, 150000, 500000, [279]], [321, 150000, 500000, [279]], [436, 150000, 300000, [279]]]],
    ["Eternal Descender", true, "Distant Land of The End", [["Lonely Soul", 33]], [[447, 20000, 10000, [371]]]],
    ["Fly Hospitaller", true, "Distant Land of The End", [["Complex Soul", 100]], [[332, 30000, 75000, [235]]]],
    ["Huntress of Seeds | Cinnabar Red", true, "Distant Land of The End", [["Complex Soul", 100]], [[288, 25000, 60000, [276]]]],
    ["Narora | The White Crow", true, "Distant Land of The End", [["Humanity", 10]], [[360, 47500, 92500, [382]]]],
    ["Perfect Absorption", true, "Distant Land of The End", [], [[418, 25000, 60000, [382]]]],
    ["Smoldering Petal | Fang Yu", true, "Distant Land of The End", [], [[415, 28500, 50000, [290]]]],
    ["The Champion", true, "Distant Land of The End", [["Crowded Soul", 100]], [[365, 40000, 300000, [280]], [366, 40000, 300000, [280]]]],
    ["Union Gunblade | Ji-Chang", true, "Distant Land of The End", [["Lonely Soul", 33]], [[375, 20000, 15000, [278]]]],
    ["Arboress Witch", false, "Distant Land of The End", [["Echoing Orchid", 20], ["Resonant Vial", 20], ["Humanity", 10]], [[333, 12500, 7500, [275, 276]], [334, 12500, 7500, [275, 276, 278]]]],
    ["Association Peacekeeper", false, "Distant Land of The End", [["Echoing Orchid", 20], ["Resonant Vial", 20], ["Humanity", 10]], [[335, 4000, 5000, [276, 278]]]],
    ["Core Box", false, "Distant Land of The End", [], [[320, 15000, 0, [279]]]],
    ["Electric Blade", false, "Distant Land of The End", [["Crowded Soul", 100]], [[317, 999999, 0, [279]]]],
    ["Fallen Rust Golem", false, "Distant Land of The End", [], [[325, 12500, 15000, [276]]]],
    ["Fly Swarm", false, "Distant Land of The End", [], [[338, 3333, 0, [235]]]],
    ["Frontier Tyrant", false, "Distant Land of The End", [["Nightglow Chunk", 100], ["Complex Soul", 20], ["Crowded Soul", 7]], [[384, 35000, 10000, [278]]]],
    ["Radix Descendant", false, "Distant Land of The End", [["Iron Fragments", 33], ["Incendiary Vial", 20]], [[336, 12000, 5000, [278]]]],
    ["Wandering Clay Angel", false, "Distant Land of The End", [["Iron Fragments", 33], ["Incendiary Vial", 20]], [[337, 5000, 7500, [276, 278]]]],
    ["\uFF1F\uFF1F\uFF1F\uFF1F", false, "Distant Land of The End", [], [[435, 999999, 0, [279]]]],
    ["Dream of Nightly Butterflies | Dolores", true, "Sea of Stars", [], [[282, 30000, 60000, [264]]]],
    ["Mayfly and Nightly Butterfly", true, "Sea of Stars", [], [[291, 30000, 60000, [264]]]],
    ["Maniac Doll", false, "Invasions and special fights", [], [[259, 50000, 0, []]]],
    ["Dream of Gluttony | Victorique", true, "Other", [], [[281, 15000, 30000, [231]]]],
    ["Goddess of Maggots", true, "Other", [["Complex Soul", 100]], [[426, 22500, 20000, [368]]]],
    ["\u25A0\u25A0\u25A0\u25A0 from August 31", true, "Other", [["Complex Soul", 100]], [[424, 10000, 25000, [368]], [425, 5000, 25000, [368]]]],
    ["Gluttonous Chef", false, "Other", [], [[279, 12500, 0, [231]], [280, 12500, 0, [231]], [290, 10000, 0, [231]]]],
  ]

  # Bosses beaten before this script was installed still count as fought:
  # the same records the Boss Tracker uses (switches / self-switches).
  BEATEN = {
    "Drowned Infant" => [[:ss, 64, 23, "B"], [:ss, 64, 23, "C"]],
    "Stained Echo of the Void" => [[:ss, 20, 1, "A"], [:ss, 20, 1, "B"], [:ss, 133, 1, "A"], [:ss, 133, 1, "B"]],
    "Unfaithful Hound" => [[:sw, 32]],
    "Wrapped Agony" => [[:ss, 198, 45, "B"], [:ss, 198, 45, "C"]],
    "Clone Number 17" => [[:ss, 247, 43, "B"], [:ss, 247, 43, "C"]],
    "Centipedal Cyst" => [[:sw, 64], [:ss, 143, 301, "A"], [:ss, 435, 29, "A"]],
    "Descended Nightdew Angel" => [[:sw, 65]],
    "Fog-Crazed Demon" => [[:sw, 91]],
    "Mobile Execution Device" => [[:ss, 115, 28, "B"], [:ss, 211, 257, "B"], [:ss, 243, 37, "B"], [:ss, 313, 95, "B"], [:ss, 327, 19, "B"], [:ss, 327, 19, "D"]],
    "Neck Lover" => [[:ss, 99, 21, "B"], [:ss, 99, 21, "C"]],
    "Night Owl" => [[:ss, 158, 51, "B"], [:ss, 158, 51, "C"]],
    "Polluted Asteroid" => [[:ss, 100, 34, "B"], [:ss, 100, 34, "D"], [:ss, 100, 29, "B"], [:ss, 100, 29, "D"]],
    "Shadow of the Stars' Mana" => [[:sw, 66]],
    "Suspicious Woman" => [[:ss, 97, 115, "B"], [:ss, 97, 115, "D"], [:ss, 299, 26, "B"], [:ss, 299, 26, "D"]],
    "Union Marksman" => [[:ss, 9, 114, "B"], [:ss, 9, 114, "C"], [:ss, 107, 81, "B"], [:ss, 107, 81, "C"], [:ss, 212, 23, "B"], [:ss, 212, 23, "C"]],
    "Bloodcursed One" => [[:ss, 34, 85, "B"], [:ss, 34, 85, "C"], [:ss, 303, 45, "B"], [:ss, 303, 45, "C"]],
    "Corpse Collector" => [[:sw, 119]],
    "Naive Tree of the Forest" => [[:sw, 343]],
    "Obsessed Doctor" => [[:ss, 89, 281, "B"], [:ss, 350, 93, "B"]],
    "Purity and Addiction" => [[:ss, 72, 117, "B"], [:ss, 72, 117, "D"]],
    "Champion's Faithful | The Black Crow" => [[:ss, 362, 13, "B"], [:sw, 354]],
    "Clone Number 11" => [[:ss, 53, 11, "B"], [:ss, 53, 11, "C"]],
    "Electric Lily | Voltaic Security Officer" => [[:sw, 240], [:ss, 56, 16, "A"], [:ss, 56, 33, "A"]],
    "Escapee" => [[:ss, 19, 35, "B"], [:ss, 19, 35, "C"]],
    "Humanoid Collective" => [[:sw, 342]],
    "Neverending Warfare" => [[:ss, 225, 26, "B"], [:ss, 225, 26, "D"]],
    "Ranchmaster" => [[:sw, 201]],
    "Father of Absolution" => [[:ss, 196, 30, "B"], [:ss, 199, 124, "B"]],
    "Red-Clad Giant" => [[:sw, 350]],
    "Screwhead" => [[:ss, 313, 254, "B"], [:ss, 313, 254, "C"]],
    "False Dragon of the Depths" => [[:sw, 341]],
    "Expedition Team Member" => [[:ss, 98, 169, "B"], [:ss, 98, 169, "C"], [:ss, 374, 21, "B"], [:ss, 374, 21, "C"]],
    "Nameless One of the Vessel" => [[:ss, 266, 14, "B"], [:ss, 266, 14, "C"], [:ss, 376, 114, "B"], [:ss, 376, 114, "C"]],
    "Phantom of the Great Ocean" => [[:sw, 228]],
    "Raven of the Blade" => [[:ss, 324, 14, "B"], [:ss, 324, 14, "C"]],
    "Young Sculptor" => [[:ss, 10, 21, "B"]],
    "Sludgeface" => [[:ss, 71, 4, "A"]],
    "The Great Alchemist" => [[:sw, 226]],
    "Great Disaster of the Sea" => [[:sw, 109]],
    "Polluted Water Pupa" => [[:ss, 211, 294, "B"], [:ss, 211, 294, "D"]],
    "Sulfur King" => [[:sw, 120]],
    "Lovecalling Beast" => [[:ss, 433, 9, "B"], [:ss, 433, 9, "D"]],
    "Mistress of the Painting" => [[:sw, 202]],
    "Orchid Blood" => [[:ss, 219, 92, "B"], [:ss, 219, 92, "C"]],
    "Peacock Mound" => [[:sw, 203]],
    "Sway Misa" => [[:ss, 216, 66, "B"], [:ss, 216, 66, "C"]],
    "Black Moth and Poison Wasp" => [[:sw, 222]],
    "Coffin of Bitter Resentment" => [[:sw, 262]],
    "Dream of Filthy Cicadas | The Assassin" => [[:sw, 442]],
    "Narora | Lord of Thorns" => [[:sw, 495]],
    "Lunar Keystone MS07-1103" => [[:ss, 248, 26, "B"], [:ss, 248, 26, "C"]],
    "Narora | Merry, the Moonbathed One" => [[:sw, 352]],
    "Dead Man's Avarice" => [[:ss, 229, 66, "B"], [:ss, 229, 66, "C"]],
    "Drowned in a Moonlit Dream" => [[:ss, 148, 49, "B"], [:ss, 148, 49, "C"]],
    "Gunsmoke Swallowtail" => [[:sw, 349]],
    "Incinerator of Flowers | The Red Crow" => [[:ss, 256, 68, "B"], [:ss, 256, 68, "C"]],
    "Devourer of Flowerbeds | Ave Maria" => [[:ss, 364, 51, "B"], [:ss, 364, 51, "D"]],
    "Fortress Colossus" => [[:sw, 264], [:ss, 339, 27, "A"], [:sw, 265], [:ss, 342, 2, "A"]],
    "Guardian of the Meridian" => [[:sw, 266], [:ss, 369, 28, "B"]],
    "Sorceress of the Winter Sea | Qian" => [[:ss, 338, 54, "B"], [:ss, 338, 54, "C"]],
    "The Eternal Ermerlius" => [[:ss, 379, 1, "B"], [:ss, 379, 1, "D"]],
    "Beacon of The End" => [[:sw, 360]],
    "Eternal Descender" => [[:ss, 371, 25, "B"], [:ss, 371, 25, "C"]],
    "Fly Hospitaller" => [[:ss, 235, 2, "B"], [:ss, 235, 2, "D"]],
    "Huntress of Seeds | Cinnabar Red" => [[:ss, 276, 79, "B"], [:ss, 276, 79, "C"]],
    "Narora | The White Crow" => [[:sw, 356]],
    "Perfect Absorption" => [[:ss, 382, 65, "B"], [:ss, 382, 65, "D"]],
    "Smoldering Petal | Fang Yu" => [[:ss, 290, 18, "B"], [:sw, 287]],
    "The Champion" => [[:sw, 357]],
    "Union Gunblade | Ji-Chang" => [[:ss, 278, 184, "B"], [:ss, 278, 184, "C"]],
    "Dream of Nightly Butterflies | Dolores" => [[:ss, 133, 2, "B"], [:sw, 261]],
    "Dream of Gluttony | Victorique" => [[:sw, 440]],
    "\u25A0\u25A0\u25A0\u25A0 from August 31" => [[:sw, 205]],
  }

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name); defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name); end

  # English names for the game's damage types (element IDs), as in Enemy Weakness Display.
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

  WEAK_COLOR   = Color.new(255, 140, 120)
  RESIST_COLOR = Color.new(150, 190, 255)
  IMMUNE_COLOR = Color.new(200, 200, 200)
  ABSORB_COLOR = Color.new(140, 230, 150)

  def self.pct(rate); "#{(rate * 100).round}%"; end

  # [label, color, [items]] rows for an enemy, read from its own data.
  def self.resist_rows(enemy)
    weak, resist, immune, absorb = [], [], [], []
    ELEMENTS.each do |id, name|
      r = enemy.element_rate(id)
      next if (r - 1.0).abs < 0.001
      if r < 0      then absorb << "#{name} #{pct(-r)}"
      elsif r == 0  then immune << name
      elsif r < 1.0 then resist << "#{name} #{pct(r)}"
      else               weak   << "#{name} #{pct(r)}"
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
      if r <= 0     then s_immune << name
      elsif r < 1.0 then s_resist << "#{name} #{pct(r)}"
      else               s_weak   << "#{name} #{pct(r)}"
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

  #--------------------------------------------------------------------------
  # * What you've fought, kept in the save: enemy id => [seen, defeated]
  #--------------------------------------------------------------------------
  def self.book
    return {} unless $game_system
    $game_system.instance_variable_get(:@bestiary) || $game_system.instance_variable_set(:@bestiary, {})
  end

  def self.see(id)
    return unless id && id > 0
    book[id] ||= [true, 0]
  end

  def self.defeat(id)
    see(id)
    book[id][1] += 1
  end

  def self.beaten_before?(e)
    recs = BEATEN[e[0]]
    recs && recs.any? { |r| r[0] == :sw ? $game_switches[r[1]] : $game_self_switches[[r[1], r[2], r[3]]] }
  end

  def self.seen?(e);   e[4].any? { |v| book[v[0]] } || !!beaten_before?(e); end
  def self.kills(e);   e[4].inject(0) { |s, v| s + (book[v[0]] ? book[v[0]][1] : 0) }; end

  def self.room_text(m)
    r = ROOMS[m]
    r ? "#{r[0]} (#{r[1]})" : nil
  end

  def self.open
    SceneManager.call(Scene_Bestiary)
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
# Recording: who appeared, who changed form, who was defeated
#==============================================================================
class Game_Troop < Game_Unit
  alias bestiary_setup setup
  def setup(troop_id)
    bestiary_setup(troop_id)
    members.each { |e| Bestiary.see(e.enemy_id) unless e.hidden? } rescue nil
  end
end

class Game_Enemy < Game_Battler
  alias bestiary_transform transform
  def transform(enemy_id)
    Bestiary.see(@enemy_id) rescue nil
    bestiary_transform(enemy_id)
    Bestiary.see(@enemy_id) rescue nil
  end

  alias bestiary_appear appear
  def appear
    bestiary_appear
    Bestiary.see(@enemy_id) rescue nil
  end
end

module BattleManager
  class << self
    alias bestiary_battle_end battle_end
    def battle_end(result)
      begin
        $game_troop.members.each do |e|
          next if e.hidden?
          e.dead? ? Bestiary.defeat(e.enemy_id) : Bestiary.see(e.enemy_id)
        end
      rescue
      end
      bestiary_battle_end(result)
    end
  end
end

#==============================================================================
# ** The book
#==============================================================================
class Scene_Bestiary < Scene_TrackerBase
  include ModFastScene
  PIC_H = 140   # height kept for the enemy's picture (7 lines)

  def title; "Bestiary"; end
  def tabs; ["Bosses", "Enemies"]; end
  def hint; "Up/Down choose   Left/Right bosses or enemies   Q/W scroll   Esc close"; end

  def summary
    all = Bestiary::ENEMIES
    b = all.select { |e| e[1] }
    "Fought #{all.count { |e| Bestiary.seen?(e) }} of #{all.size}  ·  Bosses #{b.count { |e| Bestiary.seen?(e) }} of #{b.size}"
  end

  def rows
    show_all = Bestiary.opt(:SHOW_UNSEEN)
    out = []
    reg = nil
    Bestiary::ENEMIES.each do |e|
      next unless e[1] == (@tab == 0)
      seen = Bestiary.seen?(e)
      next unless seen || show_all
      (out << [e[2], :head]; reg = e[2]) if e[2] != reg
      out << [e[0], nil, seen ? nil : ModTrackerUI::GRAY, e]
    end
    out << ["Nothing fought yet.", nil, ModTrackerUI::GRAY, nil] if out.empty?
    out
  end

  def detail(r)
    e = r[3]
    return [] unless e
    (@pages ||= {})[e[0]] ||= build_detail(e)
  end

  def build_detail(e)
    name, boss, region, drops, vars = e
    seen = Bestiary.seen?(e)
    l = []
    (PIC_H / Window_TrackerText::LH).times { l << [0, nil, ""] }
    l << [0, :head, name]
    unless seen
      l << [0, nil, "Not fought yet.", ModTrackerUI::GRAY]
    end
    v = vars[0]
    hps = vars.map { |x| x[1] }.uniq
    souls = vars.map { |x| x[2] }.uniq
    l << [0, nil, "#{boss ? 'Boss' : 'Enemy'} · HP #{hps.size > 1 ? "#{num(hps.min)}–#{num(hps.max)}" : num(hps[0])} · Souls #{souls.size > 1 ? "#{num(souls.min)}–#{num(souls.max)}" : num(souls[0])}"]
    k = Bestiary.kills(e)
    l << [0, nil, k > 0 ? "Defeated #{k} time#{k == 1 ? '' : 's'}" : (seen ? "Not defeated yet (or beaten before this script was installed)" : ""), ModTrackerUI::GRAY] if seen
    rr = resist_rows_for(v[0])
    if rr
      l << [0, nil, ""]
      l << [0, :head, "Weaknesses and resistances"]
      l << [1, nil, "Nothing special: everything does normal damage."] if rr.empty?
      rr.each { |label, color, items| l << [1, nil, "#{label}: #{items.join(', ')}", color] }
      l << [1, nil, "(Other versions of this enemy can differ.)", ModTrackerUI::GRAY] if vars.size > 1 && hps.size > 1
    end
    l << [0, nil, ""]
    l << [0, :head, "Drops"]
    if drops.empty?
      l << [1, nil, "Nothing besides souls.", ModTrackerUI::GRAY]
    else
      drops.each { |n, c| l << [1, nil, "#{n}  (#{c >= 100 ? 'always' : "#{c}%"})"] }
    end
    l << [0, nil, ""]
    rooms = vars.flat_map { |x| x[3] }.uniq.map { |m| Bestiary.room_text(m) }.compact
    l << [0, :head, "Where it's fought"]
    if rooms.empty?
      l << [1, nil, "Only in invasions or special scenes.", ModTrackerUI::GRAY]
    else
      rooms.first(10).each { |t| l << [1, nil, t] }
      l << [1, nil, "...and #{rooms.size - 10} more rooms", ModTrackerUI::GRAY] if rooms.size > 10
    end
    if vars.size > 1 && hps.size > 1
      l << [0, nil, ""]
      l << [0, :head, "Versions"]
      vars.each { |id, hp, s, rs| l << [1, nil, "HP #{num(hp)}: #{rs.map { |m| Bestiary::ROOMS[m] && Bestiary::ROOMS[m][0] }.compact.uniq.first(3).join(', ')}"] }
    end
    l
  end

  def num(n); n.to_s.reverse.scan(/\d{1,3}/).join(",").reverse; end

  # Read from a stand-in enemy once per enemy while the book is open.
  def resist_rows_for(id)
    @resist ||= {}
    return @resist[id] if @resist.key?(id)
    @resist[id] = (Bestiary.resist_rows(Game_Enemy.new(0, id)) rescue nil)
  end

  # The enemy's battle picture at the top of the page, drawn again whenever
  # the page is redrawn (it scrolls with the text).
  def fast_windows_ready
    @text.on_refresh = proc { r = @list.current_row; draw_picture(r[3]) if r && r[3] }
  end

  def draw_picture(e)
    v = e[4][0]
    en = $data_enemies[v[0]]
    return unless en && !en.battler_name.to_s.empty?
    bmp = Cache.battler(en.battler_name, en.battler_hue) rescue nil
    return unless bmp && bmp.width > 0
    box_w = @text.contents_width
    s = [[PIC_H.to_f / bmp.height, box_w.to_f / bmp.width].min, 1.0].min
    w = (bmp.width * s).round
    h = (bmp.height * s).round
    dest = Rect.new((box_w - w) / 2, (PIC_H - h) / 2 - @text.top * Window_TrackerText::LH, w, h)
    return if dest.y + h <= 0
    opacity = Bestiary.seen?(e) ? 255 : 60
    @text.contents.stretch_blt(dest, bmp, bmp.rect, opacity)
  end
end

class << Input
  alias bestiary_input_update update
  def update
    bestiary_input_update
    Bestiary.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias bestiary_update update
  def update
    bestiary_update
    bestiary_check_open
  end

  def bestiary_check_open
    return unless Bestiary.requested?
    return if scene_changing?
    Bestiary.clear_request
    return if $game_map.interpreter.running? || $game_message.busy?
    Sound.play_ok
    Bestiary.open
  end
end
