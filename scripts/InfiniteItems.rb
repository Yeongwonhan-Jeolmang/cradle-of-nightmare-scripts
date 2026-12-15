#==============================================================================
# ** Infinite Items                            Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Using a consumable item (from the menu or in battle) no longer uses
#    it up. This includes the Cordyceps flasks, since they're items too.
#
#    Optionally, skills that use up items (ammo) don't use them up either.
#
#  NOT AFFECTED
#    Items taken by events (keys, quest hand-ins), crafting materials and
#    selling.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module InfiniteItems
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED               = true  # false = this script does nothing
  INFINITE_USABLE_ITEMS = true  # items used from the menu or in battle aren't used up

  # Skills don't use up their ammo (bolts, arrows, bullets, knives, stones);
  # you still need the required amount to use them
  INFINITE_AMMO         = true

  EXCLUDE_ITEM_IDS      = []    # item IDs that still get used up normally

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  def self.keep?(item)
    InfiniteItems.opt(:ENABLED) && item.is_a?(RPG::Item) && !EXCLUDE_ITEM_IDS.include?(item.id)
  end
end

class Game_Party < Game_Unit
  attr_accessor :infiniteitems_paying_skill
  #--------------------------------------------------------------------------
  # * Using an item
  #--------------------------------------------------------------------------
  alias infiniteitems_consume_item consume_item
  def consume_item(item)
    return if InfiniteItems.opt(:INFINITE_USABLE_ITEMS) && InfiniteItems.keep?(item)
    infiniteitems_consume_item(item)
  end
  #--------------------------------------------------------------------------
  # * Ammo: skills take items with gain_item(item, -amount)
  #--------------------------------------------------------------------------
  alias infiniteitems_gain_item gain_item
  def gain_item(item, amount, *args)
    if amount < 0 && @infiniteitems_paying_skill && InfiniteItems.keep?(item)
      return
    end
    infiniteitems_gain_item(item, amount, *args)
  end
end

class Game_BattlerBase
  #--------------------------------------------------------------------------
  # * Mark when a skill is paying its costs, so only ammo is spared
  #--------------------------------------------------------------------------
  alias infiniteitems_pay_skill_cost pay_skill_cost
  def pay_skill_cost(skill)
    return infiniteitems_pay_skill_cost(skill) unless InfiniteItems.opt(:INFINITE_AMMO)
    $game_party.infiniteitems_paying_skill = true
    begin
      infiniteitems_pay_skill_cost(skill)
    ensure
      $game_party.infiniteitems_paying_skill = false
    end
  end
end
