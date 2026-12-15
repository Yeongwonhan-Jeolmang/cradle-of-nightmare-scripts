#==============================================================================
# ** Auto-Lantern                              Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    In the game, equipping the Modified Lantern and pressing D in certain
#    dark areas makes fire-fearing enemies (walking corpses, flame
#    creatures) flinch for about 2.5 seconds; while they flinch they can't
#    start a fight, so you can walk past them.
#
#    With this script that effect is always on in those areas: no lantern,
#    no D press, no time limit. Everywhere else nothing changes.
#
#  AREAS
#    Nightglow Mines, Hidden Passages, Circuit Breaker Room, Sewers, Sewer
#    Flowerbed, Flowers Bloom Here, Cold Moonlit Path (every map that has
#    the game's own lantern event).
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module AutoLantern
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED = true  # false = this script does nothing

  # Hide the flinch animation the game plays on every scared enemy (they're
  # still scared); false = show it like the real lantern
  QUIET   = true

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # Game switch the lantern turns on (【驱散怕火的家伙】 "drive away things
  # afraid of fire").
  SWITCH_ID = 130

  @real = 0
  @map_cache = {}
  @event_cache = {}

  # Is this RPG::Event the game's lantern controller (needs lantern + D)?
  # Remembered per map and event number, not by keeping the event itself,
  # so maps you've left don't stay in memory.
  def self.controller?(rpg_event, map_id = nil)
    return scan_controller(rpg_event) unless map_id
    key = map_id * 100000 + rpg_event.id
    return @event_cache[key] if @event_cache.key?(key)
    @event_cache[key] = scan_controller(rpg_event)
  end

  def self.scan_controller(rpg_event)
    rpg_event.pages.any? do |page|
      list = page.list || []
      list.any? { |c| c.code == 111 && c.parameters[0] == 11 && c.parameters[1] == 16 } &&
        list.any? { |c| c.code == 121 && c.parameters[0] <= SWITCH_ID &&
                        c.parameters[1] >= SWITCH_ID && c.parameters[2] == 0 }
    end
  end

  # Does the current map have the lantern event?
  def self.lantern_map?
    return false unless $game_map && $game_map.map_id > 0
    id = $game_map.map_id
    return @map_cache[id] if @map_cache.key?(id)
    map = $game_map.instance_variable_get(:@map)
    @map_cache[id] = !!(map && map.events.values.any? { |ev| controller?(ev, id) })
  end

  def self.active?
    AutoLantern.opt(:ENABLED) && lantern_map?
  end

  # Read the real switch value inside the block.
  def self.real
    @real += 1
    yield
  ensure
    @real -= 1
  end

  def self.reading_real?
    @real > 0
  end

  # Call after switching ENABLED so event pages update.
  def self.refresh
    $game_map.need_refresh = true if $game_map
  end
end

#==============================================================================
# ** Switch 130 reads as ON in lantern areas
#==============================================================================
class Game_Switches
  alias autolantern_get []
  def [](switch_id)
    if switch_id == AutoLantern::SWITCH_ID && !AutoLantern.reading_real? &&
       AutoLantern.active?
      return true
    end
    autolantern_get(switch_id)
  end
end

#==============================================================================
# ** The lantern event itself still sees the real value, so its
#    "lantern runs out" page doesn't loop every 2.5 seconds
#==============================================================================
class Game_Event < Game_Character
  alias autolantern_conditions_met? conditions_met?
  def conditions_met?(page)
    if @event && AutoLantern.controller?(@event, @map_id)
      AutoLantern.real { autolantern_conditions_met?(page) }
    else
      autolantern_conditions_met?(page)
    end
  end

  # Is the page running now one that only exists because of the lantern?
  def autolantern_scared_page?
    return false unless @page && !AutoLantern.controller?(@event, @map_id)
    c = @page.condition
    (c.switch1_valid && c.switch1_id == AutoLantern::SWITCH_ID) ||
      (c.switch2_valid && c.switch2_id == AutoLantern::SWITCH_ID)
  end
end

#==============================================================================
# ** Quiet mode: skip the endless flinch animation / balloon
#==============================================================================
class Game_Interpreter
  def autolantern_quiet?
    return false unless AutoLantern.opt(:QUIET) && AutoLantern.active?
    ev = $game_map.events[@event_id]
    ev && ev.autolantern_scared_page?
  end

  alias autolantern_command_212 command_212
  def command_212
    return if autolantern_quiet?
    autolantern_command_212
  end

  alias autolantern_command_213 command_213
  def command_213
    return if autolantern_quiet?
    autolantern_command_213
  end
end
