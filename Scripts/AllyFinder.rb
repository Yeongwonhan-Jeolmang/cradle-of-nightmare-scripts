#==============================================================================
# ** Ally Finder                               Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Lists every boss fight where you can summon an ally from a White
#    Sign: who the ally is, whether you've unlocked them yet, and if not,
#    exactly what you still need to do. Fights you've already won are
#    greyed out.
#
#  HOW IT KNOWS
#    It reads the same switches, variables and items the game checks
#    before it shows each White Sign.
#
#  CONTROLS
#    Open it with U on the map, or from the Mod Menu.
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
# ** AllyFinder
#==============================================================================
module AllyFinder
  #============================================================================
  # SETTINGS
  #============================================================================
  OPEN_KEY    = 0x55   # key that opens it (Windows key code); 0x55 = U, nil = no hotkey
  HIDE_BEATEN = false  # true = leave out fights you've already won
  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name); defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name); end

  OFFER_GRATITUDE = 506   # skill taught by the book "A Blissful World"
  MAINFRAME_SCENE = [47, 29, "A"]   # the Union Gunblade's one-time conversation

  # [boss, room, flower basket, boss beaten?, ally, ally unlocked?, how to unlock]
  # Checks: [:sw, id] switch on, [:var, id, n] variable >= n, [:item, id] have item,
  #         :brightways / :fang_terrace special cases below.
  FIGHTS = [
    ["Corpse Collector", "Antechamber of the Abyss", "Suburban Cemetery", [:sw, 119], "Charred Skeleton", [:var, 70, 4], "In the Cemetery of Coffins, examine the glowing coffin at the far east end, then talk to her again and choose \"Can I learn things from you?\"."],
    ["Fog-Crazed Demon", "Shallow Pond", "Far Street", [:sw, 91], "Raggy Vagrant", [:var, 72, 4], "Do the start of his questline (Decrepit Atmosphere, his room in the apartments): beat the Unfaithful Hound and talk to him, leave his room, give him 2,500 souls, then leave his room once more."],
    ["Naive Tree of the Forest", "Garden of Wondrous Herbs", "Mountainside Village", [:sw, 343], "Arboress Witch", [:var, 80, 2], "Find her in the Hidden Room: in Flowers Bloom Here (Empty Street), examine the dark stairs near the bottom right. Talk to her, then talk again (Chat) and agree to be partners."],
    ["Descended Nightdew Angel", "Terrace of the Fallen Moon", "Lunar Base", [:sw, 65], "Lonely Moongazer", [:var, 79, 2], "In the Garbage Pile, move the thin curtain aside, then talk to the young man on the Moongazing Platform twice."],
    ["Shadow of the Stars' Mana", "Terrace of the Fallen Moon", "Lunar Base", [:sw, 66], "BrightWays Keeper", :brightways, "Beat the Descended Nightdew Angel and learn Offer Gratitude (read the book \"A Blissful World\", found in the Coastal Vista). Then leave and re-enter the Terrace."],
    ["Shadow of the Stars' Mana", "Terrace of the Fallen Moon", "Lunar Base", [:sw, 66], "Fang Yu (Your One Best Friend)", :fang_terrace, "Fang Yu's questline must reach step 4 (back in the House of Affections after the Red-Clad Giant), you need Offer Gratitude, and the Nightdew Angel must be beaten. Then enter the Terrace."],
    ["Red-Clad Giant", "Premier's Chamber", "Execution Grounds", [:sw, 350], "Fang Yu (Your One Best Friend)", [:var, 121, 2], "Find Fang Yu in the House of Affections (Eerie Street) and give her the Reading List. The Fang Yu Tracker has the details."],
    ["False Dragon of the Depths", "Den of the Rats", "Riverside of the Lost", [:sw, 341], "Ratmen Ji, Fang & Fei", [:var, 73, 3], "Befriend all three ratmen in the Sewers: feed the hungry one a Strawberry Cake (sold in the Diner and the House of Affections), meet the one in the right-hand Sewers, then talk to the one in the Sewer Flowerbed."],
    ["The Great Alchemist", "Transit Corridor", "Old City's Park", [:sw, 226], "Lonely Moongazer", [:var, 79, 4], "After the Descended Nightdew Angel, go to the Circuit Breaker Room (Sulfur Pool of Corpses) and touch the glowing sign that calls you to him (its text may be in Chinese: pick the first option). Win his fight."],
    ["Sulfur King", "Coastal Vista", "Seaside Fortress", [:sw, 120], "Nameless (the Raggy Vagrant)", [:var, 72, 6], "Carry on with the Raggy Vagrant: beat the Fog-Crazed Demon, then talk to him at the Scenic Shore (Eerie Street)."],
    ["Narora | Merry, the Moonbathed One", "Control Room", "Sea of Stars", [:sw, 352], "Union Gunblade", [:item, 253], "In the Mainframe (Research Lab), after the Humanoid Collective, a woman stands by the body: choose \"Hang on!\", then \"Can I join you?\" to get the Resilient Wedge Chalk. Answering \"...\" or choosing \"End\" before that ends the conversation for good."],
    ["Phantom of the Great Ocean", "Silent Ground of Faint Light", "Lingering Phantoms", [:sw, 228], "Raven of the Blade", [:sw, 76], "Get Cruosatia's Ring from the Charred Skeleton at the Flowering Coast, wear it, and talk to the woman in the Outsider's Abode (Nightglow Mines)."],
  ]

  def self.check(c)
    case c
    when :brightways   then knows_gratitude? && $game_switches[65]
    when :fang_terrace then $game_switches[67] && $game_switches[65] && $game_variables[121] >= 4
    else
      kind, id, n = c
      case kind
      when :sw   then $game_switches[id]
      when :var  then $game_variables[id] >= n
      when :item then $game_party.has_item?($data_items[id])
      end
    end
  end

  def self.knows_gratitude?
    a = $game_actors[1]
    a && a.skill_learn?($data_skills[OFFER_GRATITUDE])
  end

  def self.beaten?(f);   !!check(f[3]); end
  def self.unlocked?(f); !!check(f[5]); end

  # Extra notes that depend on where you are in the game.
  def self.notes(f)
    n = []
    if f[5] == [:item, 253] && !unlocked?(f) && $game_self_switches[MAINFRAME_SCENE]
      n << "It looks like that conversation is over without the chalk, so this ally may be missed for this playthrough."
    end
    if f[5] == :brightways && !unlocked?(f)
      n << (knows_gratitude? ? "You know Offer Gratitude." : "You don't know Offer Gratitude yet.")
      n << ($game_switches[65] ? "The Nightdew Angel is beaten." : "The Nightdew Angel isn't beaten yet.")
    end
    if f[5] == :fang_terrace && !unlocked?(f)
      n << "Fang Yu's questline: step #{$game_variables[121]} (needs 4)." if $game_variables[121] < 4
      n << "You don't know Offer Gratitude yet." unless knows_gratitude?
      n << "You know Offer Gratitude, so just re-enter the Terrace." if knows_gratitude? && $game_switches[65] && $game_variables[121] >= 4
    end
    if f[5] == [:sw, 76] && !unlocked?(f)
      ring = $data_armors[49]
      n << ($game_party.has_item?(ring, true) ? "You have Cruosatia's Ring." : "You don't have Cruosatia's Ring yet.")
    end
    n
  end

  def self.fights
    FIGHTS.reject { |f| opt(:HIDE_BEATEN) && beaten?(f) }
  end

  def self.open
    SceneManager.call(Scene_AllyFinder)
  end

  def self.poll_key
    down = ModTrackerUI.plain_press?(OPEN_KEY)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end
  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

class Scene_AllyFinder < Scene_TrackerBase
  def title; "Ally Finder"; end

  def summary
    all = AllyFinder::FIGHTS
    open = all.count { |f| !AllyFinder.beaten?(f) }
    ready = all.count { |f| !AllyFinder.beaten?(f) && AllyFinder.unlocked?(f) }
    "Ready now: #{ready} of #{open} fights left"
  end

  def rows
    AllyFinder.fights.map do |f|
      label = f[0]
      if AllyFinder::FIGHTS.count { |g| g[0] == f[0] } > 1   # same boss, two allies
        label = "#{f[0].split(' ').last(2).join(' ')}: #{f[4].split(' (').first}"
      end
      if AllyFinder.beaten?(f)
        [label, nil, ModTrackerUI::GRAY, f]
      else
        [label, AllyFinder.unlocked?(f), nil, f]
      end
    end
  end

  def detail(r)
    f = r[3]
    boss, room, basket, _, ally, _, how = f
    l = []
    l << [0, :head, boss]
    l << [0, nil, "Where: #{room} (#{basket} flower basket)"]
    l << [0, nil, "Ally: #{ally}"]
    l << [0, nil, ""]
    l << [0, :head, "Status"]
    if AllyFinder.beaten?(f)
      l << [1, nil, "You've beaten this boss, so the White Sign is gone.", ModTrackerUI::GRAY]
    elsif AllyFinder.unlocked?(f)
      l << [1, true, "Ready. Touch the White Sign near the boss and choose Summon before you start the fight."]
    else
      l << [1, false, "Not unlocked yet."]
      l << [0, nil, ""]
      l << [0, :head, "How to unlock"]
      l << [1, nil, how]
    end
    notes = AllyFinder.notes(f)
    unless notes.empty?
      l << [0, nil, ""]
      notes.each { |n| l << [1, nil, n] }
    end
    l
  end
end

class << Input
  alias allyfinder_input_update update
  def update
    allyfinder_input_update
    AllyFinder.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias allyfinder_update update
  def update
    allyfinder_update
    allyfinder_check_open
  end

  def allyfinder_check_open
    return unless AllyFinder.requested?
    return if scene_changing?
    AllyFinder.clear_request
    return if $game_map.interpreter.running? || $game_message.busy?
    Sound.play_ok
    AllyFinder.open
  end
end
