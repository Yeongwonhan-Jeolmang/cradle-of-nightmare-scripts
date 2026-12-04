#==============================================================================
# ** No Sanity Loss for Cradle of Nightmare (RPG Maker VX Ace / RGSS3)
#------------------------------------------------------------------------------
#  Stops Sanity (Mind, variable 23) from going down. Gaining Sanity still
#  works (resting at baskets, victories, items...).
#
#  The game lowers Sanity through its animated "Sanity" bar. This script
#  skips the decrease (and the bar) for:
#   - Horror areas: Dilapidated Foyer, Mass Disposal Area, Fallen Starscape
#     and any other event that drains Sanity
#   - The after-battle cost of using "Spread Madness"
#   - Items that cost Sanity: Human Chunk (-50), Void Blossom (-20)
#  Each can be switched off separately below.
#
#  Checked against the whole game: nothing in the story or progression
#  needs low Sanity. It only unlocks optional extras: some different
#  dialogue (Dolores, the ducks, the poet, your reflection at home) and the
#  "maddened NPC" versions of characters, which two achievements count.
#  Turn ENABLED off (or the option for that source) if you want those.
#
#  Note: if your Sanity is already low, it stays where it is until you
#  restore it normally (e.g. resting at a flower basket).
#
#  Works on its own; it doesn't need the other scripts.
#
#  Install: insert a new slot directly ABOVE "Main" (the very last script).
#==============================================================================

module NoSanityLoss
  # Settings can be changed in-game from the Mod Menu (falls back to the
  # values above when the menu isn't installed).
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # Set to false to turn this script off.
  ENABLED = true

  # Horror areas and any other event that drains Sanity.
  BLOCK_EVENT_LOSS = true

  # Sanity lost after battles for each use of "Spread Madness".
  BLOCK_SPREAD_MADNESS_COST = true

  # Items that cost Sanity when used (Human Chunk, Void Blossom).
  BLOCK_ITEM_COST = true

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
