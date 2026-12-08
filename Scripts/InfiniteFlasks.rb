#==============================================================================
# ** Infinite Cordyceps Flasks                 Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Drinking a Cordyceps flask (冬虫卵形瓶) no longer uses up a charge. Other
#    items are used up as normal.
#
#    The game still refills the flasks to your maximum when you rest or
#    die.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module InfiniteFlasks
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED        = true    # false = this script does nothing
  FLASK_ITEM_IDS = [1, 2]  # 1 = red flask (HP), 2 = blue flask (MP)

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

end

class Game_Party < Game_Unit
  alias infiniteflasks_consume_item consume_item
  def consume_item(item)
    if InfiniteFlasks.opt(:ENABLED) && item.is_a?(RPG::Item) &&
       InfiniteFlasks::FLASK_ITEM_IDS.include?(item.id)
      return
    end
    infiniteflasks_consume_item(item)
  end
end
