#==============================================================================
# ** Ending Tracker                            Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Shows which ending you can choose right now (Day, Dusk or Night) and
#    what each one still needs, read straight from the switches and
#    variables the game itself checks (common event 250 grants the
#    routes).
#
#      Day    Fang Yu found, Miriam's Humanity, Primordial Humanity,
#             Primordial Abyss, the meridians destroyed, Soul Sludge 100+
#      Dusk   Fang Yu never found, 60+ boss wins, Smoldering Petal |
#             Fang Yu defeated, Soul Sludge 200+
#      Night  the default: open whenever Dusk isn't
#
#    Day and Dusk shut each other out: whichever is granted first stays.
#
#  CONTROLS
#    Open with Shift+F7 on the map, or from the Mod Menu. Up/Down scroll,
#    Esc/Enter close.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

#==============================================================================
# ** Shared pieces for the Ending Tracker and Fang Yu Tracker
#    (pasted into both scripts so each works on its own)
#==============================================================================
unless defined?(Window_StoryTracker)
  #--------------------------------------------------------------------------
  # Full-screen read-only page. Lines are [indent, mark, text, color]:
  #   mark  true = ● done, false = ○ not yet, :head = heading, nil = plain
  #--------------------------------------------------------------------------
  class Window_StoryTracker < Window_Selectable
    DONE  = Color.new(140, 220, 140)
    LH    = 20

    def initialize(lines)
      @lines = lines
      super(0, 0, Graphics.width, Graphics.height)
      refresh
      activate
    end

    def line_height; LH; end
    def item_max; @lines.size; end
    def item_height; LH; end
    def contents_height; [item_max * LH, height - standard_padding * 2].max; end

    def refresh
      create_contents
      contents.font.size = 16
      @lines.each_with_index { |l, i| draw_line(l, i * LH) }
    end

    def draw_line(l, y)
      indent, mark, text, color = l
      x = indent * 18
      contents.font.size = 16
      case mark
      when :head
        contents.font.size = 18
        change_color(system_color)
        draw_text(x, y, contents.width - x, LH, text)
        return
      when true
        change_color(DONE)
        draw_text(x, y, 20, LH, "●")
        x += 20
      when false
        change_color(normal_color)
        draw_text(x, y, 20, LH, "○")
        x += 20
      end
      change_color(color || (mark == true ? DONE : normal_color))
      draw_text(x, y, contents.width - x, LH, text)
      change_color(normal_color)
    end

    # scroll a line at a time, no cursor
    def update_cursor; cursor_rect.empty; end
    def process_cursor_move
      return unless active
      self.oy = [[oy + (Input.repeat?(:DOWN) ? LH : 0) - (Input.repeat?(:UP) ? LH : 0), 0].max,
                 [contents_height - (height - standard_padding * 2), 0].max].min
    end
    def process_handling
      return unless open? && active
      call_handler(:cancel) if Input.trigger?(:B) || Input.trigger?(:C)
    end
  end

  class Scene_StoryTracker < Scene_MenuBase
    def self.lines_proc=(p); @lines_proc = p; end
    def self.lines_proc; @lines_proc; end
    def start
      super
      @window = Window_StoryTracker.new(self.class.lines_proc.call)
      @window.set_handler(:cancel, method(:return_scene))
    end
  end

  #--------------------------------------------------------------------------
  # Shift+key hotkey helper (only while the game window is focused)
  #--------------------------------------------------------------------------
  module StoryTrackerKeys
    GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
    GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
    GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

    def self.shift_combo?(vk)
      return false unless vk
      down = (GetAsyncKeyState.call(vk) & 0x8000) != 0 && (GetAsyncKeyState.call(0x10) & 0x8000) != 0
      down && (GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND)
    end
  end
end

#==============================================================================
# ** EndingTracker
#==============================================================================
module EndingTracker
  #============================================================================
  # SETTINGS
  #============================================================================

  OPEN_KEY = 0x76  # opens with Shift + this key; 0x76 = F7, nil = no hotkey

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # The game's own records (from common event 250, which grants the routes)
  DAY_PERMIT, DUSK_PERMIT, NIGHT_PERMIT = 938, 939, 940
  DAY_SEEN,   DUSK_SEEN,   NIGHT_SEEN   = 819, 820, 821
  BEACON_DONE    = 360   # Beacon of The End, final phase
  MERIDIAN_DONE  = 477   # meridians destroyed (Inverted Room "Dark Room")
  DUSK_FANG_DEAD = 287   # Smoldering Petal | Fang Yu defeated
  FANG_PROGRESS  = 121   # Fang Yu's questline progress
  SOUL_SLUDGE    = 297
  BATTLES_WON    = 318   # +1 for every boss win (bosses, invasions and other big fights, not regular enemies)
  ITEMS = [[306, "Miriam's Humanity", "White Plum Palace"],
           [309, "Primordial Humanity", "Control Room, Lunar Base (after Merry)"],
           [310, "Primordial Abyss", "Ancient Dark Gate Ruins (after Corpse Collector of the Abyss)"]]

  def self.sw(id);  $game_switches[id];          end
  def self.var(id); $game_variables[id].to_i;    end
  def self.item?(id); $game_party.has_item?($data_items[id]); end

  def self.lines
    l = []
    fang = var(FANG_PROGRESS)
    sludge = var(SOUL_SLUDGE)
    won = var(BATTLES_WON)
    day_ok  = ITEMS.all? { |i| item?(i[0]) } && fang >= 1 && sludge >= 100 && sw(MERIDIAN_DONE)
    dusk_ok = won >= 60 && fang < 1 && sw(DUSK_FANG_DEAD) && sludge >= 200

    l << [0, :head, "Ending Tracker"]
    route = sw(DAY_PERMIT) ? "Day" : sw(DUSK_PERMIT) ? "Dusk" : "Night"
    l << [0, nil, "Ending you can choose right now:  #{route}" +
                  (sw(DAY_PERMIT) && sw(NIGHT_PERMIT) ? "  (Night too)" : "")]
    l << [0, nil, "Chosen at the Common Factor, Beneath the Spiral of The End, after the Beacon of The End."]
    l << [1, sw(BEACON_DONE), "Beacon of The End defeated (all three phases)"]
    seen = [["Day", DAY_SEEN], ["Dusk", DUSK_SEEN], ["Night", NIGHT_SEEN]].map { |n, s| "#{n} #{sw(s) ? '●' : '○'}" }
    l << [1, nil, "Endings completed:  " + seen.join("   ")]
    l << [0, nil, ""]

    l << [0, :head, "Day" + (sw(DAY_PERMIT) ? "  — unlocked" : day_ok ? "  — requirements met" : "")]
    l << [1, fang >= 1, "Found Fang Yu (her questline has started)"]
    ITEMS.each { |id, name, where| l << [1, item?(id), "#{name}  (#{where})"] }
    l << [1, sw(MERIDIAN_DONE), "Destroyed the meridians  (Inverted Room \"Dark Room\", Seaside Fortress Basement)"]
    l << [1, sludge >= 100, "Soul Sludge 100 or more  (now #{sludge})"]
    l << [1, nil, "Only possible while Dusk isn't unlocked.", Color.new(170, 170, 170)]
    l << [0, nil, ""]

    l << [0, :head, "Dusk" + (sw(DUSK_PERMIT) ? "  — unlocked" : dusk_ok ? "  — requirements met" : "")]
    l << [1, fang < 1, "Never found Fang Yu" + (fang >= 1 ? "  (you have — Dusk is closed)" : "")]
    l << [1, won >= 60, "60 or more boss wins  (now #{won})"]
    l << [1, sw(DUSK_FANG_DEAD), "Defeated Smoldering Petal | Fang Yu  (Further Down, ■■)"]
    l << [1, sludge >= 200, "Soul Sludge 200 or more  (now #{sludge})"]
    l << [1, nil, "Only possible while Day isn't unlocked.", Color.new(170, 170, 170)]
    l << [0, nil, ""]

    l << [0, :head, "Night" + (sw(NIGHT_PERMIT) ? "  — unlocked" : "")]
    l << [1, !sw(DUSK_PERMIT), "Unlocked whenever Dusk isn't (the default ending)"]
    l << [0, nil, ""]
    l << [0, nil, "Soul Sludge rises when you absorb souls and with every boss win.", Color.new(170, 170, 170)]
    l
  end

  def self.open
    SceneManager.call(Scene_EndingTracker)
  end

  def self.poll_key
    down = StoryTrackerKeys.shift_combo?(OPEN_KEY)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end
  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

class Scene_EndingTracker < Scene_StoryTracker; end
Scene_EndingTracker.lines_proc = lambda { EndingTracker.lines }

class << Input
  alias endingtracker_input_update update
  def update
    endingtracker_input_update
    EndingTracker.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias endingtracker_update update
  def update
    endingtracker_update
    endingtracker_check_open
  end

  def endingtracker_check_open
    return unless EndingTracker.requested?
    return if scene_changing?
    EndingTracker.clear_request
    return if $game_map.interpreter.running? || $game_message.busy?
    Sound.play_ok
    EndingTracker.open
  end
end
