#==============================================================================
# ** Flower Basket Teleport                    Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Press F11 on the map to open a list of the flower baskets you've
#    unlocked and travel straight there, without walking to a basket
#    first.
#
#    The list comes from the game's own world map: a basket only shows up
#    if the world map would show it for you right now. So it never sends
#    you anywhere you couldn't already fast travel to. The Ashen Ballroom
#    hub is included once you've unlocked at least one basket.
#
#    Travelling runs the game's own fast-travel steps, so everything
#    resets exactly as if you'd gone through the world map: music and
#    ambient sound, weather, fog, screen overlays, the sanity display,
#    your party and movement, and the destination's own arrival steps.
#
#  GOOD TO KNOW
#    Like the world map, this only travels. It doesn't rest, heal, refill
#    flasks, respawn enemies or set your respawn point: use the basket
#    when you get there for that.
#
#    It won't open during cutscenes, events or messages, invasions, death
#    scenes, while you're frozen in place, when the game has the menu
#    disabled, or in the story sequences where the sanity display is
#    hidden (dreams, endings, the final areas), so it can't break you out
#    of them.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module BasketTeleport
  #============================================================================
  # SETTINGS
  #============================================================================

  OPEN_KEY       = 0x7A  # key that opens the list (Windows key code); 0x7A = F11

  # Nicer names for a few destinations (world map event ID => name)
  NAME_OVERRIDES = { 15 => "Catacombs Entrance" }

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # The game's world map, where fast travel destinations live.
  WORLD_MAP_ID = 23

  # Don't open while any of these switches is on:
  #   52 【禁用/定身】(player frozen)
  #   56 【入侵进行中】(invasion in progress)   133 【死亡演出定身】(death scene)
  BLOCK_SWITCHES = [52, 56, 133]

  # The world map's arrival event, which tidies up when you get there.
  ARRIVAL_EVENT = 1

  # Commands from that event that only make sense on the world map itself
  # (its music, cover picture, tint, icon, menu lock, player speed, the
  # event that places you on it, and its fade-in), so they're skipped.
  #   117 [612] = place the player on the world map
  WORLD_ONLY_CODES = [241, 231, 223, 322, 214, 135, 205, 505, 222]
  WORLD_ONLY_COMMON_EVENTS = [612]

  # The sanity display switch. The game turns it off during dreams,
  # endings and the final areas; Teleport stays closed while it's off.
  SANITY_DISPLAY_SWITCH = 364

  Destination = Struct.new(:name, :map_id, :x, :y, :direction, :basket, :list)

  #--------------------------------------------------------------------------
  # * Unlocked destinations, using the world map's own page conditions
  #--------------------------------------------------------------------------
  def self.destinations
    @world ||= load_data(sprintf("Data/Map%03d.rvdata2", WORLD_MAP_ID))
    list = []
    @world.events.keys.sort.each do |id|
      ev = @world.events[id]
      page = ev.pages.reverse.find { |pg| page_met?(ev, pg) }
      next unless page && page.trigger == 0
      move = page.list.find { |c| c.code == 201 && c.parameters[0] == 0 }
      next unless move
      p = move.parameters
      name = NAME_OVERRIDES[id] || label(page) || map_name(p[1])
      list << Destination.new(name, p[1], p[2], p[3], p[4], has_condition?(page), page.list)
    end
    return [] unless list.any? { |d| d.basket }
    list.sort_by { |d| d.name.downcase }
  end

  # Same rules RPG Maker uses to pick an event page.
  def self.page_met?(ev, page)
    c = page.condition
    return false if c.switch1_valid && !$game_switches[c.switch1_id]
    return false if c.switch2_valid && !$game_switches[c.switch2_id]
    return false if c.variable_valid && $game_variables[c.variable_id] < c.variable_value
    if c.self_switch_valid
      key = [WORLD_MAP_ID, ev.id, c.self_switch_ch]
      return false unless $game_self_switches[key]
    end
    return false if c.item_valid && !$game_party.has_item?($data_items[c.item_id])
    if c.actor_valid
      return false unless $game_party.members.include?($game_actors[c.actor_id])
    end
    true
  end

  def self.has_condition?(page)
    c = page.condition
    c.switch1_valid || c.switch2_valid || c.variable_valid ||
      c.self_switch_valid || c.item_valid || c.actor_valid
  end

  # Destination names are in comments like <Text = Far Street>
  def self.label(page)
    notes = page.list.select { |c| c.code == 108 || c.code == 408 }
    text = notes.map { |c| c.parameters[0].to_s }.join(" ")
    name = text[/<Text\s*=\s*([^>]+)>/i, 1]
    return nil unless name
    name = name.gsub(/\\[A-Za-z]\[\d*\]/, "")   # color/icon codes like \C[17]
    name = name.gsub(/\\n/i, " ")              # line breaks
    name = name.gsub(/\\[A-Za-z]+/, "")        # other codes like \up
    name = name.gsub(/\s+/, " ").strip
    name.empty? ? nil : name
  end

  def self.map_name(map_id)
    info = $data_mapinfos[map_id]
    info ? info.name : "Map #{map_id}"
  end

  #--------------------------------------------------------------------------
  # * When it's safe to open
  #--------------------------------------------------------------------------
  def self.blocked?
    return true if $game_map.map_id == WORLD_MAP_ID
    return true if $game_map.interpreter.running? || $game_message.busy?
    return true if $game_system.menu_disabled
    return true if $game_player.vehicle            # on a boat/ship/airship
    return true unless $game_switches[SANITY_DISPLAY_SWITCH]   # story sequence
    BLOCK_SWITCHES.any? { |id| $game_switches[id] }
  end

  #--------------------------------------------------------------------------
  # * Travel
  #--------------------------------------------------------------------------
  def self.travel(dest)
    $game_map.interpreter.setup(travel_commands(dest), 0)
  end

  # What the game itself runs when you fast travel: the world map's
  # arrival clean-up, then the destination's own steps (common event 266,
  # which fades the music, resets the sanity display, party and movement,
  # and then the move itself).
  def self.travel_commands(dest)
    arrival_commands + dest.list.map { |c| c.dup }
  end

  def self.arrival_commands
    @world ||= load_data(sprintf("Data/Map%03d.rvdata2", WORLD_MAP_ID))
    ev = @world.events[ARRIVAL_EVENT]
    return [] unless ev && ev.pages[0]
    ev.pages[0].list.reject do |c|
      c.code == 0 && c.indent == 0 ||
        WORLD_ONLY_CODES.include?(c.code) ||
        (c.code == 117 && WORLD_ONLY_COMMON_EVENTS.include?(c.parameters[0]))
    end
  end

  #--------------------------------------------------------------------------
  # * Hotkey (only while the game window is focused)
  #--------------------------------------------------------------------------
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

  def self.poll_key
    down = (GetAsyncKeyState.call(OPEN_KEY) & 0x8000) != 0
    down &&= (GetAsyncKeyState.call(0x10) & 0x8000) == 0   # Shift+key belongs to another mod
    down &&= (GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end

  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

#==============================================================================
# ** Window_BasketList
#==============================================================================
class Window_BasketList < Window_Command
  def initialize(destinations)
    @destinations = destinations
    super(0, 0)
    self.x = (Graphics.width - width) / 2
    self.y = (Graphics.height - height) / 2 + 24
  end

  def window_width
    360
  end

  def window_height
    rows = (Graphics.height - 120 - standard_padding * 2) / line_height   # whole rows only
    fitting_height([[@destinations.size, rows].min, 1].max)
  end

  def make_command_list
    @destinations.each do |d|
      here = (d.map_id == $game_map.map_id) ? "  (here)" : ""
      add_command(d.name + here, :travel, true, d)
    end
  end
end

#==============================================================================
# ** Scene_BasketTeleport
#==============================================================================
class Scene_BasketTeleport < Scene_MenuBase
  def prepare(destinations)
    @destinations = destinations
  end

  def start
    super
    @help_window = Window_Help.new(1)
    @help_window.height = @help_window.fitting_height(1)   # the game enlarges it
    @help_window.create_contents
    @help_window.viewport = @viewport
    @help_window.set_text("Travel to a flower basket (#{@destinations.size} unlocked)")
    @list_window = Window_BasketList.new(@destinations)
    @list_window.viewport = @viewport
    @list_window.set_handler(:travel, method(:on_travel))
    @list_window.set_handler(:cancel, method(:return_scene))
  end

  def on_travel
    BasketTeleport.travel(@list_window.current_ext)
    return_scene
  end
end

#==============================================================================
# ** Hooks
#==============================================================================
class << Input
  alias baskettp_input_update update
  def update
    baskettp_input_update
    BasketTeleport.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias baskettp_update update
  def update
    baskettp_update
    baskettp_check_open
  end

  def baskettp_check_open
    return unless BasketTeleport.requested?
    return if scene_changing?
    return if $game_player.moving?    # wait until the step finishes
    BasketTeleport.clear_request
    if BasketTeleport.blocked?
      Sound.play_buzzer
      return
    end
    destinations = BasketTeleport.destinations
    if destinations.empty?
      Sound.play_buzzer
      return
    end
    Sound.play_ok
    SceneManager.call(Scene_BasketTeleport)
    SceneManager.scene.prepare(destinations)
  end
end
