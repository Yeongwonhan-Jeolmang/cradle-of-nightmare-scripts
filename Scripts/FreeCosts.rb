#==============================================================================
# ** Free Shops, Crafting & Soul Costs         Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    - Shops: everything costs 0 souls. Selling still pays you.
#    - Crafting (Normal/Special/Soul Upgrade, Resonant Shaping) and the
#      shop-style "compose" menus: materials aren't needed or used up. The
#      weapon or armour you're upgrading is still required and replaced,
#      so upgrades don't duplicate gear (see KEEP_BASE_EQUIPMENT_COST).
#    - Event soul costs (levelling up at flower baskets, NPC services...)
#      don't take your souls.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module FreeCosts
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED                  = true  # false = this script does nothing
  FREE_SHOP_PRICES         = true  # shop purchases cost 0 souls
  FREE_CRAFTING            = true  # crafting doesn't need or use up materials

  # Crafting still needs and uses up the weapon/armour being upgraded; false =
  # you keep the old one too (and can craft without owning it)
  KEEP_BASE_EQUIPMENT_COST = true

  # Events that take souls take nothing; you still need to HAVE enough souls
  # where the game checks first (e.g. levelling up)
  FREE_EVENT_SOUL_COSTS    = true

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # Switch that turns a shop into a "compose" (crafting) shop.
  COMPOSE_SWITCH = 11

  def self.on?(option)
    FreeCosts.opt(:ENABLED) && option
  end
end

#==============================================================================
# ** Shops
#==============================================================================
class Scene_Shop < Scene_MenuBase
  #--------------------------------------------------------------------------
  # * Price paid per item: 0 (also lifts the "how many can I afford" limit)
  #--------------------------------------------------------------------------
  alias freecosts_buying_price buying_price
  def buying_price
    return 0 if FreeCosts.on?(FreeCosts.opt(:FREE_SHOP_PRICES))
    freecosts_buying_price
  end
  #--------------------------------------------------------------------------
  # * Compose shops: don't limit quantity by materials, don't use them up
  #--------------------------------------------------------------------------
  alias freecosts_max_buy max_buy
  def max_buy
    freecosts_without_compose { freecosts_max_buy }
  end

  alias freecosts_do_buy do_buy
  def do_buy(number)
    freecosts_without_compose { freecosts_do_buy(number) }
  end

  def freecosts_without_compose
    return yield unless FreeCosts.on?(FreeCosts.opt(:FREE_CRAFTING))
    sid = FreeCosts::COMPOSE_SWITCH
    old = $game_switches[sid]
    $game_switches[sid] = false
    begin
      yield
    ensure
      $game_switches[sid] = old
    end
  end
end

class Window_ShopBuy < Window_Selectable
  #--------------------------------------------------------------------------
  # * Items aren't greyed out for lack of souls or materials
  #--------------------------------------------------------------------------
  alias freecosts_enable? enable?
  def enable?(item)
    return freecosts_enable?(item) unless FreeCosts.opt(:ENABLED)
    return false unless item && !$game_party.item_max?(item)
    unless FreeCosts.opt(:FREE_SHOP_PRICES)
      return false unless price(item) <= @money
    end
    unless FreeCosts.opt(:FREE_CRAFTING)
      return false if respond_to?(:composable?) && !composable?(item)
    end
    true
  end
end

#==============================================================================
# ** Crafting menu (Mr. Trivel crafting + English patch)
#==============================================================================
if defined?(MrTS_Requirements_Window)
class MrTS_Requirements_Window < Window_Base
  alias freecosts_craft_item craft_item
  def craft_item
    return freecosts_craft_item unless FreeCosts.on?(FreeCosts.opt(:FREE_CRAFTING))
    return unless @item_list
    party = $game_party
    count = lambda { |it| party.respond_to?(:craft_item_number) ?
                          party.craft_item_number(it) : party.item_number(it) }
    # Only the weapon/armor being upgraded counts as a cost now
    base = @item_list.select { |il| il[0].is_a?(RPG::EquipItem) }
    base = [] unless FreeCosts::KEEP_BASE_EQUIPMENT_COST
    base.each do |il|
      if count.call(il[0]) < il[1]
        Sound.play_buzzer
        return
      end
    end
    freed = []
    base.each do |il|
      if party.respond_to?(:craft_consume)
        freed.concat(party.craft_consume(il[0], il[1]))
      else
        party.lose_item(il[0], il[1])
      end
    end
    recipe = MrTS::Crafting::RECIPES[@recipe]
    geto = get_true_item(recipe[:item])
    party.gain_item(geto[0], geto[1])
    party.craft_auto_equip(geto[0], freed) if party.respond_to?(:craft_auto_equip)
    party.add_craft_exp(recipe[:discipline], recipe[:exp])
  end
end
end

#==============================================================================
# ** Events: "Change Gold" decreases do nothing
#==============================================================================
class Game_Interpreter
  alias freecosts_command_125 command_125
  def command_125
    return if FreeCosts.on?(FreeCosts.opt(:FREE_EVENT_SOUL_COSTS)) && @params[0] == 1
    freecosts_command_125
  end
end
