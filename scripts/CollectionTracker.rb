#==============================================================================
# ** Collection Tracker                        Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    A checklist of weapons, catalysts, armor sets, clothing,
#    accessories, off-hand items, spells and key items: which ones you
#    have, and where to get the ones you're missing (chests, pickups,
#    people, bosses, shops and enemy drops, with the room and area).
#
#  HOW IT KNOWS
#    "Have" means it's in your bag or equipped right now (any upgrade
#    level counts for weapons). A spell counts once you've learned it.
#    The "where to get it" notes were worked out from the game's own
#    events, shops and enemy drop tables.
#
#  CONTROLS
#    Open it with I on the map, or from the Mod Menu.
#      Up/Down     choose          Left/Right  change tab
#      Q/W         scroll details  Esc/X       close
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
# ** CollectionTracker
#==============================================================================
module CollectionTracker
  #============================================================================
  # SETTINGS
  #============================================================================
  OPEN_KEY  = 0x49   # key that opens it (Windows key code); 0x49 = I, nil = no hotkey
  HIDE_OWNED = false # true = only list what you're still missing
  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name); defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name); end

  # Where everything comes from, worked out from the game's own events, shops
  # and enemy drop tables. Developer test chests aren't counted.
  # [name, [weapon ids, every upgrade level], where to get it]
  WEAPONS = [
    ["Scythe", [6, 7, 8, 9, 10, 11], "Chest in Warm Room (Eerie Street); Find in Hidden Passage (Suburban Cemetery & Outer Village)"],
    ["Dagger", [13, 14, 15, 16, 17, 18], "Story event in Room No. 3 (Ashen Ballroom & Home)"],
    ["Club", [27, 28, 29, 30, 31, 32], "Chest in Tainted Street (Empty Street)"],
    ["Longsword", [34, 35, 36, 37, 38, 39], "Pick up in Cemetery of Coffins; Sold by a merchant in Phantoms of Her Tavern (Suburban Cemetery & Outer Village); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    ["Handaxe", [41, 42, 43, 44, 45, 46], "Pick up in Fallen Starscape (Empty Street); Sold by a merchant in Phantoms of Her Tavern (Suburban Cemetery & Outer Village); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    ["Spear", [48, 49, 50, 51, 52, 53], "Chest in Small Hut (Suburban Cemetery & Outer Village); Sold by a merchant in Phantoms of Her Tavern (Suburban Cemetery & Outer Village); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home); Dropped by Village Hunter (1 in 20)"],
    ["Bow", [55, 56, 57, 58, 59, 60, 186], "Chest in Remote Mountain Village (Suburban Cemetery & Outer Village); Chest in Mountainside Village (Suburban Cemetery & Outer Village); Sold by a merchant in Phantoms of Her Tavern (Suburban Cemetery & Outer Village); Dropped by Village Hunter (1 in 20)"],
    ["Rapier", [94, 95, 96, 97, 98, 99], "Chest in Painted World (Gallery)"],
    ["Harpoon", [101, 102, 103, 104, 105, 106], "Pick up in City of Unending Rain"],
    ["Old Harpoon", [108], "Pick up in Cave of R'lyeh (Nightglow Mines); Sold by a merchant in Fisherman's House (City of Unending Rain); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    ["Push Daggers", [144, 145, 146, 147, 148, 149], "Pick up in Fissure's Abode (Empty Street)"],
    ["Chainsaw", [157, 158, 159, 160], "Beat a special enemy in Town Center (Eerie Street); Find in Hidden Passage (Suburban Cemetery & Outer Village)"],
    ["Crescent Scar", [162, 163, 164, 165], "Beat a special enemy in Lunar Observatory (Vanishing Ruins); Find in Hidden Passage (Suburban Cemetery & Outer Village); Pick up in Atrium (Lunar Base)"],
    ["Shocklight", [177, 178, 179, 180], "Chest in Underground Research Lab (Abandoned Facility); Find in Hidden Passage (Suburban Cemetery & Outer Village)"],
    ["Combat Greaves", [187, 188, 189, 190, 191, 192], "Chest in Data Monitoring Room (Lunar Base)"],
    ["Sky's Reach", [205], "Chest in Absorption Device (Gallery)"],
    ["Sulfide Torch", [206], "Pick up in Cemetery of Coffins"],
    ["Fishbelly Sword", [207], "Pick up in Stagnant Street (Empty Street)"],
    ["Nightglow Chisel", [208], "Chest in Nightglow Mines"],
    ["Ritual Dagger", [209], "Chest in House (Empty Street)"],
    ["Tactical Dagger", [210], "Dropped by Musket Fiend (1 in 20)"],
    ["Karambit", [211], "Pick up in Fissure's Abode (Empty Street)"],
    ["Occult Dagger", [212], "Chest in Mall Basement (Eerie Street)"],
    ["Bone-Cutting Knife", [213], "Chest in Realm of Tents (Cemetery of Coffins)"],
    ["Fang of Terror", [214], "Story event in Mass Disposal Area (Eerie Street)"],
    ["Whetstone Knife", [215], "Pick up in Rubble Pile (Vanishing Ruins)"],
    ["Recurve Knife", [216], "Chest in Floor of Beasts (Nightglow Mines)"],
    ["Butcher Knife", [218, 219, 220, 221, 222, 223], "Chest in Mass Disposal Area (Eerie Street)"],
    ["Chemical Flask", [225, 226, 227, 228, 229, 230], "Pick up in Sewer (Sulfur Pool of Corpses); Pick up in Sulfur Pool of Corpses"],
    ["Chain Whip", [233, 234, 235, 236, 237, 238], "Pick up in Ecological Zone (Sulfur Pool of Corpses)"],
    ["Parrying Dagger", [240, 242, 243], "Chest in Stairwell (Empty Street)"],
    ["Blackthorn Branch", [247, 248, 249, 250, 251, 252], "Beat Stained Echo of the Void"],
    ["Buddha's Fists", [254, 255, 256, 257], "Chest in Sunken Layer (Distant Land of The End)"],
    ["Steel Hengdao", [258, 259, 260, 261, 262, 263], "Chest in Sulfur Pool of Corpses; Dropped by Blackcloak Soldier (1 in 15)"],
    ["Composite Crossbow", [265, 266, 267, 268, 269, 270], "Pick up in Ambush Room (Vanishing Ruins)"],
    ["Boning Knife", [272, 273, 274, 275, 276, 277], "Win the fight in Slaughter Ground (Vanishing Ruins)"],
    ["Gun Axe", [285, 286, 287, 288], "Pick up in Incubation Room (Lunar Base)"],
    ["Sickle Sword", [306, 307, 308, 309], "Chest in Lumberyard (Gallery)"],
    ["Fetal Lament", [315, 316, 317, 318, 319, 320], "Pick up in Vessel of an Old God (Nightglow Mines)"],
    ["8th Umbilical Cord", [322, 323, 324, 325], "Pick up in Cave of R'lyeh (Nightglow Mines)"],
    ["Dual Daggers", [330, 331, 332, 333, 334, 335], "Chest in Floor of Bone-Bound Insects (Nightglow Mines)"],
    ["Paddock Boots", [351, 352, 353, 354, 355, 356], "Chest in Comms Station (Hell of Black Moths)"],
    ["Twofold Judgment", [377, 378, 379, 380], "Dropped by Security Team Captain (1 in 10)"],
    ["Lycoris Miserabilis", [392, 393, 394, 395], "Given by someone in Flowering Coast (Coastal Vista)"],
    ["Black Moth", [398, 399, 400, 401], "Pick up in Memory Complete (Distant Land of The End)"],
    ["Poison Wasp", [402, 403, 404, 405], "Pick up in Memory Complete (Distant Land of The End)"],
    ["Broken Ritual Sword", [414], "Given by someone in Seaside Fortress Basement"],
    ["Red Miasma", [440], "Point of Miracles (Hell of Black Moths)"],
    ["Ringed Protection Staff", [443], "Beat Fortress Colossus"],
    ["Waterstream Sword", [445], "Pick up in Fisherman's House (City of Unending Rain)"],
    ["Phantasmic Edge", [446], "Chest in Atrium (Lunar Base)"],
    ["Hawk-Striker Glove", [447], "Win the fight in Craggy Path (Suburban Cemetery & Outer Village)"],
    ["Holy Flower Staff", [448], "Pick up in Hidden Delivery Tunnel (Hell of Black Moths)"],
    ["Occult Prism", [449], "Pick up in Comms Station (Hell of Black Moths)"],
    ["Defector's Pity", [452, 453, 454, 455], "Chest in Sunken Floor (Seaside Fortress Basement); Chest in Piled Corpses Floor (Seaside Fortress Basement); Pick up in Memory Complete (Distant Land of The End)"],
    ["Hook Hammer", [461, 462, 463, 464, 465, 466], "Chest in Cemetery of Coffins"],
    ["Zhanmadao", [476, 477, 478, 479, 480, 481], "Chest in Chaos of the Human Heart (Gallery)"],
    ["Escort's Sword", [483, 484, 485, 486], "Chest in Fractured Corridor (Hell of Black Moths)"],
  ]
  CATALYSTS = [
    ["Staff", [20, 21, 22, 23, 24, 25], "Chest in Flowers Bloom Here (Empty Street)"],
    ["Arterial Staff", [71, 72, 73, 74, 75, 76], "Pick up in Swarm of Flies (Gallery)"],
    ["S.A.U Staff", [121, 122, 123, 124, 125, 126], "Win the fight in City of Unending Rain"],
    ["Obsessed Soulstone", [130], "Pick up in Run-Down Apartment (Empty Street)"],
    ["Unyielding Soulstone", [131], "Pick up in The End (Distant Land of The End)"],
    ["Darkened Soulstone", [132], "Pick up in Shrouding Fog (Empty Street)"],
    ["Bloodshot Soulstone", [133], "Pick up in Grand Cemetery of Coffins (Cemetery of Coffins)"],
    ["Sunset Soulstone", [134], "Pick up in Reservoir (City of Unending Rain)"],
    ["Bonded Soulstone", [135], "Pick up in Corridor (Eerie Street)"],
    ["Wailing Soulstone", [136], "Pick up in Checkpoint (Hell of Black Moths)"],
    ["Noisy Soulstone", [137], "Pick up in White Plum Palace (Gallery)"],
    ["Devoted Soulstone", [138], "Pick up in Origin of Ruination (Vanishing Ruins)"],
    ["Frenzied Soulstone", [139], "Pick up in Secret Basement (Empty Street)"],
    ["Transparent Soulstone", [140], "Pick up in Misty Cobalt Light (Cobalt Cityscape)"],
    ["Feculent Soulstone", [141], "Pick up in Circuit Breaker Room (Sulfur Pool of Corpses)"],
    ["Eternal Soulstone", [142], "Pick up in Secret Garden Sanctum (Eerie Street)"],
    ["Arboress Branch", [200, 201, 202, 203], "Chest in Flower-Filled Residence (Empty Street)"],
    ["Spikelet White Bird", [456, 457, 458, 459], "Beat a special enemy in Further Down, ■■ (Distant Land of The End)"],
  ]
  # [set name, [[armor id, where to get it], ...]]
  ARMOR_SETS = [
    ["Sports", [[191, "Sold by a merchant in Adult Shop (Eerie Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"], [192, "Sold by a merchant in Adult Shop (Eerie Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"]]],
    ["Explorer", [[207, "Pick up in Train Station (Empty Street)"], [208, "Pick up in Train Station (Empty Street)"], [209, "Pick up in Train Station (Empty Street)"]]],
    ["Witch", [[211, "Chest in Flowers Bloom Here (Empty Street)"], [212, "Chest in Flowers Bloom Here (Empty Street)"], [213, "Chest in Flowers Bloom Here (Empty Street)"]]],
    ["Tortured", [[219, "Chest in Mass Disposal Area (Eerie Street)"], [220, "Chest in Mass Disposal Area (Eerie Street)"], [221, "Chest in Mass Disposal Area (Eerie Street)"]]],
    ["Black", [[223, "Chest in Painted World (Gallery)"], [224, "Chest in Painted World (Gallery)"], [226, "Chest in Painted World (Gallery)"]]],
    ["Hunter", [[227, "Chest in Remote Mountain Village (Suburban Cemetery & Outer Village); Chest in Mountainside Village (Suburban Cemetery & Outer Village)"], [228, "Chest in Remote Mountain Village (Suburban Cemetery & Outer Village); Chest in Mountainside Village (Suburban Cemetery & Outer Village)"], [229, "Chest in Remote Mountain Village (Suburban Cemetery & Outer Village); Chest in Mountainside Village (Suburban Cemetery & Outer Village)"]]],
    ["Blackcloak", [[231, "Pick up in Battlegrounds (Vanishing Ruins)"], [232, "Pick up in Battlegrounds (Vanishing Ruins)"], [233, "Pick up in Battlegrounds (Vanishing Ruins)"]]],
    ["Lunar Bride", [[235, "Chest in Data Monitoring Room (Lunar Base)"], [236, "Chest in Data Monitoring Room (Lunar Base)"], [237, "Chest in Data Monitoring Room (Lunar Base)"]]],
    ["Maid", [[239, "Chest in Conference Room (Lunar Base)"], [240, "Chest in Conference Room (Lunar Base)"], [241, "Chest in Conference Room (Lunar Base)"]]],
    ["Maniac", [[246, "Search a body in Run-Down Apartment (Empty Street)"], [247, "Search a body in Run-Down Apartment (Empty Street)"], [248, "Search a body in Run-Down Apartment (Empty Street)"]]],
    ["Bladed", [[250, "Beat a special enemy in Comms Station (Hell of Black Moths)"], [251, "Beat a special enemy in Comms Station (Hell of Black Moths)"], [252, "Beat a special enemy in Comms Station (Hell of Black Moths)"]]],
    ["Musketeer", [[258, "Given by someone in Edge of The End (Hell of Black Moths)"], [259, "Given by someone in Edge of The End (Hell of Black Moths)"], [260, "Given by someone in Edge of The End (Hell of Black Moths)"]]],
    ["Darkened", [[262, "Point of Miracles (Hell of Black Moths)"], [263, "Point of Miracles (Hell of Black Moths)"], [264, "Point of Miracles (Hell of Black Moths)"]]],
    ["Silk Raven", [[266, "Search a body in Cemetery of Coffins"], [267, "Search a body in Cemetery of Coffins"], [268, "Search a body in Cemetery of Coffins"]]],
    ["Ghastly", [[270, "Beat a special enemy in Riverside of the Lost"], [271, "Beat a special enemy in Riverside of the Lost"], [272, "Beat a special enemy in Riverside of the Lost"]]],
    ["Biker", [[274, "Chest in Tainted Street (Empty Street)"], [275, "Chest in Tainted Street (Empty Street)"], [276, "Chest in Tainted Street (Empty Street)"]]],
    ["Burglar", [[278, "Story event in Room No. 3 (Ashen Ballroom & Home)"], [279, "Story event in Room No. 3 (Ashen Ballroom & Home)"], [280, "Story event in Room No. 3 (Ashen Ballroom & Home)"]]],
    ["Nightglow", [[282, "Story event in Nightglow Mines"], [283, "Story event in Nightglow Mines"], [284, "Story event in Nightglow Mines"]]],
    ["Researcher", [[286, "Chest in Interior Walkway F1 (Abandoned Facility)"], [287, "Chest in Interior Walkway F1 (Abandoned Facility)"], [288, "Chest in Interior Walkway F1 (Abandoned Facility)"]]],
    ["Bladedancer", [[290, "Chest in House (Empty Street)"], [291, "Chest in House (Empty Street)"], [292, "Chest in House (Empty Street)"]]],
    ["Military", [[294, "Chest in Decrepit Atmosphere (Ashen Ballroom & Home); Chest in Riverside of the Lost; Story event in Circuit Breaker Room (Sulfur Pool of Corpses)"], [295, "Chest in Decrepit Atmosphere (Ashen Ballroom & Home); Chest in Riverside of the Lost; Story event in Circuit Breaker Room (Sulfur Pool of Corpses)"], [296, "Chest in Decrepit Atmosphere (Ashen Ballroom & Home); Chest in Riverside of the Lost; Story event in Circuit Breaker Room (Sulfur Pool of Corpses)"]]],
    ["Fisherman", [[298, "Pick up in City of Unending Rain"], [299, "Pick up in City of Unending Rain"], [300, "Pick up in City of Unending Rain"]]],
    ["Alchemist", [[302, "Pick up in Sewer (Sulfur Pool of Corpses); Pick up in Sulfur Pool of Corpses"], [303, "Pick up in Sewer (Sulfur Pool of Corpses); Pick up in Sulfur Pool of Corpses"], [304, "Pick up in Sewer (Sulfur Pool of Corpses); Pick up in Sulfur Pool of Corpses"]]],
    ["Idol", [[306, "Chest in Mall Basement (Eerie Street)"], [307, "Chest in Mall Basement (Eerie Street)"], [308, "Chest in Mall Basement (Eerie Street)"]]],
    ["Chanter", [[310, "Chest in Outsiders' Cemetery (Suburban Cemetery & Outer Village)"], [311, "Chest in Outsiders' Cemetery (Suburban Cemetery & Outer Village)"], [312, "Chest in Outsiders' Cemetery (Suburban Cemetery & Outer Village)"]]],
    ["Warrior", [[314, "Chest in Sunken Layer (Distant Land of The End)"], [315, "Chest in Sunken Layer (Distant Land of The End)"], [316, "Chest in Sunken Layer (Distant Land of The End)"]]],
    ["Flesh", [[317, "Pick up in Malpositioned Organ (Nightglow Mines)"], [318, "Pick up in Delicate Arboress (Nightglow Mines)"], [319, "Pick up in Malpositioned Organ (Nightglow Mines)"]]],
    ["Afterbirth", [[321, "Pick up in Vessel of an Old God (Nightglow Mines)"], [322, "Pick up in Vessel of an Old God (Nightglow Mines)"], [323, "Pick up in Vessel of an Old God (Nightglow Mines)"]]],
    ["Seasmoke", [[325, "Pick up in Cave of R'lyeh (Nightglow Mines)"], [326, "Pick up in Cave of R'lyeh (Nightglow Mines)"], [327, "Pick up in Cave of R'lyeh (Nightglow Mines)"]]],
    ["Saintess", [[329, "Pick up in Hidden Delivery Tunnel (Hell of Black Moths)"], [330, "Pick up in Hidden Delivery Tunnel (Hell of Black Moths)"], [331, "Pick up in Hidden Delivery Tunnel (Hell of Black Moths)"]]],
  ]
  HEAD = [
    [184, "Chest in Underground Train Station (Abandoned Facility)"],
    [186, "Dropped by Shedded Shell (1 in 10)"],
    [187, "Win the fight in Small Mortuary (Cemetery of Coffins)"],
    [188, "Chest in Damp Ruins (Nightglow Mines)"],
    [194, "Dropped by Corpse Reviver (1 in 10); Dropped by Union Medic (1 in 10)"],
    [196, "Chest in Whirlpool of Blood (Hell of Black Moths)"],
    [198, "Given by someone in Decrepit Atmosphere (Ashen Ballroom & Home); Sold by a merchant in Adult Shop (Eerie Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [199, "Chest in Underground Residential Area (Empty Street)"],
    [215, "Story event in Third Train (Abandoned Facility)"],
  ]
  BODY = [
    [137, "Chest in Flower Shop (Empty Street)"],
    [177, "Chest in Shrouding Fog (Empty Street)"],
    [185, "Beat a special enemy in Underground Residential Area (Empty Street); Beat a special enemy in Coastal Vista; Beat a special enemy in Roaring Seaside (City of Unending Rain)"],
    [190, "Pick up in Holding Cell (Abandoned Facility)"],
    [204, "Pick up in Washroom (Empty Street)"],
    [205, "Chest in Room No. 4 (Ashen Ballroom & Home)"],
  ]
  GLOVES = [
    [138, "Chest in Flower Shop (Empty Street)"],
    [178, "Beat a special enemy in Fungal Cave (Suburban Cemetery & Outer Village)"],
  ]
  OUTERWEAR = [
    [202, "Beat a special enemy in Memory Complete (Distant Land of The End); Find in Distant Thoughts (Prologue)"],
    [418, "Beat a special enemy in Memory Complete (Distant Land of The End); Chest in Small Cemetery (Suburban Cemetery & Outer Village); Chest in Collapsing Consultation Room (Vanishing Ruins)"],
    [419, "Beat a special enemy in Memory Complete (Distant Land of The End); Chest in Cold Room B2 (Basement)"],
    [420, "Beat a special enemy in Memory Complete (Distant Land of The End); Chest in Storage Room (Ashen Ballroom & Home)"],
    [421, "Beat a special enemy in Memory Complete (Distant Land of The End); Given by someone in Beneath the Spiral of The End (Distant Land of The End); Chest in Memory Complete (Distant Land of The End)"],
    [422, "Beat a special enemy in Memory Complete (Distant Land of The End); Chest in ■■ (Cobalt Cityscape)"],
    [444, "Beat a special enemy in Memory Complete (Distant Land of The End); Chest in River Horizon (Eerie Street)"],
    [445, "Beat a special enemy in Memory Complete (Distant Land of The End); Pick up in Point of Miracles (Hell of Black Moths)"],
    [447, "Chest in Flowing Corpses (Distant Land of The End)"],
  ]
  ACCESSORIES = [
    [1, "Pick up in Corpse Storage (Eerie Street)"],
    [2, "Beat a special enemy in Delicate Arboress (Nightglow Mines)"],
    [5, "Find in Distant Thoughts (Prologue); Sold by a merchant in Commercial Storage Area (Empty Street); Sold by a merchant in Adult Shop (Eerie Street)"],
    [6, "Pick up in Bathroom (Ashen Ballroom & Home)"],
    [7, "Chest in Run-Down Apartment (Empty Street)"],
    [8, "Pick up in Massive Waterfall (City of Unending Rain)"],
    [9, "Pick up in Riverside of the Lost; Pick up in The End (Distant Land of The End)"],
    [10, "Chest in Massive Waterfall (City of Unending Rain)"],
    [11, "Pick up in Test Subject Mortuary (Suburban Cemetery & Outer Village)"],
    [12, "Win the fight in Sewer (Empty Street)"],
    [13, "Pick up in Sulfur Pool of Corpses"],
    [14, "Chest in Your Treasured Seaside (Ashen Ballroom & Home)"],
    [15, "Chest in Mountainside Village (Suburban Cemetery & Outer Village)"],
    [18, "Given by someone in Underground Corridor (Eerie Street)"],
    [19, "Chest in Grand Assembly Stairway (Empty Street)"],
    [20, "Chest in Underground Corridor (Eerie Street)"],
    [21, "Chest in Cemetery of Coffins"],
    [22, "Beat Sludgeface"],
    [24, "Pick up in Secret Passage (Empty Street)"],
    [25, "Chest in Suburban Cemetery (Suburban Cemetery & Outer Village); Pick up in Volatiles Storage Area (Abandoned Facility)"],
    [26, "Pick up in Circuit Breaker Room (Sulfur Pool of Corpses)"],
    [28, "Chest in Sewers (Riverside of the Lost)"],
    [29, "Chest in Poisoned Grounds (Suburban Cemetery & Outer Village)"],
    [30, "Chest in Small Hut (Suburban Cemetery & Outer Village)"],
    [32, "Beat a special enemy in Big Public Bathroom (Empty Street)"],
    [33, "Chest in Warehouse (City of Unending Rain)"],
    [38, "Pick up in Embryo Incubation Grounds (Abandoned Facility)"],
    [39, "Pick up in Rubble Pile (Vanishing Ruins)"],
    [40, "Chest in Flower Shop (Empty Street)"],
    [41, "Chest in Far Street (Empty Street); Pick up in Suburban Cemetery (Suburban Cemetery & Outer Village)"],
    [42, "Beat Bloodcursed One"],
    [43, "Chest in Waterway (Suburban Cemetery & Outer Village); Chest in Small Backyard (Suburban Cemetery & Outer Village)"],
    [44, "Sold by a merchant in Hunter's Abode (Suburban Cemetery & Outer Village); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [45, "Beat a special enemy in Room No. 1 (Ashen Ballroom & Home)"],
    [48, "Chest in Town Center (Eerie Street)"],
    [49, "Given by someone in Flowering Coast (Coastal Vista)"],
    [52, "Beat a special enemy in Nightglow Mines; Beat a special enemy in Run-Down Apartment (Empty Street); Beat a special enemy in Absorption Device (Lunar Base)"],
    [55, "Pick up in Room No. 4 (Ashen Ballroom & Home)"],
    [56, "Find in Small Hideout (Empty Street)"],
    [57, "Pick up in Stagnant Street (Empty Street)"],
    [58, "Beat a special enemy in Alleyway (Coastal Vista)"],
    [63, "Beat a special enemy in Staircase (Empty Street)"],
    [67, "Beat a special enemy in Central Hall (Lunar Base)"],
    [103, "Find in Distant Thoughts (Prologue)"],
    [104, "Sold by a merchant in Balcony of Whispers (Ashen Ballroom & Home)"],
    [106, "Sold by a merchant in Balcony of Whispers (Ashen Ballroom & Home)"],
    [107, "Sold by a merchant in Balcony of Whispers (Ashen Ballroom & Home)"],
    [108, "Sold by a merchant in Balcony of Whispers (Ashen Ballroom & Home)"],
    [109, "Sold by a merchant in Balcony of Whispers (Ashen Ballroom & Home)"],
    [110, "Sold by a merchant in Balcony of Whispers (Ashen Ballroom & Home)"],
    [111, "Sold by a merchant in Balcony of Whispers (Ashen Ballroom & Home)"],
    [112, "Pick up in Battlegrounds (Vanishing Ruins)"],
    [113, "Pick up in Whirlpool of Blood (Hell of Black Moths)"],
    [114, "Chest in Outsiders' Cemetery (Suburban Cemetery & Outer Village)"],
    [115, "Chest in Interior Walkway F1 (Abandoned Facility)"],
    [116, "Find in Distant Thoughts (Prologue)"],
    [117, "Chest in Fractured Space in Time (Lunar Base)"],
    [118, "Pick up in Fog of the Deceased (Empty Street)"],
    [120, "Chest in Roaring Seaside (City of Unending Rain)"],
    [122, "Chest in Grand Assembly Stairway (Empty Street)"],
    [124, "Pick up in Ice Room (Abandoned Facility)"],
    [125, "Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village) / Old City's Park"],
    [126, "Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village) / Old City's Park"],
    [127, "Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village) / Old City's Park"],
    [128, "Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village) / Old City's Park"],
    [129, "Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village) / Old City's Park"],
    [131, "Chest in Flowers Bloom Here (Empty Street)"],
    [132, "Chest in Narrow Alleyway (Coastal Vista)"],
    [133, "Pick up in Ruins of The End (Distant Land of The End)"],
    [134, "Sold by a merchant in River Horizon (Eerie Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [135, "Beat a special enemy in Painted World (Gallery)"],
    [139, "Pick up in Sulfur Pool of Corpses; Pick up in Sewer (Sulfur Pool of Corpses)"],
    [145, "Sold by a merchant in Old Corner Store (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [147, "Sold by a merchant in Fly King's Nest (Gallery)"],
    [170, "Chest in Mountainside Village (Suburban Cemetery & Outer Village)"],
    [171, "Beat Clone Number 11"],
    [172, "Beat Obsessed Doctor"],
    [173, "Beat a special enemy in Vanishing Ruins"],
    [174, "Beat Young Sculptor"],
    [180, "Beat Escapee"],
    [181, "Chest in Town Square (Gallery); Chest in Don't Look Down (Gallery)"],
    [182, "Chest in Floor of Beasts (Nightglow Mines)"],
    [336, "Pick up in Tainted Street (Empty Street)"],
    [337, "Pick up in Frozen Blood (Nightglow Mines)"],
    [338, "Beat a special enemy in Further Down, ■■ (Distant Land of The End)"],
    [339, "Beat a special enemy in Cold Room B2 (Basement)"],
    [340, "Beat a special enemy in Sunken Floor (Seaside Fortress Basement)"],
    [341, "Beat Fly Hospitaller"],
    [342, "Pick up in Vanishing Ruins"],
    [343, "Beat a special enemy in Ruins of The End (Distant Land of The End)"],
    [344, "Beat a special enemy in Damp Ruins (Nightglow Mines)"],
    [345, "Beat a special enemy in Realm of Dark Thoughts (Seaside Fortress Basement)"],
    [346, "Beat a special enemy in Swarm of Flies (Gallery)"],
    [350, "Beat a special enemy in New Tianyan Science Museum (Vanishing Ruins)"],
    [352, "Chest in Inspection Room No. 3 (Empty Street)"],
    [378, "Chest in Holding Cell (Abandoned Facility)"],
    [379, "Sold by a merchant in Transport Bay (Abandoned Facility); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [380, "Beat a special enemy in Rusting Garden (Hell of Black Moths)"],
    [381, "Chest in Small Test Site (Abandoned Facility); Chest in Distant End (Distant Land of The End); Chest in Sunken Floor (Seaside Fortress Basement)"],
    [382, "Chest in City of Gray Passages (Cobalt Cityscape)"],
    [383, "Chest in City of Gray Passages (Cobalt Cityscape)"],
    [384, "Beat a special enemy in Coastal Vista"],
    [385, "Chest in Water's Edge (Suburban Cemetery & Outer Village)"],
    [386, "Beat a special enemy in Dream of Eternal Descent (Distant Land of The End)"],
    [387, "Given by someone in Seaside Fortress Basement"],
    [388, "Beat a special enemy in Sands of Buried Souls (Suburban Cemetery & Outer Village)"],
    [389, "Given by someone in ■■ High School | Field (Cobalt Cityscape); Given by someone in ■■ (Cobalt Cityscape)"],
    [390, "Given by someone in ■■ High School | Field (Cobalt Cityscape); Given by someone in ■■ (Cobalt Cityscape)"],
    [391, "Beat a special enemy in Dyeworks (Gallery)"],
    [392, "Search a body in Underground Train Station (Abandoned Facility)"],
    [393, "Beat a special enemy in Dark Gate (Abandoned Facility)"],
    [394, "Beat Electric Lily | Voltaic Security Officer"],
    [395, "Beat Champion's Faithful | The Black Crow"],
    [397, "Chest in Beverage Shop (Empty Street)"],
    [398, "Beat a special enemy in Flowing Corpses (Distant Land of The End)"],
  ]
  OFFHAND = [
    [64, "Pick up in Train Station (Empty Street)"],
    [68, "Pick up in Cold Room B2 (Basement)"],
    [69, "Chest in Shrouding Fog (Empty Street)"],
    [71, "Pick up in Decrepit Atmosphere (Ashen Ballroom & Home)"],
    [72, "Chest in Staff Breakroom (Empty Street)"],
    [73, "Sold by a merchant in River Horizon (Eerie Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [74, "Chest in Cold Moonlit Path (Empty Street)"],
    [75, "Chest in Residential Area (Empty Street)"],
    [76, "Story event in Fisherman's House (City of Unending Rain)"],
    [77, "Pick up in Coastal Vista"],
    [78, "Chest in Flower-Filled Residence (Empty Street)"],
    [79, "Chest in Dust-Covered Flowers (Cemetery of Coffins)"],
    [80, "Pick up in Death of Calmane (Gallery)"],
    [81, "Chest in Warm Room (Eerie Street)"],
    [82, "Win the fight in Deep-Sea City Prototype (Nightglow Mines)"],
    [83, "Chest in Fractured Space in Time (Lunar Base)"],
    [84, "Chest in Unforeseen Underground Sea (Nightglow Mines)"],
    [85, "Chest in Underground Research Lab (Abandoned Facility); Dropped by Musket Fiend-T (1 in 20)"],
    [86, "Pick up in Lobby (Empty Street)"],
    [87, "Sold by a merchant in Staff Breakroom (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [88, "Pick up in Hidden Passage (Suburban Cemetery & Outer Village)"],
    [89, "Chest in Side Room (Empty Street)"],
    [90, "Pick up in Sewer Flowerbed (Riverside of the Lost)"],
    [91, "Story event in Nightglow Mines"],
    [92, "Chest in Nightglow Mines"],
    [93, "Pick up in Embryo Incubation Grounds (Abandoned Facility)"],
    [97, "Chest in Tainted Street (Empty Street)"],
    [98, "Chest in Flowers Bloom Here (Empty Street)"],
    [99, "Chest in Sulfur Pool of Corpses"],
    [136, "Chest in Flower Shop (Empty Street)"],
    [151, "Pick up in Club T.L.A.D (Empty Street)"],
    [153, "Chest in Small Storeroom (Suburban Cemetery & Outer Village); Pick up in Mountainside Village (Suburban Cemetery & Outer Village)"],
    [155, "Chest in Furnace | A-33 (Empty Street)"],
    [157, "Beat a special enemy in Your Treasured Seaside (Ashen Ballroom & Home)"],
    [159, "Dropped by Frontier Security Officer (1 in 15); Dropped by Security Officer (1 in 15)"],
    [160, "Chest in Ruins of The End (Distant Land of The End)"],
    [161, "Chest in Decrepit Atmosphere (Ashen Ballroom & Home)"],
    [164, "Chest in Sunken Layer (Distant Land of The End)"],
    [168, "Chest in Riverside of the Lost"],
    [373, "Sold by a merchant in Old Corner Store (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [374, "Beat Fortress Colossus"],
    [399, "Pick up in Sunken Floor (Seaside Fortress Basement)"],
    [400, "Pick up in Disposal Room (Seaside Fortress Basement)"],
  ]
  # [skill id, book item id, where to get the book]
  SPELLS = [
    [277, 144, "Chest in Run-Down Apartment (Empty Street)"],
    [480, 145, "Pick up in Room No. 2 (Ashen Ballroom & Home)"],
    [481, 146, "Chest in Empty Street; Chest in Tainted Street (Empty Street)"],
    [502, 148, "Given by someone in Sulfur Pool of Corpses"],
    [485, 150, "Sold by a merchant in Cemetery of Coffins; Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village); Sold by a merchant in Old City's Park"],
    [505, 151, "Pick up in Commercial Storage Area (Empty Street)"],
    [279, 152, "Sold by a merchant in Buried Stream of Souls (Cemetery of Coffins); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [490, 153, "Chest in Tainted Street (Empty Street); Chest in Stagnant Street (Empty Street); Sold by a merchant in Nightglow Mines"],
    [281, 154, "Pick up in Darkness-Shrouded Roadway (Nightglow Mines)"],
    [493, 155, "Pick up in Hidden Passage (Suburban Cemetery & Outer Village); Sold by a merchant in Flower-Filled Residence (Empty Street); Sold by a merchant in Adult Shop (Eerie Street)"],
    [500, 157, "Given by someone in Hidden Room (Empty Street); Search a body in Sulfur Pool of Corpses; Search a body in Garden of Wondrous Herbs (Suburban Cemetery & Outer Village)"],
    [494, 158, "Pick up in Sewers (Riverside of the Lost)"],
    [495, 167, "Sold by a merchant in Cemetery of Coffins; Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village); Sold by a merchant in Old City's Park"],
    [503, 168, "Sold by a merchant in Cemetery of Coffins; Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village); Sold by a merchant in Old City's Park"],
    [486, 169, "Sold by a merchant in Cemetery of Coffins; Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village); Sold by a merchant in Old City's Park"],
    [488, 170, "Sold by a merchant in House of Affections (Eerie Street); Sold by a merchant in External Walkway (Lunar Base); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [487, 171, "Sold by a merchant in House of Affections (Eerie Street); Sold by a merchant in External Walkway (Lunar Base); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [497, 172, "Chest in Sewers (Riverside of the Lost)"],
    [479, 183, "Pick up in Memories from a Storm (City of Unending Rain)"],
    [496, 184, "Beat a special enemy in Room No. 1 (Ashen Ballroom & Home)"],
    [507, 256, "Given by someone in Observation Deck (Vanishing Ruins)"],
    [504, 257, "Chest in Flower-Filled Residence (Empty Street)"],
    [484, 259, "Pick up in Crematorium (Eerie Street)"],
    [272, 260, "Beat a special enemy in Stagnant Street (Empty Street); Sold by a merchant in Hidden Room (Empty Street) / Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [273, 261, "Beat a special enemy in Test Subject Mortuary (Suburban Cemetery & Outer Village); Sold by a merchant in Hidden Room (Empty Street) / Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [275, 262, "Chest in Warm Room (Eerie Street); Sold by a merchant in Hidden Room (Empty Street) / Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [506, 264, "Pick up in Coastal Vista"],
    [698, 269, "Sold by a merchant in Buried Stream of Souls (Cemetery of Coffins); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [697, 270, "Sold by a merchant in Buried Stream of Souls (Cemetery of Coffins); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [696, 271, "Sold by a merchant in Buried Stream of Souls (Cemetery of Coffins); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [1251, 273, "Sold by a merchant in Fly King's Nest (Gallery)"],
    [1103, 274, "Sold by a merchant in Transport Bay (Abandoned Facility); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [514, 275, "Beat a special enemy in Edge of The End (Hell of Black Moths)"],
    [1263, 276, "Pick up in Bar | ~COLORS~ (Gallery)"],
    [518, 278, "Sold by a merchant in Cradle of the Depths (Nightglow Mines); Sold by a merchant in Transport Bay (Abandoned Facility); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [532, 279, "Chest in Festering Ooze (Nightglow Mines)"],
    [531, 280, "Pick up in Seaside Fortress (Seaside Fortress Basement)"],
    [1319, 288, "Sold by a merchant in Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [1324, 289, "Sold by a merchant in Hidden Room (Empty Street) / Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [1323, 290, "Sold by a merchant in Hidden Room (Empty Street) / Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [1326, 291, "Sold by a merchant in Hidden Room (Empty Street) / Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [1320, 303, "Pick up in Hell of Black Moths"],
    [1242, 304, "Chest in Painted World (Gallery)"],
    [1246, 305, "Chest in Illusory Hallway (Abandoned Facility)"],
    [1977, 507, "Chest in Embryo Incubation Grounds (Abandoned Facility)"],
    [1975, 508, "Chest in Riverside of the Lost"],
    [1979, 509, "Chest in Craggy Path (Suburban Cemetery & Outer Village)"],
    [1983, 510, "Beat a special enemy in Sunken Layer (Distant Land of The End)"],
    [1984, 511, "Chest in Inverted Grounds (Seaside Fortress Basement)"],
    [1989, 512, "Chest in Doll Shop (Eerie Street)"],
    [1990, 513, "Chest in Realm of Dark Thoughts (Seaside Fortress Basement)"],
    [1992, 514, "Chest in Roaring Seaside (City of Unending Rain)"],
    [1998, 515, "Chest in Warm Room (Eerie Street)"],
    [1997, 516, "Chest in Checkpoint (Sulfur Pool of Corpses)"],
    [1980, 530, "Sold by a merchant in Cradle of the Depths (Nightglow Mines)"],
    [1981, 531, "Sold by a merchant in Cradle of the Depths (Nightglow Mines)"],
    [1020, 532, "Chest in Small Test Site (Abandoned Facility)"],
    [1985, 538, "Sold by a merchant in Old City's Park; Sold by a merchant in Flowering Coast (Coastal Vista); Sold by a merchant in Suburban Cemetery (Suburban Cemetery & Outer Village)"],
    [1986, 539, "Sold by a merchant in Old City's Park; Sold by a merchant in Flowering Coast (Coastal Vista); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [1987, 540, "Sold by a merchant in Flowering Coast (Coastal Vista); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [478, 541, "Beat a special enemy in Damp Ruins (Nightglow Mines)"],
    [1970, 543, "Sold by a merchant in Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
    [1974, 544, "Sold by a merchant in Flower-Filled Residence (Empty Street); Sold by a merchant in Nameless Graves (Ashen Ballroom & Home)"],
  ]
  KEY_ITEMS = [
    [9, "Given by someone in Bygone Boudoir (Ashen Ballroom & Home); Story event in Frozen Depths (Nightglow Mines)"],
    [10, "Given by someone in Bygone Boudoir (Ashen Ballroom & Home)"],
    [11, "Find in Yue's Apartment (Ashen Ballroom & Home)"],
    [15, "Story event in Yue's Apartment (Ashen Ballroom & Home); Story event in Empty Street; Story event in Painted World (Gallery)"],
    [16, "Pick up in Memory Complete (Distant Land of The End)"],
    [17, "Story event in Garbage Pile (Empty Street)"],
    [132, "Sold by a merchant in Ticketing Booth (Eerie Street)"],
    [133, "Chest in Corridor (Eerie Street)"],
    [135, "Pick up in Storage Room (Ashen Ballroom & Home)"],
    [139, "Pick up in Small Clinic (Empty Street)"],
    [140, "Beat a special enemy in Underground Research Lab (Abandoned Facility); Chest in Storage Room No. 1 (Riverside of the Lost)"],
    [142, "Chest in Blocked Stairwell (Ashen Ballroom & Home)"],
    [143, "Chest in Yue's Apartment (Ashen Ballroom & Home)"],
    [147, "Beat a special enemy in Sewers (Riverside of the Lost)"],
    [165, "Chest in Underground Research Lab (Abandoned Facility); Chest in Mainframe (Abandoned Facility); Chest in Dim-Light Pasture (Abandoned Facility)"],
    [166, "Chest in Mainframe (Abandoned Facility); Chest in Control Room (Lunar Base); Chest in Point of Miracles (Hell of Black Moths)"],
    [175, "Chest in Holding Cell (Abandoned Facility)"],
    [177, "Chest in Secret Garden Sanctum (Eerie Street)"],
    [178, "Chest in Stairwell (Empty Street)"],
    [179, "Pick up in Remote Mountain Village (Suburban Cemetery & Outer Village); Pick up in Foot of the Mountain (Suburban Cemetery & Outer Village)"],
    [180, "Pick up in Residential Area (Sulfur Pool of Corpses)"],
    [182, "Chest in Swarm of Flies (Gallery)"],
    [186, "Beat a special enemy in Tainted Street (Empty Street)"],
    [187, "Pick up in Holding Cell (Abandoned Facility)"],
    [221, "Pick up in Mainframe (Abandoned Facility)"],
    [222, "Beat a special enemy in Mass Disposal Area (Eerie Street)"],
    [224, "Pick up in Warehouse (City of Unending Rain)"],
    [225, "Pick up in Hidden Alley (Eerie Street)"],
    [226, "Pick up in Town Center (Eerie Street)"],
    [227, "Pick up in Central Hall (Lunar Base)"],
    [228, "Pick up in Small Mortuary (Cemetery of Coffins)"],
    [229, "Chest in Mountainside Village (Suburban Cemetery & Outer Village)"],
    [230, "Pick up in Hunter's Abode (Suburban Cemetery & Outer Village)"],
    [231, "Pick up in Sideways Escalator (Seaside Fortress Basement)"],
    [232, "Beat Narora | The White Crow"],
    [233, "Pick up in Station Work Area (Empty Street)"],
    [240, "Pick up in Realm of Dark Thoughts (Seaside Fortress Basement)"],
    [241, "Sold by a merchant in Underground Train Station (Abandoned Facility)"],
    [242, "Pick up in Train Station (Empty Street)"],
    [247, "Beat Corpse Collector"],
    [251, "Pick up in Bathroom (Ashen Ballroom & Home)"],
    [252, "Beat a special enemy in Secret Garden (Gallery)"],
    [253, "Given by someone in Mainframe (Eerie Street)"],
    [306, "Given by someone in Beneath the Spiral of The End (Distant Land of The End); Pick up in White Plum Palace (Gallery)"],
    [309, "Given by someone in Beneath the Spiral of The End (Distant Land of The End); Pick up in Control Room (Lunar Base)"],
    [310, "Given by someone in Beneath the Spiral of The End (Distant Land of The End); Find in Ancient Dark Gate Ruins (Nightglow Mines)"],
    [366, "Pick up in Stomach of the Corpse (Nightglow Mines)"],
    [368, "Beat a special enemy in Mainframe (Eerie Street); Beat Narora | Merry, the Moonbathed One; Beat The Champion"],
    [370, "Chest in Luo-Qian's Labotory (Vanishing Ruins); Chest in Checkpoint (Hell of Black Moths)"],
    [371, "Pick up in Tainted Street (Empty Street)"],
    [372, "Pick up in When We're Together (Cobalt Cityscape)"],
    [373, "Pick up in Chaos of the Human Heart (Gallery); Find in Secret Garden (Gallery)"],
    [374, "Pick up in Bygone Boudoir (Ashen Ballroom & Home)"],
    [376, "Pick up in Fragment of Illusory Flowers (Ashen Ballroom & Home)"],
    [408, "Given by someone in Commercial Storage Area (Empty Street)"],
    [409, "Given by someone in Commercial Storage Area (Empty Street)"],
    [410, "Given by someone in Adult Shop (Eerie Street)"],
    [423, "Pick up in Staff Breakroom (Empty Street)"],
    [477, "Pick up in Cobalt Cityscape; Pick up in ■■ High School | Field (Cobalt Cityscape)"],
    [481, "Find in Flowing Corpses (Distant Land of The End)"],
    [482, "Beat a special enemy in Secret Basement (Empty Street)"],
    [488, "Given by someone in House of Affections (Eerie Street)"],
    [489, "Pick up in Realm of Dark Thoughts (Seaside Fortress Basement)"],
    [554, "Chest in Fissure's Abode (Empty Street); Balcony of Whispers (Ashen Ballroom & Home)"],
    [555, "Chest in Shrouding Fog (Empty Street); Balcony of Whispers (Ashen Ballroom & Home)"],
    [556, "Chest in Messy Room (Riverside of the Lost); Balcony of Whispers (Ashen Ballroom & Home)"],
    [557, "Chest in Vanishing Ruins; Balcony of Whispers (Ashen Ballroom & Home)"],
    [558, "Chest in Fisherman's House (City of Unending Rain); Balcony of Whispers (Ashen Ballroom & Home)"],
    [559, "Chest in Sunken Floor (Seaside Fortress Basement); Balcony of Whispers (Ashen Ballroom & Home)"],
    [650, "Pick up in Hallway (Ashen Ballroom & Home)"],
    [651, "Pick up in Side Room (Empty Street)"],
    [652, "Pick up in Secret Passage (Empty Street)"],
    [653, "Pick up in Inspection Room No. 3 (Empty Street)"],
    [654, "Pick up in Cold Moonlit Path (Empty Street)"],
    [655, "Pick up in Shrouding Fog (Empty Street)"],
    [656, "Pick up in Underground Research Lab (Abandoned Facility)"],
    [657, "Pick up in Riverside of the Lost"],
    [658, "Pick up in Ticketing Booth (Eerie Street)"],
    [659, "Pick up in Hidden Stairwell (Eerie Street)"],
    [660, "Pick up in Before Night Falls (Eerie Street)"],
    [661, "Pick up in City of Unending Rain"],
    [662, "Pick up in Ecological Zone (Sulfur Pool of Corpses)"],
    [663, "Pick up in Rubble Pile (Vanishing Ruins)"],
    [664, "Pick up in Slaughter Ground (Vanishing Ruins)"],
    [665, "Pick up in Seaside Fortress (Seaside Fortress Basement)"],
    [666, "Pick up in Cobalt Cityscape"],
    [667, "Pick up in ■■ Street (Cobalt Cityscape)"],
  ]

  TABS = [
    ["Weapons",     :weapons],
    ["Catalysts",   :catalysts],
    ["Armor sets",  :sets],
    ["Head",        :head],
    ["Body",        :body],
    ["Gloves",      :gloves],
    ["Outerwear",   :outerwear],
    ["Accessories", :accessories],
    ["Off-hand",    :offhand],
    ["Spells",      :spells],
    ["Key items",   :keys],
  ]

  def self.has_weapon?(id); $game_party.has_item?($data_weapons[id], true); end
  def self.has_armor?(id);  $game_party.has_item?($data_armors[id], true);  end
  def self.has_item?(id);   $game_party.has_item?($data_items[id]);         end
  def self.knows?(skill)
    a = $game_actors[1]
    a && a.skill_learn?($data_skills[skill])
  end

  # Every entry of a tab as {name, owned, sources, desc, pieces}.
  def self.entries(tab)
    case tab
    when :weapons, :catalysts
      (tab == :weapons ? WEAPONS : CATALYSTS).map do |name, ids, src|
        have = ids.select { |i| has_weapon?(i) }
        w = $data_weapons[ids.first]
        { :name => name, :owned => !have.empty?, :sources => src, :desc => w && w.description,
          :extra => ids.size > 1 ? "Upgrade levels: #{ids.size - 1}. #{have.empty? ? '' : "You have: #{have.map { |i| $data_weapons[i].name }.join(', ')}."}" : nil }
      end
    when :sets
      ARMOR_SETS.map do |name, pieces|
        pcs = pieces.map { |id, src| [$data_armors[id], has_armor?(id), src] }
        { :name => "#{name} set", :owned => pcs.all? { |_, o, _| o }, :count => pcs.count { |_, o, _| o }, :pieces => pcs }
      end
    when :head, :body, :gloves, :outerwear, :accessories, :offhand
      list = { :head => HEAD, :body => BODY, :gloves => GLOVES, :outerwear => OUTERWEAR, :accessories => ACCESSORIES, :offhand => OFFHAND }[tab]
      list.map do |id, src|
        a = $data_armors[id]
        { :name => a.name, :owned => has_armor?(id), :sources => src, :desc => a.description }
      end
    when :spells
      SPELLS.map do |skill, book, src|
        s = $data_skills[skill]
        b = $data_items[book]
        { :name => s.name, :owned => knows?(skill), :sources => src, :desc => s.description,
          :extra => "Learned from the book \"#{b.name}\"#{has_item?(book) ? ' (you have it)' : ''}." }
      end
    when :keys
      KEY_ITEMS.map do |id, src|
        i = $data_items[id]
        { :name => i.name, :owned => has_item?(id), :sources => src, :desc => i.description }
      end
    end
  end

  def self.open
    SceneManager.call(Scene_CollectionTracker)
  end

  def self.poll_key
    down = ModTrackerUI.plain_press?(OPEN_KEY)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end
  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

class Scene_CollectionTracker < Scene_TrackerBase
  def title; "Collection"; end
  def tabs; CollectionTracker::TABS.map(&:first); end
  def hint; "Up/Down choose   Left/Right tab   Q/W scroll details   Esc close"; end

  def tab_sym; CollectionTracker::TABS[@tab][1]; end

  def summary
    e = @entries || CollectionTracker.entries(tab_sym)
    "Have #{e.count { |x| x[:owned] }} of #{e.size}"
  end

  def rows
    @entries = CollectionTracker.entries(tab_sym)
    @entries.reject { |e| e[:owned] && CollectionTracker.opt(:HIDE_OWNED) }.map do |e|
      text = e[:pieces] ? "#{e[:name]} (#{e[:count]}/#{e[:pieces].size})" : e[:name]
      [text, e[:owned], nil, e]
    end
  end

  def reload
    @entries = CollectionTracker.entries(tab_sym)
    super
  end

  def sources(text)
    text.to_s.split("; ").map { |s| [1, nil, "- #{s}"] }
  end

  def clean(desc)
    desc.to_s.gsub(/\\[A-Za-z]+\[\d+\]|\\[{}!.|^]/, "").gsub("\n", " ")
  end

  def detail(r)
    e = r[3]
    l = [[0, :head, e[:name]]]
    if e[:pieces]
      l << [0, nil, "#{e[:count]} of #{e[:pieces].size} pieces"]
      e[:pieces].each do |a, owned, src|
        l << [0, nil, ""]
        l << [0, owned, a.name]
        l.concat(sources(src)) unless owned
      end
      return l
    end
    l << [0, nil, e[:owned] ? "You have it" : "Missing", e[:owned] ? ModTrackerUI::DONE : nil]
    l << [0, nil, e[:extra]] if e[:extra] && !e[:extra].strip.empty?
    l << [0, nil, ""]
    l << [0, :head, "Where to get it"]
    l.concat(sources(e[:sources]))
    if e[:desc] && !e[:desc].strip.empty?
      l << [0, nil, ""]
      l << [0, nil, clean(e[:desc]), ModTrackerUI::GRAY]
    end
    l
  end
end

class << Input
  alias collectiontracker_input_update update
  def update
    collectiontracker_input_update
    CollectionTracker.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias collectiontracker_update update
  def update
    collectiontracker_update
    collectiontracker_check_open
  end

  def collectiontracker_check_open
    return unless CollectionTracker.requested?
    return if scene_changing?
    CollectionTracker.clear_request
    return if $game_map.interpreter.running? || $game_message.busy?
    Sound.play_ok
    CollectionTracker.open
  end
end
