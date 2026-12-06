#==============================================================================
# ** Boss Tracker for Cradle of Nightmare (RPG Maker VX Ace / RGSS3)
#------------------------------------------------------------------------------
#  An in-game checklist of every boss: which ones you've beaten and which are
#  left, grouped by the stages of the progression guide, with where to find
#  each one (room, and the flower basket to start from).
#
#  It reads the game's own records (the "boss defeated" switches and the
#  boss events' self-switches, including the state they end up in after the
#  boss fades away), so bosses you beat before installing this are already
#  ticked.
#
#  A few bosses respawn like normal enemies (Father of Absolution, most
#  Mobile Execution Devices), and the game keeps no record of beating them.
#  For those, this script remembers each win itself from now on (saved
#  with your game). Wins from before you installed it can't be known.
#
#  Open it with Shift+F3 on the map, or from the Mod Menu.
#  In the list:  Up/Down scroll,  Q/W page,  Shift = hide/show beaten bosses,
#                Esc/X = close.
#
#  Install: insert a new slot ABOVE "Main".
#==============================================================================

module BossTracker
  # Hotkey: Shift + this key (Windows virtual-key code). 0x72 = F3.
  # (Plain F3 is the Item Giver.) Set to nil for no hotkey.
  OPEN_KEY = 0x72

  DONE_MARK = "●"
  TODO_MARK = "○"
  DONE_COLOR = Color.new(140, 220, 140)

  # [section, boss, room, nearest flower basket, records]
  # A record is [:sw, switch_id] or [:ss, map_id, event_id, "A".."D"];
  # a boss counts as beaten when any of its records is on.
  BOSSES = [
    ["Stage 1", "Stained Echo of the Void", "Ashen Ballroom", "Ashen Ballroom", [[:ss, 20, 1, "A"], [:ss, 20, 1, "B"], [:ss, 133, 1, "A"], [:ss, 133, 1, "B"]]],
    ["Stage 1", "Neck Lover", "Big Public Bathroom", "Tainted Street", [[:ss, 99, 21, "B"], [:ss, 99, 21, "C"]]],
    ["Stage 1", "Drowned Infant", "Room No. 1", "Tainted Street", [[:ss, 64, 23, "B"], [:ss, 64, 23, "C"]]],
    ["Stage 1", "Night Owl", "Staircase", "Lower District", [[:ss, 158, 51, "B"], [:ss, 158, 51, "C"]]],
    ["Stage 1", "Wrapped Agony", "Your Treasured Seaside", "Ashen Ballroom", [[:ss, 198, 45, "B"], [:ss, 198, 45, "C"]]],
    ["Stage 1", "Centipedal Cyst", "Tainted Street", "Tainted Street", [[:sw, 64], [:ss, 143, 301, "A"], [:ss, 435, 29, "A"]]],
    ["Stage 1", "Polluted Asteroid", "Side Room", "Tainted Street", [[:ss, 100, 34, "B"], [:ss, 100, 34, "D"], [:ss, 100, 29, "B"], [:ss, 100, 29, "D"]]],
    ["Stage 1", "Suspicious Woman", "Small Hideout", "Research Lab", [[:ss, 97, 115, "B"], [:ss, 97, 115, "D"], [:ss, 299, 26, "B"], [:ss, 299, 26, "D"]]],
    ["Stage 1", "Unfaithful Hound", "Upper Hallway", "Tainted Street", [[:sw, 32]]],
    ["Stage 1", "Clone Number 17", "Cold Room B2", "Incubation Grounds", [[:ss, 247, 43, "B"], [:ss, 247, 43, "C"]]],
    ["Stage 1", "Union Marksman", "Run-Down Apartment", "Tainted Street", [[:ss, 9, 114, "B"], [:ss, 9, 114, "C"], [:ss, 107, 81, "B"], [:ss, 107, 81, "C"], [:ss, 212, 23, "B"], [:ss, 212, 23, "C"]]],
    ["Stage 2", "Bloodcursed One", "Grand Cemetery of Coffins", "Cemetery of Coffins", [[:ss, 34, 85, "B"], [:ss, 34, 85, "C"], [:ss, 303, 45, "B"], [:ss, 303, 45, "C"]]],
    ["Stage 2", "Obsessed Doctor", "Foot of the Mountain", "Village Outskirts", [[:ss, 89, 281, "B"], [:ss, 350, 93, "B"]]],
    ["Stage 2", "Descended Nightdew Angel", "Terrace of the Fallen Moon", "Lunar Base", [[:sw, 65]]],
    ["Stage 2", "Corpse Collector", "Antechamber of the Abyss", "Suburban Cemetery", [[:sw, 119]]],
    ["Stage 2", "Fog-Crazed Demon", "Shallow Pond", "Far Street", [[:sw, 91]]],
    ["Stage 3", "Father of Absolution", "Corridor", "Execution Grounds", [[:ss, 196, 30, "B"], [:ss, 199, 124, "B"]]],
    ["Stage 3", "Ranchmaster", "Dim-Light Pasture", "Research Lab", [[:sw, 201]]],
    ["Stage 3", "Screwhead", "Town Center", "Eerie Street", [[:ss, 313, 254, "B"], [:ss, 313, 254, "C"]]],
    ["Stage 3", "Escapee", "Interior Walkway F1", "Incubation Grounds", [[:ss, 19, 35, "B"], [:ss, 19, 35, "C"]]],
    ["Stage 3", "Clone Number 11", "Interchange", "Research Lab", [[:ss, 53, 11, "B"], [:ss, 53, 11, "C"]]],
    ["Stage 3", "Red-Clad Giant", "Premier's Chamber", "Execution Grounds", [[:sw, 350]]],
    ["Stage 3", "False Dragon of the Depths", "Den of the Rats", "Riverside of the Lost", [[:sw, 341]]],
    ["Stage 4", "Young Sculptor", "Warehouse", "Nightglow Mines", [[:ss, 10, 21, "B"]]],
    ["Stage 4", "Nameless One of the Vessel", "Vessel of an Old God", "Lingering Phantoms", [[:ss, 266, 14, "B"], [:ss, 266, 14, "C"], [:ss, 376, 114, "B"], [:ss, 376, 114, "C"]]],
    ["Stage 4", "Sludgeface", "Sulfur Pool of Corpses", "Sulfur Pool of Corpses", [[:ss, 71, 4, "A"]]],
    ["Stage 4", "Expedition Team Member", "Delicate Arboress", "Deep Sea", [[:ss, 98, 169, "B"], [:ss, 98, 169, "C"], [:ss, 374, 21, "B"], [:ss, 374, 21, "C"]]],
    ["Stage 4", "The Great Alchemist", "Transit Corridor", "Old City's Park", [[:sw, 226]]],
    ["Stage 4", "Naive Tree of the Forest", "Garden of Wondrous Herbs", "Mountainside Village", [[:sw, 343]]],
    ["Stage 5", "Polluted Water Pupa", "Coastal Vista", "Seaside Fortress", [[:ss, 211, 294, "B"], [:ss, 211, 294, "D"]]],
    ["Stage 5", "Orchid Blood", "Swarm of Flies", "Painted World", [[:ss, 219, 92, "B"], [:ss, 219, 92, "C"]]],
    ["Stage 5", "Humanoid Collective", "Mainframe", "Research Lab", [[:sw, 342]]],
    ["Stage 5", "Lovecalling Beast", "Dyeworks", "Town Square", [[:ss, 433, 9, "B"], [:ss, 433, 9, "D"]]],
    ["Stage 5", "Electric Lily | Voltaic Security Officer", "Underground Train Station", "Train Station", [[:sw, 240], [:ss, 56, 16, "A"], [:ss, 56, 33, "A"]]],
    ["Stage 5", "Great Disaster of the Sea", "Roaring Seaside", "Roaring Seaside", [[:sw, 109]]],
    ["Stage 5", "Purity and Addiction", "Sands of Buried Souls", "Mountainside Village", [[:ss, 72, 117, "B"], [:ss, 72, 117, "D"]]],
    ["Stage 5", "Sway Misa", "Painted World", "Silent Graveyard", [[:ss, 216, 66, "B"], [:ss, 216, 66, "C"]]],
    ["Stage 5", "Mistress of the Painting", "Lake of Dyes", "Town Square", [[:sw, 202]]],
    ["Stage 5", "Sulfur King", "Coastal Vista", "Seaside Fortress", [[:sw, 120]]],
    ["Stage 5", "Shadow of the Stars' Mana", "Terrace of the Fallen Moon", "Lunar Base", [[:sw, 66]]],
    ["Stage 5", "Neverending Warfare", "Dark Gate", "Research Lab", [[:ss, 225, 26, "B"], [:ss, 225, 26, "D"]]],
    ["Stage 5", "Peacock Mound", "Silent Graveyard", "Silent Graveyard", [[:sw, 203]]],
    ["Stage 6", "Incinerator of Flowers | The Red Crow", "New Tianyan Science Museum", "Vanished Ruins", [[:ss, 256, 68, "B"], [:ss, 256, 68, "C"]]],
    ["Stage 6", "Coffin of Bitter Resentment", "Hell of Black Moths", "Hell of Black Moths", [[:sw, 262]]],
    ["Stage 6", "Lunar Keystone MS07-1103", "Central Hall", "Lunar Base", [[:ss, 248, 26, "B"], [:ss, 248, 26, "C"]]],
    ["Stage 6", "Champion's Faithful | The Black Crow", "Third Train", "Train Station", [[:ss, 362, 13, "B"], [:sw, 354]]],
    ["Stage 6", "Dream of Filthy Cicadas | The Assassin", "Control Room", "Hell of Black Moths", [[:sw, 442]]],
    ["Stage 6", "Dead Man's Avarice", "Vanishing Ruins", "Old City's Park", [[:ss, 229, 66, "B"], [:ss, 229, 66, "C"]]],
    ["Stage 6", "Drowned in a Moonlit Dream", "Lunar Observatory", "Train Station", [[:ss, 148, 49, "B"], [:ss, 148, 49, "C"]]],
    ["Stage 6", "Narora | Lord of Thorns", "Edge of The End", "Old City's Park", [[:sw, 495]]],
    ["Stage 6", "Raven of the Blade", "Damp Ruins", "The Abyss", [[:ss, 324, 14, "B"], [:ss, 324, 14, "C"]]],
    ["Stage 6", "Gunsmoke Swallowtail", "Gunpowder-Covered Street", "Hell of Black Moths", [[:sw, 349]]],
    ["Stage 6", "Black Moth and Poison Wasp", "Artificial Human Testing Grounds", "Point of Miracles", [[:sw, 222]]],
    ["Stage 6", "Narora | Merry, the Moonbathed One", "Control Room", "Sea of Stars", [[:sw, 352]]],
    ["Stage 6", "Phantom of the Great Ocean", "Silent Ground of Faint Light", "Lingering Phantoms", [[:sw, 228]]],
    ["Stage 6", "Corpse Collector of the Abyss", "Ancient Dark Gate Ruins", "The Abyss", [[:sw, 227]]],
    ["Stage 7", "Fortress Colossus", "Security Station", "Seaside Fortress", [[:sw, 264], [:ss, 339, 27, "A"], [:sw, 265], [:ss, 342, 2, "A"]]],
    ["Stage 7", "Devourer of Flowerbeds | Ave Maria", "Realm of Dark Thoughts", "Seaside Fortress", [[:ss, 364, 51, "B"], [:ss, 364, 51, "D"]]],
    ["Stage 7", "Sorceress of the Winter Sea | Qian", "Sunken Floor", "Seaside Fortress", [[:ss, 338, 54, "B"], [:ss, 338, 54, "C"]]],
    ["Stage 7", "Guardian of the Meridian", "Distant Device", "Gray Passage", [[:sw, 266], [:ss, 369, 28, "B"]]],
    ["Stage 7", "The Eternal Ermerlius", "Blood-Soaked Extrusion Furnace", "Seaside Fortress", [[:ss, 379, 1, "B"], [:ss, 379, 1, "D"]]],
    ["Finale", "Union Gunblade | Ji-Chang", "Sunken Layer", "Further Down", [[:ss, 278, 184, "B"], [:ss, 278, 184, "C"]]],
    ["Finale", "Eternal Descender", "Dream of Eternal Descent", "Further Down", [[:ss, 371, 25, "B"], [:ss, 371, 25, "C"]]],
    ["Finale", "Huntress of Seeds | Cinnabar Red", "Ruins of The End", "Further Down", [[:ss, 276, 79, "B"], [:ss, 276, 79, "C"]]],
    ["Finale", "Perfect Absorption", "Flowing Corpses", "Further Down", [[:ss, 382, 65, "B"], [:ss, 382, 65, "D"]]],
    ["Finale", "Smoldering Petal | Fang Yu", "Further Down, ■■", "Further Down", [[:ss, 290, 18, "B"], [:sw, 287]]],
    ["Finale", "Fly Hospitaller", "The End", "The End", [[:ss, 235, 2, "B"], [:ss, 235, 2, "D"]]],
    ["Finale", "Dream of Nightly Butterflies | Dolores", "Sea of Stars", "Sea of Stars", [[:ss, 133, 2, "B"], [:sw, 261]]],
    ["Finale", "The Champion", "Underground Eternal Night", "Last Lament", [[:sw, 357]]],
    ["Finale", "Narora | The White Crow", "Flowing Corpses", "Further Down", [[:sw, 356]]],
    ["Finale", "Beacon of The End", "Beneath the Spiral of The End", "Last Lament", [[:sw, 360]]],
    ["Optional", "Mobile Execution Device", "Roams several areas", "", [[:ss, 115, 28, "B"], [:ss, 211, 257, "B"], [:ss, 243, 37, "B"], [:ss, 313, 95, "B"], [:ss, 327, 19, "B"], [:ss, 327, 19, "D"]]],
    ["Optional", "Dream of Gluttony | Victorique", "Locked Room", "", [[:sw, 440]]],
    ["Optional", "■■■■ from August 31", "Your Past, Your Comfort", "", [[:sw, 205]]],
  ]

  def self.beaten?(records)
    records.any? do |r|
      if r[0] == :sw
        $game_switches[r[1]]
      else
        $game_self_switches[[r[1], r[2], r[3]]] || wins.include?([r[1], r[2]])
      end
    end
  end

  #--------------------------------------------------------------------------
  # * Wins this script saw itself: [map ID, event ID] of boss events you
  #   beat. Kept in the save file. Needed for bosses that respawn, whose
  #   events reset after the fight.
  #--------------------------------------------------------------------------
  def self.wins
    $game_system && $game_system.respond_to?(:bosstracker_wins) ? $game_system.bosstracker_wins : []
  end

  # Every boss event the list knows about.
  def self.boss_events
    @boss_events ||= BOSSES.flat_map { |b| b[4].select { |r| r[0] == :ss }.map { |r| [r[1], r[2]] } }.uniq
  end

  def self.battle_source=(v); @battle_source = v; end

  def self.on_victory
    src = @battle_source
    @battle_source = nil
    wins << src if src && boss_events.include?(src) && !wins.include?(src)
  end

  def self.sections
    BOSSES.map { |b| b[0] }.uniq
  end

  def self.open
    SceneManager.call(Scene_BossTracker)
  end

  #--------------------------------------------------------------------------
  # * Hotkey: Shift + OPEN_KEY (only while the game window is focused)
  #--------------------------------------------------------------------------
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

  def self.poll_key
    return unless OPEN_KEY
    down = (GetAsyncKeyState.call(OPEN_KEY) & 0x8000) != 0 &&
           (GetAsyncKeyState.call(0x10) & 0x8000) != 0          # Shift held
    down &&= (GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND)
    @requested = true if down && !@was_down
    @was_down = down
  end

  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

class << Input
  alias bosstracker_input_update update
  def update
    bosstracker_input_update
    BossTracker.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias bosstracker_update update
  def update
    bosstracker_update
    bosstracker_check_open
  end

  def bosstracker_check_open
    return unless BossTracker.requested?
    return if scene_changing?
    if $game_map.interpreter.running? || $game_message.busy?
      BossTracker.clear_request      # not during cutscenes / events
      return
    end
    return if $game_player.moving?
    BossTracker.clear_request
    Sound.play_ok
    BossTracker.open
  end
end

#==============================================================================
# ** Window_BossTrackerHeader
#==============================================================================
class Window_BossTrackerHeader < Window_Base
  def initialize
    super(0, 0, Graphics.width, fitting_height(1))
  end

  def set(main_done, main_total, opt_done, opt_total, hiding)
    contents.clear
    change_color(system_color)
    draw_text(0, 0, 160, line_height, "Boss Tracker")
    change_color(normal_color)
    draw_text(130, 0, 260, line_height,
              "#{main_done} / #{main_total} beaten  (optional #{opt_done}/#{opt_total})")
    change_color(normal_color, false)
    contents.font.size = 16
    draw_text(0, 0, contents.width, line_height,
              hiding ? "Shift: show all" : "Shift: hide beaten", 2)
    contents.font.size = Font.default_size
    change_color(normal_color)
  end
end

#==============================================================================
# ** Window_BossTrackerList
#==============================================================================
class Window_BossTrackerList < Window_Selectable
  def initialize(y)
    super(0, y, Graphics.width, Graphics.height - y)
    @hide_done = false
    refresh
    select(0)
    activate
  end

  attr_reader :hide_done

  def toggle_hide
    @hide_done = !@hide_done
    refresh
    select(0)
  end

  def item_max
    @rows ? @rows.size : 0
  end

  def make_rows
    @rows = []
    BossTracker.sections.each do |sec|
      list = BossTracker::BOSSES.select { |b| b[0] == sec }
      done = list.count { |b| BossTracker.beaten?(b[4]) }
      shown = @hide_done ? list.reject { |b| BossTracker.beaten?(b[4]) } : list
      next if shown.empty? && @hide_done
      @rows << [:head, sec, done, list.size]
      shown.each { |b| @rows << [:boss, b] }
    end
  end

  def refresh
    make_rows
    create_contents
    draw_all_items
  end

  def draw_item(index)
    row = @rows[index]
    rect = item_rect_for_text(index)
    contents.font.size = 18
    if row[0] == :head
      change_color(system_color)
      draw_text(rect.x, rect.y, rect.width, line_height, row[1])
      change_color(normal_color, false)
      draw_text(rect.x, rect.y, rect.width, line_height, "#{row[2]} / #{row[3]}", 2)
    else
      b = row[1]
      done = BossTracker.beaten?(b[4])
      change_color(done ? BossTracker::DONE_COLOR : normal_color)
      draw_text(rect.x + 8, rect.y, 24, line_height,
                done ? BossTracker::DONE_MARK : BossTracker::TODO_MARK)
      draw_text(rect.x + 32, rect.y, 268, line_height, b[1])
      change_color(normal_color, false)
      contents.font.size = 15
      where = b[3].empty? ? b[2] : "#{b[2]}  (#{b[3]})"
      draw_text(rect.x + 300, rect.y, rect.width - 300, line_height, where, 2)
    end
    change_color(normal_color)
    contents.font.size = Font.default_size
  end

  def process_handling
    super
    return unless open? && active
    if Input.trigger?(:A)
      Sound.play_cursor
      toggle_hide
      call_handler(:hide)
    end
  end
end

#==============================================================================
# ** Scene_BossTracker
#==============================================================================
class Scene_BossTracker < Scene_MenuBase
  def start
    super
    @header = Window_BossTrackerHeader.new
    @list = Window_BossTrackerList.new(@header.height)
    @list.set_handler(:cancel, method(:return_scene))
    @list.set_handler(:ok,     method(:on_ok))
    @list.set_handler(:hide,   method(:refresh_header))
    refresh_header
  end

  def on_ok
    @list.activate
  end

  def refresh_header
    main = BossTracker::BOSSES.reject { |b| b[0] == "Optional" }
    opt  = BossTracker::BOSSES.select { |b| b[0] == "Optional" }
    @header.set(main.count { |b| BossTracker.beaten?(b[4]) }, main.size,
                opt.count { |b| BossTracker.beaten?(b[4]) }, opt.size,
                @list.hide_done)
  end
end

class Game_System
  def bosstracker_wins
    @bosstracker_wins ||= []
  end
end

class Game_Interpreter
  alias bosstracker_command_301 command_301
  def command_301
    BossTracker.battle_source = [@map_id, @event_id] unless $game_party.in_battle
    bosstracker_command_301
  end
end

module BattleManager
  class << self
    alias bosstracker_process_victory process_victory
    def process_victory
      BossTracker.on_victory rescue nil
      bosstracker_process_victory
    end
    alias bosstracker_process_abort process_abort
    def process_abort
      BossTracker.battle_source = nil
      bosstracker_process_abort
    end
    alias bosstracker_process_defeat process_defeat
    def process_defeat
      BossTracker.battle_source = nil
      bosstracker_process_defeat
    end
  end
end
