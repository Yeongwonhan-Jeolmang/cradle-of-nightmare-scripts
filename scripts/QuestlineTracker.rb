#==============================================================================
# ** Questline Tracker                         Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    A list of the side questlines (the Charred Skeleton, Raggy Vagrant,
#    Arboress Witch, the three ratmen, Lonely Moongazer, Raven of the
#    Blade, Union Gunblade, Song Ziniao, the white-haired boy, the
#    blue-haired girl, the poet, Luo-Qian and Fang Yu). For each one it
#    shows where they are now, the next step, and a checklist of steps.
#    "People you've met" lists everyone else you can meet, ticked once
#    you've met them.
#
#  HOW IT KNOWS
#    It reads the game's own progress variables and switches for each
#    questline, so progress from before you installed it is shown too.
#
#  CONTROLS
#    Open it with J on the map, or from the Mod Menu.
#      Up/Down  choose          Q/W    scroll the details
#      Esc/X    close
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
# ** QuestlineTracker
#==============================================================================
module QuestlineTracker
  #============================================================================
  # SETTINGS
  #============================================================================
  OPEN_KEY  = 0x4A   # key that opens it (Windows key code); 0x4A = J, nil = no hotkey
  HIDE_DONE = false  # true = leave finished questlines out of the list
  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name); defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name); end

  def self.v(id);  $game_variables[id].to_i;  end
  def self.sw(id); $game_switches[id];        end
  def self.ss(map, ev, ch); $game_self_switches[[map, ev, ch]]; end
  def self.item?(id);  $game_party.has_item?($data_items[id]);         end
  def self.armor?(id); $game_party.has_item?($data_armors[id], true);  end

  # One questline: name, :not_met / :active / :done, where they are, what to
  # do next, and a checklist of [step, done?].
  Quest = Struct.new(:name, :state, :where, :next_step, :steps, :notes)

  def self.quest(name, met, done, where, nxt, steps, notes = [])
    state = done ? :done : (met ? :active : :not_met)
    Quest.new(name, state, where, nxt, steps, notes)
  end

  #--------------------------------------------------------------------------
  # Charred Skeleton, "the teacher" (variable 70)
  #--------------------------------------------------------------------------
  def self.teacher
    p = v(70)
    corpse = sw(119)
    where, nxt =
      if p < 4
        ["Bound in a glowing coffin at the far east end of the Cemetery of Coffins (Cemetery of Coffins basket).",
         "Examine the coffin, then talk to her again and choose \"Can I learn things from you?\". She then trades and teaches spells."]
      elsif p == 4 && !corpse
        ["The coffin in the Cemetery of Coffins.",
         "Beat the Corpse Collector in the Antechamber of the Abyss (Suburban Cemetery basket). Her White Sign is there, so you can summon her."]
      elsif p == 4
        ["Freed: waiting in the Suburban Cemetery.",
         "Go to the Suburban Cemetery (Suburban Cemetery basket) and talk to her."]
      elsif p == 5
        ["Suburban Cemetery.",
         "Go to Old City's Park (Old City's Park basket): she moves there."]
      elsif p == 6
        ["Old City's Park (trades and teaches).",
         "Visit the Flowering Coast (Coastal Vista) and talk to her there. She gives you Cruosatia's Ring."]
      else
        ["Old City's Park (trades and teaches).",
         "Nothing left. Wear Cruosatia's Ring when you meet the Raven of the Blade."]
      end
    steps = [
      ["Ask to learn from her (Cemetery of Coffins)", p >= 4],
      ["Beat the Corpse Collector (her White Sign is there)", corpse],
      ["Meet her in the Suburban Cemetery", p >= 5],
      ["Meet her in Old City's Park", p >= 6],
      ["Meet her at the Flowering Coast (Cruosatia's Ring)", p >= 7],
    ]
    quest("Charred Skeleton (the teacher)", p >= 1 || ss(35, 71, "A"), p >= 7, where, nxt, steps)
  end

  #--------------------------------------------------------------------------
  # Raggy Vagrant, later "Nameless" (variable 72)
  #--------------------------------------------------------------------------
  def self.vagrant
    p = v(72)
    hound = sw(32)
    home = "Decrepit Atmosphere: his room in the apartments (Ashen Ballroom & Home)."
    where, nxt =
      case p
      when 0
        [home, hound ? "Talk to him again." : "Talk to him (twice; he gives you a Baseball Cap). Beat the Unfaithful Hound in the Upper Hallway (Tainted Street basket), then talk to him again."]
      when 1 then [home, "Leave his room through the door, then come back."]
      when 2 then [home, "Talk to him: Chat, \"Do you need help?\", give 2,500 souls."]
      when 3 then [home, "Leave his room once more."]
      when 4 then [home, "Beat the Fog-Crazed Demon at the Shallow Pond (Far Street basket). His White Sign is there."]
      when 5 then ["Scenic Shore (Eerie Street).", "Talk to him at the Scenic Shore."]
      when 6 then ["Scenic Shore (Eerie Street).", "Fight the Sulfur King at the Coastal Vista (Seaside Fortress basket) and summon him from the White Sign (\"Nameless\")."]
      else ["Gone.", "Nothing left. Check his old room in the apartments for a chest."]
      end
    steps = [
      ["Talk to him after the Unfaithful Hound", p >= 1],
      ["Leave his room", p >= 2],
      ["Give him 2,500 souls", p >= 3],
      ["Leave his room again", p >= 4],
      ["Beat the Fog-Crazed Demon (his White Sign)", p >= 5 || sw(91)],
      ["Talk to him at the Scenic Shore", p >= 6],
      ["Fight the Sulfur King (his White Sign, as \"Nameless\")", p >= 7],
    ]
    quest("Raggy Vagrant", ss(31, 3, "A") || p >= 1, p >= 7, where, nxt, steps)
  end

  #--------------------------------------------------------------------------
  # Arboress Witch (variable 80)
  #--------------------------------------------------------------------------
  def self.witch
    p = v(80)
    hidden = "Hidden Room, under Flowers Bloom Here (Empty Street): examine the dark stairs near the bottom right."
    where, nxt =
      case p
      when 0 then [hidden, "Go down the stairs and talk to her."]
      when 1 then [hidden, "Talk to her again (Chat) and agree to be partners (\"I do.\")."]
      when 2 then [hidden, "Beat the Naive Tree of the Forest in the Garden of Wondrous Herbs (Mountainside Village basket). Her White Sign is there."]
      when 3 then ["Flower-Filled Residence (Empty Street, reached from the Stairwell).", "Visit her there."]
      else ["Flower-Filled Residence (Empty Street). She sells herbs and teaches.", "Nothing left."]
      end
    steps = [
      ["Meet her in the Hidden Room", p >= 1],
      ["Become partners", p >= 2],
      ["Beat the Naive Tree of the Forest (her White Sign)", p >= 3 || sw(343)],
      ["Visit her in the Flower-Filled Residence", p >= 4],
    ]
    quest("Arboress Witch", p >= 1, p >= 4, where, nxt, steps)
  end

  #--------------------------------------------------------------------------
  # The three ratmen (variable 73 + each ratman's own record)
  #--------------------------------------------------------------------------
  def self.ratmen
    p = v(73)
    fed  = ss(136, 105, "C")
    met  = ss(136, 105, "A")
    two  = ss(140, 85, "A")
    three = ss(142, 48, "A")
    dragon = sw(341)
    nxt = []
    unless fed
      nxt << (met ? "Bring a Strawberry Cake to the hungry ratman in the Sewers (sold in the Diner and in the House of Affections)." : "Talk to the hungry ratman in the Sewers (Riverside of the Lost), then bring him a Strawberry Cake.")
    end
    nxt << "Find the ratman in the right-hand Sewers; he runs up to you." unless two
    nxt << (p >= 2 ? "Talk to the ratman in the Sewer Flowerbed (Abandoned Sewer basket)." : "Then talk to the ratman in the Sewer Flowerbed (only after the other two).") unless three
    nxt << "Fight the False Dragon of the Depths in the Den of the Rats and summon them from the White Sign." if p >= 3 && !dragon
    nxt << "Nothing left. They live in the Messy Room (Riverside of the Lost) as traders." if dragon && p >= 3
    nxt << "You beat the False Dragon before befriending them, so the summon was missed." if dragon && p < 3
    steps = [
      ["Feed the hungry ratman a Strawberry Cake (Sewers)", fed],
      ["Meet the ratman in the right-hand Sewers", two],
      ["Talk to the ratman in the Sewer Flowerbed", three],
      ["Beat the False Dragon of the Depths (their White Sign)", dragon],
    ]
    quest("Ratmen Ji, Fang & Fei", met || p >= 1, dragon, "The Sewers, Riverside of the Lost.", nxt.join(" "), steps)
  end

  #--------------------------------------------------------------------------
  # Lonely Moongazer (variable 79)
  #--------------------------------------------------------------------------
  def self.moongazer
    p = v(79)
    where, nxt =
      case p
      when 0 then ["Moongazing Platform, behind a curtain in the Garbage Pile (Grand Assembly Stairway basket).", "In the Garbage Pile, move the thin curtain aside and go through."]
      when 1 then ["Moongazing Platform.", "Talk to the young man there (twice)."]
      when 2 then ["Moongazing Platform.", "Beat the Descended Nightdew Angel on the Terrace of the Fallen Moon (Lunar Base basket). His White Sign is there."]
      when 3 then ["Out on his own.", "Go to the Circuit Breaker Room (Sulfur Pool of Corpses basket) and touch the glowing sign that calls you to him (its text may be in Chinese: pick the first option). Win his fight."]
      when 4 then ["Collapsed in the Underground Club (Vanishing Ruins).", "Find him in the Underground Club and help him up. (His White Sign is also at The Great Alchemist's fight in the Transit Corridor.)"]
      when 5 then ["Small Bar (Vanishing Ruins).", "Beat the Gunsmoke Swallowtail on the Gunpowder-Covered Street (Hell of Black Moths basket)."]
      else ["Observation Deck / Small Bar (Vanishing Ruins).", "Nothing left."]
      end
    steps = [
      ["Move the curtain in the Garbage Pile", p >= 1],
      ["Talk to him on the Moongazing Platform", p >= 2],
      ["Beat the Descended Nightdew Angel (his White Sign)", p >= 3 || sw(65)],
      ["Help him in his fight (Circuit Breaker Room sign)", p >= 4],
      ["Help him up in the Underground Club", p >= 5],
      ["Beat the Gunsmoke Swallowtail", p >= 6],
    ]
    quest("Lonely Moongazer", p >= 1, p >= 6, where, nxt, steps)
  end

  #--------------------------------------------------------------------------
  # Raven of the Blade (switch 76)
  #--------------------------------------------------------------------------
  def self.raven
    ok = sw(76)
    phantom = sw(228)
    ring = armor?(49)
    nxt =
      if ok && phantom then "Nothing left."
      elsif ok then "Fight the Phantom of the Great Ocean in the Silent Ground of Faint Light (Lingering Phantoms basket) and summon her."
      elsif ring then "Wear Cruosatia's Ring and talk to the woman in the Outsider's Abode (Nightglow Mines)."
      else "Get Cruosatia's Ring from the Charred Skeleton at the Flowering Coast, wear it, then talk to the woman in the Outsider's Abode (Nightglow Mines)."
      end
    steps = [
      ["Have Cruosatia's Ring", ring || ok],
      ["Talk to her while wearing it (Outsider's Abode)", ok],
      ["Fight the Phantom of the Great Ocean with her", ok && phantom],
    ]
    quest("Raven of the Blade", ss(272, 38, "A") || ok, ok && phantom, "Outsider's Abode (Nightglow Mines, Lingering Phantoms basket).", nxt, steps)
  end

  #--------------------------------------------------------------------------
  # Union Gunblade (item 253, Resilient Wedge Chalk)
  #--------------------------------------------------------------------------
  def self.gunblade
    chalk = item?(253)
    scene = ss(47, 29, "A")
    merry = sw(352)
    nxt =
      if chalk && merry then "Nothing left."
      elsif chalk then "Summon her at Narora | Merry, the Moonbathed One (Control Room, Sea of Stars basket)."
      elsif scene then "That conversation in the Mainframe has ended without the chalk, so she can't be summoned this playthrough."
      else "In the Mainframe (Research Lab), after the Humanoid Collective, talk to the woman by the body: choose \"Hang on!\", then \"Can I join you?\". Answering \"...\" or choosing \"End\" before that ends it for good."
      end
    steps = [
      ["Ask to join her in the Mainframe (Resilient Wedge Chalk)", chalk],
      ["Fight Narora | Merry with her", chalk && merry],
    ]
    quest("Union Gunblade", scene || chalk, chalk && merry, "Mainframe (Research Lab).", nxt, steps)
  end

  #--------------------------------------------------------------------------
  # Song Ziniao, the red-haired girl (variable 122)
  #--------------------------------------------------------------------------
  def self.ziniao
    p = v(122)
    where, nxt =
      case p
      when 0 then ["Stagnant Street (Far Street basket).", "Find the frightened girl on the Stagnant Street."]
      when 1 then ["Her home, the Commercial Storage Area.", "Go through the iron door on the Stagnant Street (the lock is on the ground now) and talk to her."]
      when 2
        key = item?(186)
        ["Commercial Storage Area.", key ? "Give her the New House Key." : "Get the New House Key: wear the All-Seeing Ring and talk to the white blob of faces on the Tainted Street, then answer \"Yeah, I have.\". Bring the key to her."]
      when 3 then ["Moving out.", "Go through the shop door on Eerie Street (Eerie Street basket): she moved into the Adult Shop."]
      else ["Adult Shop (Eerie Street).", "Nothing left. Ask her \"Why not lend me a hand?\" in Chat and she'll keep your souls safe (Entrust Souls)."]
      end
    steps = [
      ["Find her on the Stagnant Street", p >= 1],
      ["Talk to her at home (\"Father\" Doll)", p >= 2],
      ["Give her the New House Key (\"Mother\" Doll)", p >= 3],
      ["Find her in the Adult Shop (\"Me\" Doll)", p >= 4],
    ]
    quest("Song Ziniao (red-haired girl)", p >= 1, p >= 4, where, nxt, steps)
  end

  #--------------------------------------------------------------------------
  # The white-haired boy (variable 124)
  #--------------------------------------------------------------------------
  def self.boy
    p = v(124)
    where, nxt =
      case p
      when 0 then ["Underground Corridor (Eerie Street).", "Meet the white-haired boy in the Underground Corridor."]
      when 1 then ["Underground Corridor.", "Carry on into the Execution Grounds."]
      when 2
        ["Warm Room (Execution Grounds).", sw(220) ? "Find him in the Warm Room and get him out with the flower basket." : "Find him in the Warm Room. To get him out you first need the Execution Grounds flower basket."]
      when 3 then ["Underground Corridor.", "Talk to him back in the Underground Corridor (he gives you the Iron Ingot Ring)."]
      when 4 then ["Festering Ooze (Nightglow Mines).", "Find him in the Festering Ooze and give him 2 Cordyceps."]
      when 5 then ["Frozen Depths (Nightglow Mines).", "Talk to him in the Frozen Depths."]
      else ["Frozen Depths (Nightglow Mines). He trades.", "Nothing left."]
      end
    steps = [
      ["Meet him in the Underground Corridor", p >= 1],
      ["Get him out of the Warm Room", p >= 3],
      ["Talk to him back in the Corridor (Iron Ingot Ring)", p >= 4],
      ["Give him 2 Cordyceps in the Festering Ooze", p >= 5],
      ["Meet him in the Frozen Depths", p >= 6],
    ]
    quest("White-haired boy", p >= 1, p >= 6, where, nxt, steps)
  end

  #--------------------------------------------------------------------------
  # The blue-haired girl from the painting (variable 134)
  #--------------------------------------------------------------------------
  def self.bluehair
    p = v(134)
    where, nxt =
      case p
      when 0 then ["Painted World (Gallery).", "Meet the blue-haired girl in the Painted World."]
      when 1 then ["Bar | ~COLORS~ (Gallery).", "Find her in the Bar."]
      when 2
        ["Town Square (Gallery).", sw(196) ? "Talk to the girl in the Town Square." : "In Don't Look Down, knock the ring down with your rod (\"Knock it down\"), then talk to the girl in the Town Square."]
      when 3 then ["Dyeworks (Town Square).", "Give her a Humanity at the Dyeworks."]
      else ["Dyeworks (Town Square).", "Nothing left."]
      end
    steps = [
      ["Meet her in the Painted World", p >= 1],
      ["Meet her in the Bar", p >= 2],
      ["Knock the ring down in Don't Look Down", sw(196)],
      ["Find her in the Town Square", p >= 3],
      ["Give her a Humanity in the Dyeworks", p >= 4],
    ]
    quest("Blue-haired girl", p >= 1, p >= 4, where, nxt, steps)
  end

  #--------------------------------------------------------------------------
  # The riverside poet (variable 138 + each reading)
  #--------------------------------------------------------------------------
  def self.poet
    p = v(138)
    a = ss(18, 53, "D")
    b = ss(346, 48, "D") || ss(346, 83, "D")
    c = ss(180, 102, "D")
    nxt = []
    if p >= 4
      nxt << "Nothing left."
    else
      nxt << "Ask for a poem (\"Hear poem\") at River Horizon (Eerie Street)." unless b
      nxt << "Ask for a poem in the Sewer (Sulfur Pool of Corpses)." unless a
      nxt << "Ask for a poem in the City of Unending Rain." unless c
      nxt << "After three poems, find him in the Seaside Fortress Basement for a reward (Azurite Ring and Broken Ritual Sword)." if p >= 3 || nxt.empty?
    end
    steps = [
      ["Poem at River Horizon", b],
      ["Poem in the Sewer", a],
      ["Poem in the City of Unending Rain", c],
      ["Meet him in the Seaside Fortress Basement", p >= 4],
    ]
    quest("The poet", p >= 1 || sw(533), p >= 4, "By the water: River Horizon, the Sewer and the City of Unending Rain.", nxt.join(" "), steps)
  end

  #--------------------------------------------------------------------------
  # Luo-Qian, the male researcher (variable 77)
  #--------------------------------------------------------------------------
  def self.researcher
    p = v(77)
    where, nxt =
      case p
      when 0 then ["Holding Cell (Abandoned Facility, Research Lab basket).", "Talk to the researcher locked in the Holding Cell."]
      when 1 then ["Holding Cell.", "Ask him how the arcade machine works."]
      when 2, 3, 4 then ["Holding Cell.", "Play the arcade machine next to him and clear LEVEL #{[p - 1, 1].max} (each level unlocks the next)."]
      when 5, 6 then ["Holding Cell.", "Use the arcade machine again to collect your prize."]
      when 7 then ["Luo-Qian's Laboratory (Vanishing Ruins).", "Visit him in his laboratory, then find him in the Dream of Eternal Descent (Distant Land of The End)."]
      else ["Dream of Eternal Descent.", "Nothing left."]
      end
    steps = [
      ["Talk to him in the Holding Cell", p >= 1],
      ["Ask about the arcade machine", p >= 2],
      ["Clear LEVEL 1", p >= 3],
      ["Clear LEVEL 2", p >= 4],
      ["Clear LEVEL 3", p >= 5],
      ["Collect the prize", p >= 7],
      ["Meet him in the Dream of Eternal Descent", p >= 8],
    ]
    quest("Luo-Qian (researcher)", p >= 1, p >= 8, where, nxt, steps)
  end

  #--------------------------------------------------------------------------
  # Fang Yu: a summary (the Fang Yu Tracker has the full details)
  #--------------------------------------------------------------------------
  def self.fangyu
    p = v(121)
    if defined?(FangYuTracker) && FangYuTracker.respond_to?(:where_and_next)
      where, nxt = FangYuTracker.where_and_next(p)
    else
      where = p <= 0 ? "Hidden in the House of Affections (Eerie Street)." : "See the House of Affections, Eerie Street."
      nxt = p <= 0 ? "Find her: from Eerie Street go to the Stairwell and look for a hidden wall near the bottom." : "Give her the Reading List (Learn, then Chat), then beat the Red-Clad Giant."
    end
    steps = [
      ["Find her", p >= 1],
      ["Give her the Reading List", p >= 2],
      ["Beat the Red-Clad Giant", p >= 4],
      ["Reach the Lunar Base", p >= 5],
      ["She joins you for the finale", p >= 16],
    ]
    notes = defined?(FangYuTracker) ? ["The Fang Yu Tracker (Shift+F8) has more detail."] : []
    quest("Fang Yu", p >= 1, p >= 16, where, nxt, steps, notes)
  end

  QUESTS = [:fangyu, :teacher, :vagrant, :witch, :ratmen, :moongazer, :raven, :gunblade, :ziniao, :boy, :bluehair, :poet, :researcher]

  #--------------------------------------------------------------------------
  # Everyone you can meet. The phantoms in the Nameless Graves (left of the
  # Ashen Ballroom) appear for each person you've met; these are the same
  # checks. [who, where, met?]
  #--------------------------------------------------------------------------
  PEOPLE = [
    ["Marksman", "right-side apartment", [:sw, 498]],
    ["Woman from the clinic", "clinic", [:sw, 517]],
    ["Senile old man", "corner store", [:sw, 518]],
    ["Tavern keeper", "Mountainside Village", [:sw, 519]],
    ["Lost watcher", "Cemetery of Coffins", [:var, 71, 1]],
    ["Maniac", "Underground", [:sw, 522]],
    ["Doctor Miller", "underground clinic", [:sw, 516]],
    ["Little girl", "beverage shop", [:sw, 523]],
    ["Bandaged man", "Riverside of the Lost", [:sw, 524]],
    ["Female researcher", "Underground Research Lab", [:sw, 525]],
    ["Eye in the wall", "Incubation Grounds", [:sw, 526]],
    ["Bartender", "the painting", [:sw, 527]],
    ["Chef", "Diner", [:sw, 521]],
    ["Strange man", "Vanished Ruins", [:sw, 499]],
    ["Fisherman", "flooded city", [:sw, 528]],
    ["Hunter", "Mountainside Village", [:sw, 532]],
    ["Trader rats", "the sewers' furnace", [:sw, 534]],
  ]

  def self.met?(c)
    c[0] == :sw ? sw(c[1]) : v(c[1]) >= c[2]
  end

  def self.all
    QUESTS.map { |q| send(q) }
  end

  def self.open
    SceneManager.call(Scene_QuestlineTracker)
  end

  def self.poll_key
    down = ModTrackerUI.plain_press?(OPEN_KEY)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end
  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

class Scene_QuestlineTracker < Scene_TrackerBase
  def title; "Questlines"; end

  def summary
    q = @quests || QuestlineTracker.all
    "Done #{q.count { |x| x.state == :done }} of #{q.size}"
  end

  def rows
    @quests = QuestlineTracker.all
    r = []
    @quests.each do |q|
      next if q.state == :done && QuestlineTracker.opt(:HIDE_DONE)
      case q.state
      when :done    then r << [q.name, true, nil, q]
      when :active  then r << [q.name, false, nil, q]
      else               r << [q.name, false, ModTrackerUI::GRAY, q]
      end
    end
    r << ["Everyone else", :head, nil, :people]
    r << ["People you've met", nil, nil, :people]
    r
  end

  def detail(r)
    q = r[3]
    return people if q == :people
    l = []
    l << [0, :head, q.name]
    l << [0, nil, q.state == :done ? "Complete" : (q.state == :active ? "In progress" : "Not met yet"), q.state == :done ? ModTrackerUI::DONE : nil]
    l << [0, nil, ""]
    l << [0, :head, "Where"]
    l << [1, nil, q.where]
    l << [0, nil, ""]
    l << [0, :head, "Next"]
    l << [1, nil, q.next_step]
    l << [0, nil, ""]
    l << [0, :head, "Steps"]
    q.steps.each { |t, d| l << [1, !!d, t] }
    q.notes.each { |n| l << [0, nil, ""]; l << [1, nil, n] }
    l
  end

  def people
    l = [[0, :head, "People you can meet"]]
    l << [0, nil, "Met people also appear as phantoms in the Nameless Graves (left of the Ashen Ballroom); with the White Wedge Chalk they can take you to them.", ModTrackerUI::GRAY]
    QuestlineTracker::PEOPLE.each do |who, where, c|
      l << [1, QuestlineTracker.met?(c), "#{who} (#{where})"]
    end
    l
  end
end

class << Input
  alias questlinetracker_input_update update
  def update
    questlinetracker_input_update
    QuestlineTracker.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias questlinetracker_update update
  def update
    questlinetracker_update
    questlinetracker_check_open
  end

  def questlinetracker_check_open
    return unless QuestlineTracker.requested?
    return if scene_changing?
    QuestlineTracker.clear_request
    return if $game_map.interpreter.running? || $game_message.busy?
    Sound.play_ok
    QuestlineTracker.open
  end
end
