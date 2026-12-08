#==============================================================================
# ** Fang Yu Tracker                           Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Shows where Fang Yu is right now and the next step of her questline,
#    read from the game's own progress variable (【方禹进度】, variable 121) and
#    the boss switches that move her along. It also tells you how to hand
#    her the Reading List (Learn, then Chat) and where to find it.
#
#  CONTROLS
#    Open with Shift+F8 on the map, or from the Mod Menu. Up/Down scroll,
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
# ** FangYuTracker
#==============================================================================
module FangYuTracker
  #============================================================================
  # SETTINGS
  #============================================================================

  OPEN_KEY = 0x77                      # Shift + this key opens it; 0x77 = F8, nil = off
  GRAY     = Color.new(170, 170, 170)  # colour for steps that no longer apply

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  PROGRESS       = 121   # 【方禹进度】 Fang Yu's questline progress
  RED_GIANT      = 350   # Red-Clad Giant defeated (Premier's Chamber)
  STARS_SHADOW   = 66    # Shadow of the Stars' Mana defeated
  MERRY          = 352   # Merry, the Moonbathed One defeated
  DUSK_FANG      = 289   # she became Smoldering Petal (Dusk route)
  DUSK_FANG_DEAD = 287
  READING_LIST   = 222   # item she needs before she'll move on

  # [progress value reached, short title]
  STEPS = [
    [1,  "Find her in the House of Affections"],
    [2,  "Give her the Reading List (Learn, then Chat > Give Reading List)"],
    [3,  "Walk through the Corridor (Execution Grounds)"],
    [4,  "Beat the Red-Clad Giant, then return to the House of Affections"],
    [5,  "Offer gratitude at the Terrace / reach the Lunar Base"],
    [16, "Meet her in the Underground Eternal Night"],
  ]

  def self.sw(id);  $game_switches[id];       end

  def self.has_reading_list?
    $game_party.has_item?($data_items[READING_LIST])
  end

  # Chat only brings up the Reading List right after choosing "Learn"
  # (the game checks the last menu choice you made with her).
  HOW_TO_GIVE = "Talk to her and choose Learn, close the book shop, then talk to her " \
                "again straight away and choose Chat; when she hangs her head, pick " \
                "\"Give Reading List\". (Don't leave the room in between. Chat without " \
                "Learn first is just small talk, and mixing flasks doesn't count.)"

  def self.reading_list_hint
    if has_reading_list?
      "You have the Reading List. " + HOW_TO_GIVE
    else
      "First get the Reading List: search the little boy's corpse in the Mass Disposal Area, " \
      "next to the Execution Grounds flower basket. Then: " + HOW_TO_GIVE
    end
  end

  # A boss that moves her on once she has the Reading List.
  def self.boss_beaten_name
    return "Red-Clad Giant" if sw(RED_GIANT)
    return "Shadow of the Stars' Mana" if sw(STARS_SHADOW)
    nil
  end

  def self.where_and_next(p)
    case
    when sw(DUSK_FANG_DEAD)
      ["Defeated as Smoldering Petal (Dusk route).", "Her questline has ended."]
    when sw(DUSK_FANG)
      ["She has become Smoldering Petal (Dusk route) - Further Down, ■■, Distant Land of The End.",
       "Fight her there (Further Down flower basket)."]
    when p <= 0
      ["Not found yet - hidden in the House of Affections (Eerie Street).",
       "From Eerie Street: Town Center > Landing > Stairwell > look for a hidden wall near " \
       "the bottom > Hidden Stairwell > House of Affections. Finding her unlocks the Small " \
       "Stairwell flower basket. (Never finding her keeps the Dusk ending possible.)"]
    when p == 1
      b = boss_beaten_name
      extra = b ? " You've already beaten the #{b}, but it only counts after she has the " \
                  "list: give it to her, then leave and re-enter the House of Affections." : ""
      ["House of Affections, Eerie Street (Small Stairwell basket).",
       reading_list_hint + extra]
    when p == 2 || p == 3
      b = boss_beaten_name
      where = p == 2 ? "House of Affections, Eerie Street (Small Stairwell basket)." :
                       "She has left the house."
      if b
        [where,
         "You've already beaten the #{b}: just go back into the House of Affections " \
         "(Small Stairwell basket) and it counts."]
      elsif p == 2
        [where,
         "Walk through the Corridor (Execution Grounds basket) - a scene plays. Or go straight " \
         "to the Premier's Chamber: approach the small figure, choose \"Traverse the fear\" " \
         "and defeat the Red-Clad Giant."]
      else
        [where,
         "Premier's Chamber, Eerie Street (Execution Grounds basket): approach the small figure, " \
         "choose \"Traverse the fear\" and defeat the Red-Clad Giant. (Beating Shadow of the " \
         "Stars' Mana also works; then go back into the House of Affections.)"]
      end
    when p == 4
      ["Back in the House of Affections (Small Stairwell basket).",
       "Terrace of the Fallen Moon (Lunar Base basket): offer gratitude to the Moon, which " \
       "starts the Shadow of the Stars' Mana fight - or simply reach the Lunar Base."]
    when p < 16
      if sw(MERRY)
        ["Waiting in the Underground Eternal Night, Distant Land of The End (Last Lament basket).",
         "Talk to her there - she joins you for the finale."]
      else
        ["Break Room, Lunar Base (Lunar Base basket) - later the Underground Eternal Night.",
         "Chat with her in the Break Room if you like, then meet her in the Underground " \
         "Eternal Night (Distant Land of The End) to have her join you."]
      end
    else
      ["With you - she joined for the finale.",
       "Nothing left: her questline is complete. (You can ask her to stay back by talking to her.)"]
    end
  end

  # Word-wrap a long sentence into lines of about `width` pixels.
  def self.wrap(text, width, bitmap)
    out, cur = [], ""
    text.split(" ").each do |w|
      test = cur.empty? ? w : "#{cur} #{w}"
      if bitmap.text_size(test).width > width && !cur.empty?
        out << cur
        cur = w
      else
        cur = test
      end
    end
    out << cur unless cur.empty?
    out
  end

  def self.lines
    p = $game_variables[PROGRESS].to_i
    where, nxt = where_and_next(p)
    b = Bitmap.new(10, 10)
    b.font.size = 16
    width = Graphics.width - 24 - 60
    l = []
    l << [0, :head, "Fang Yu"]
    l << [0, nil, "Questline progress: #{p >= 16 ? 'complete' : "step #{STEPS.count { |v, _| p >= v } } of #{STEPS.size}"}"]
    l << [0, nil, ""]
    l << [0, :head, "Where she is now"]
    wrap(where, width, b).each { |t| l << [1, nil, t] }
    l << [0, nil, ""]
    l << [0, :head, "Next step"]
    wrap(nxt, width, b).each { |t| l << [1, nil, t] }
    l << [0, nil, ""]
    l << [0, :head, "Questline"]
    STEPS.each { |v, title| l << [1, p >= v, title] }
    l << [0, nil, ""]
    l << [0, nil, "Endings: Day needs her questline started; Dusk needs her never found.", GRAY]
    b.dispose
    l
  end

  def self.open
    SceneManager.call(Scene_FangYuTracker)
  end

  def self.poll_key
    down = StoryTrackerKeys.shift_combo?(OPEN_KEY)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end
  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

class Scene_FangYuTracker < Scene_StoryTracker; end
Scene_FangYuTracker.lines_proc = lambda { FangYuTracker.lines }

class << Input
  alias fangyutracker_input_update update
  def update
    fangyutracker_input_update
    FangYuTracker.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias fangyutracker_update update
  def update
    fangyutracker_update
    fangyutracker_check_open
  end

  def fangyutracker_check_open
    return unless FangYuTracker.requested?
    return if scene_changing?
    FangYuTracker.clear_request
    return if $game_map.interpreter.running? || $game_message.busy?
    Sound.play_ok
    FangYuTracker.open
  end
end
