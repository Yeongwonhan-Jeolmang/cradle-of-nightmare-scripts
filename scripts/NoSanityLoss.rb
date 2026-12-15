#==============================================================================
# ** No Sanity Loss                            Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Stops Sanity (Mind, variable 23) from going down. Gaining Sanity
#    still works (resting at baskets, victories, items...). Each source
#    can be switched off separately:
#
#    - Horror areas (Dilapidated Foyer, Mass Disposal Area, Fallen
#      Starscape) and any other event that drains Sanity
#    - the after-battle cost of using "Spread Madness"
#    - items that cost Sanity: Human Chunk (-50), Void Blossom (-20)
#
#  GOOD TO KNOW
#    Nothing in the story or progression needs low Sanity. It only unlocks
#    optional extras: some different dialogue (Dolores, the ducks, the
#    poet, your reflection at home) and the "maddened NPC" versions of
#    characters, which two achievements count. Turn the script, or that
#    source, off if you want those.
#
#    If your Sanity is already low, it stays there until you restore it
#    normally (for example by resting at a flower basket).
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module NoSanityLoss
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED                   = true  # false = this script does nothing
  BLOCK_EVENT_LOSS          = true  # horror areas and other events that drain Sanity
  BLOCK_SPREAD_MADNESS_COST = true  # the after-battle cost of "Spread Madness"
  BLOCK_ITEM_COST           = true  # items that cost Sanity (Human Chunk, Void Blossom)

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  MIND_VARIABLE        = 23
  SPREAD_MADNESS_EVENT = 248         # ▲即时判定枝丫 (after-battle cost)
  ITEM_EVENTS          = [481, 483]  # 尸块 Human Chunk, 空虚花朵 Void Blossom

  # Should a Sanity decrease from this event list be blocked?
  def self.block?(list)
    return false unless NoSanityLoss.opt(:ENABLED)
    return NoSanityLoss.opt(:BLOCK_SPREAD_MADNESS_COST) if from_event?(list, SPREAD_MADNESS_EVENT)
    return NoSanityLoss.opt(:BLOCK_ITEM_COST) if ITEM_EVENTS.any? { |id| from_event?(list, id) }
    NoSanityLoss.opt(:BLOCK_EVENT_LOSS)
  end

  def self.from_event?(list, id)
    ce = $data_common_events[id]
    ce && list.equal?(ce.list)
  end
end

class Game_Interpreter
  #--------------------------------------------------------------------------
  # * Sanity bar: skip decreases to Sanity (no bar, no change)
  #--------------------------------------------------------------------------
  alias nosanityloss_bar_v bar_v
  def bar_v(var_id, bonus, max, min, text)
    if var_id == NoSanityLoss::MIND_VARIABLE && bonus < 0 &&
       NoSanityLoss.block?(@list)
      return
    end
    nosanityloss_bar_v(var_id, bonus, max, min, text)
  end
  #--------------------------------------------------------------------------
  # * "Control Variables: Sanity -= x" (a few events do it directly)
  #--------------------------------------------------------------------------
  alias nosanityloss_command_122 command_122
  def command_122
    v = NoSanityLoss::MIND_VARIABLE
    if @params[0] == v && @params[1] == v && @params[2] == 2 &&
       NoSanityLoss.block?(@list)
      return true
    end
    nosanityloss_command_122
  end
end
