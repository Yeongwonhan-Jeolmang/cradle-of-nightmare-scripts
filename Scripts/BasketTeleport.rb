#==============================================================================
# ** Flower Basket Teleport for Cradle of Nightmare (RPG Maker VX Ace / RGSS3)
#------------------------------------------------------------------------------
#  Press F11 on the map to open a list of flower baskets you've unlocked and
#  travel straight there, without walking to a basket first.
#
#  The list comes from the game's own world map (map 23): a basket only
#  shows up if the world map would show it for you right now, using the
#  game's own unlock rules. So it never sends you anywhere you couldn't
#  already fast travel to. The Ashen Ballroom hub is included once you've
#  unlocked at least one basket.
#
#  Like the world map, this only travels. It doesn't rest, heal, refill
#  flasks, respawn enemies or set your respawn point: use the basket when
#  you get there for that.
#
#  Won't open during cutscenes/events, messages, invasions, death scenes,
#  while you're frozen in place, or when the game has the menu disabled.
#
#  Works on its own; it doesn't need the other scripts.
#
#  Install: insert a new slot directly ABOVE "Main" (the very last script).
#==============================================================================

module BasketTeleport
  # Key that opens the list (Windows virtual-key code). 0x7A = F11.
  # F3 = Item Giver, F4 = Stealth, F5/F6/F9 = game, F7 = God Mode,
  # F8 = One-Hit Kill. (F10 and F12 are reserved by Windows/RPG Maker.)
  OPEN_KEY = 0x7A

  # The game's world map, where fast travel destinations live.
  WORLD_MAP_ID = 23

  # Don't open while any of these switches is on:
  #   52 【禁用/定身】(player frozen)
  #   56 【入侵进行中】(invasion in progress)   133 【死亡演出定身】(death scene)
  BLOCK_SWITCHES = [52, 56, 133]

  # Common event the world map runs to reset the battle music after travel.
  BATTLE_BGM_EVENT = 529

  # Nicer names for a few destinations (world map event ID => name).
  NAME_OVERRIDES = { 15 => "Catacombs Entrance" }

  Destination = Struct.new(:name, :map_id, :x, :y, :direction, :basket)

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
      list << Destination.new(name, p[1], p[2], p[3], p[4], has_condition?(page))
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
    BLOCK_SWITCHES.any? { |id| $game_switches[id] }
  end

  #--------------------------------------------------------------------------
  # * Travel
  #--------------------------------------------------------------------------
  def self.travel(dest)
    reset_battle_bgm
    $game_temp.fade_type = 0
    $game_player.reserve_transfer(dest.map_id, dest.x, dest.y, dest.direction)
  end

  def self.reset_battle_bgm
    ce = $data_common_events[BATTLE_BGM_EVENT]
    cmd = ce && ce.list.find { |c| c.code == 132 }
    $game_system.battle_bgm = cmd.parameters[0] if cmd
  rescue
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
    @requested = true if down && !@was_down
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
    [fitting_height(@destinations.size), Graphics.height - 120].min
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
