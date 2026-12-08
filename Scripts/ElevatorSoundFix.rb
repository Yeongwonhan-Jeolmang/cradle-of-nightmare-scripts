#==============================================================================
# ** Elevator Sound Fix                        Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT FIXES
#    A bug in the game itself: some elevators start their rumbling sound
#    for the ride but never stop it, so it keeps looping after you get off
#    until you happen to enter an area with its own sound.
#
#      Basement Left Room  -> Up         -> Small Hideout
#      Specimen Tomb       -> Go down    -> Transport Elevator Room
#
#    From there the rumble followed you into the Stagnant Street, the
#    Phantom Corridor and the Basement Right Room.
#
#    Now, when one of the game's elevator rides ends on a map that doesn't
#    set its own sound, the rumble fades out over 1 second, the way the
#    game's other elevators already do it. Rides that arrive in an area
#    with its own sound, and sounds the game carries between rooms on
#    purpose, are left alone. There's no on/off switch because it only
#    fixes a bug.
#
#  ALREADY STUCK WITH IT?
#    Walk into any area with its own ambient sound and it stops (even in a
#    save). This script stops it from starting again.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module ElevatorSoundFix
  #============================================================================
  # SETTINGS
  #============================================================================

  FADE_MS = 1000  # how long the rumble takes to fade out (milliseconds)

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # The elevator doors that start the rumble and then move you
  # (map ID, event ID).
  ELEVATORS = [
    [29, 66],    # Basement Left Room   (Up / Down)
    [75, 17],    # Specimen Tomb        (Go down)
    [97, 144],   # Abandoned House
    [299, 53],   # Small Hideout
    [359, 2],    # Transport Elevator Room
  ]

  # The rumble those rides play.
  SOUND = "Quake"

  def self.elevator?(map_id, event_id)
    ELEVATORS.include?([map_id, event_id])
  end

  def self.rumbling?
    RPG::BGS.last.name == SOUND
  rescue
    false
  end

  def self.pending=(v); @pending = v; end
  def self.pending?;    @pending;     end

  # Called right after the transfer: stop the rumble unless the new map
  # sets a sound of its own (then it has already replaced it).
  def self.after_transfer
    return unless @pending
    @pending = false
    map = $game_map.instance_variable_get(:@map)
    return if map && map.autoplay_bgs
    RPG::BGS.fade(FADE_MS) if rumbling?
  end
end

class Game_Interpreter
  alias elevatorfix_command_201 command_201
  def command_201
    if ElevatorSoundFix.elevator?(@map_id, @event_id) && ElevatorSoundFix.rumbling?
      ElevatorSoundFix.pending = true
    end
    elevatorfix_command_201
  end
end

class Game_Player < Game_Character
  alias elevatorfix_perform_transfer perform_transfer
  def perform_transfer
    was = transfer?
    elevatorfix_perform_transfer
    ElevatorSoundFix.after_transfer if was
  end
end
