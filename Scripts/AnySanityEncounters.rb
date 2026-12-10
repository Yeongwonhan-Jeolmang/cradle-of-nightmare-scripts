#==============================================================================
# ** Any-Sanity Encounters                     Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Some things in the game only show up when your Sanity (Mind) is at 0.
#    This lets them appear at any Sanity, without changing your Sanity:
#    - The Nameless One of the Vessel (Vessel of an Old God, Nightglow
#      Mines). The game's own requirements still apply: you must have
#      beaten Wrapped Agony first, and once you've beaten the Nameless One
#      it never comes back. (VESSEL_BOSS)
#    - The extra Deathcaller Angels in Corpse Storage and the Slaughter
#      Ground. (EXTRA_ENEMIES)
#    - The ducks in the Sewer, the City of Unending Rain and by the river.
#      (DUCKS)
#    - The children at the Nameless Graves (Ashen Ballroom). These are the
#      other way round: they show up at any Sanity above 0 and disappear
#      at 0. With this on they stay at 0 too. (GRAVES_CHILDREN)
#
#  HOW IT WORKS
#    Only for the events listed below, and only while the game decides
#    which page of that event to show (and inside that event's own
#    commands), the game is told Sanity is 0 (or at least 1 for the
#    children). Your real Sanity is never changed or saved differently, so
#    everything else (invasions, dialogue, battles, common events,
#    achievements) sees your real Sanity. Nothing is added to your save
#    file, so you can remove this script at any time.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script). It
#    doesn't need the other mods and isn't part of the Mod Menu: change
#    the settings below in the script itself.
#
#==============================================================================

module AnySanityEncounters
  #============================================================================
  # SETTINGS
  #============================================================================

  ENABLED         = true  # false = this script does nothing
  VESSEL_BOSS     = true  # the Nameless One of the Vessel
  EXTRA_ENEMIES   = true  # Deathcaller Angels in Corpse Storage and the Slaughter Ground
  DUCKS           = true  # ducks in the Sewer, City of Unending Rain and by the river
  GRAVES_CHILDREN = true  # the children at the Nameless Graves stay at 0 Sanity too

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  MIND = 23                # 【Mind】 Sanity
  VESSEL_BEATEN = 353      # ●【-恋幕者击破-】 set when the Nameless One is beaten

  # [setting, Sanity the event is shown, { map id => [event ids] }]
  GROUPS = [
    [:VESSEL_BOSS,     :zero,     { 376 => [114] }],                       # Vessel of an Old God
    [:EXTRA_ENEMIES,   :zero,     { 230 => [3, 4, 5, 7],                   # Corpse Storage
                                    255 => [36, 37, 41] }],                # Slaughter Ground
    [:DUCKS,           :zero,     { 18  => [54, 55, 56],                   # Sewer
                                    180 => [103, 105, 106],                # City of Unending Rain
                                    346 => [68, 69, 70, 71, 72] }],        # by the river
    [:GRAVES_CHILDREN, :not_zero, { 197 => [42, 43, 44, 45] }],            # Nameless Graves
  ]

  # The Sanity value an event should see, or nil to leave it alone.
  def self.mind_for(map_id, event_id)
    return nil unless ENABLED && $game_variables && $game_switches
    GROUPS.each do |setting, mode, maps|
      next unless const_get(setting)
      ids = maps[map_id]
      next unless ids && ids.include?(event_id)
      return nil if setting == :VESSEL_BOSS && $game_switches[VESSEL_BEATEN]
      real = $game_variables[MIND].to_i
      return mode == :zero ? 0 : [real, 1].max
    end
    nil
  end

  # Run the block with the event seeing that Sanity, then put the real one
  # back. Only the stored number is swapped (no refresh, no other script's
  # hooks), and only for the length of the check.
  def self.with_mind(value)
    return yield if value.nil?
    data = $game_variables.instance_variable_get(:@data)
    return yield unless data.is_a?(Array)
    real = data[MIND]
    data[MIND] = value
    begin
      yield
    ensure
      data[MIND] = real
    end
  end
end

#==============================================================================
# ** Game_Event - which page shows
#==============================================================================
class Game_Event < Game_Character
  alias anysanity_conditions_met? conditions_met?
  def conditions_met?(page)
    AnySanityEncounters.with_mind(AnySanityEncounters.mind_for(@map_id, @id)) { anysanity_conditions_met?(page) }
  end
end

#==============================================================================
# ** Game_Interpreter - Sanity checks inside those events' own commands
#    (not in common events they call, which keep using your real Sanity)
#==============================================================================
class Game_Interpreter
  alias anysanity_command_111 command_111
  def command_111
    value = nil
    if @depth == 0 && @event_id.to_i > 0 && @params[0] == 1 && @params[1] == AnySanityEncounters::MIND &&
       $game_map && @map_id == $game_map.map_id
      value = AnySanityEncounters.mind_for(@map_id, @event_id)
    end
    AnySanityEncounters.with_mind(value) { anysanity_command_111 }
  end
end