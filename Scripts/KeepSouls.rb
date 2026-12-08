#==============================================================================
# ** Keep Souls on Death                       Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    When you die, the game takes 25% of your souls (common event 256, 死亡-
#    魂掉落). This script skips only that soul loss. Respawning, the death
#    counter and spending souls anywhere else work as normal.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module KeepSouls
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED         = true  # false = lose souls on death as normal
  SOUL_DROP_EVENT = 256   # the common event that takes your souls

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

end

class Game_Interpreter
  #--------------------------------------------------------------------------
  # * "Change Gold": skip decreases while running the soul-drop event
  #--------------------------------------------------------------------------
  alias keepsouls_command_125 command_125
  def command_125
    if KeepSouls.opt(:ENABLED) && @params[0] == 1 && keepsouls_in_drop_event?
      return
    end
    keepsouls_command_125
  end

  def keepsouls_in_drop_event?
    ce = $data_common_events[KeepSouls::SOUL_DROP_EVENT]
    ce && @list.equal?(ce.list)
  end
end
