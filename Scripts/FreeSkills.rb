#==============================================================================
# ** Free Skills                               Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Your skills, spells and abilities cost 0 MP and 0 TP. You can use
#    them even with empty MP/TP, and the cost shows as nothing in menus.
#
#    Only your party is affected; enemies still pay their costs. Other
#    costs (HP, souls, items, cooldowns) are unchanged.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module FreeSkills
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED   = true  # false = this script does nothing
  FREE_MP   = true  # skills cost no MP
  FREE_TP   = true  # skills cost no TP
  ACTOR_IDS = []    # who gets free skills; [] = whole party, 1 = Yue Qing

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  def self.applies?(actor)
    FreeSkills.opt(:ENABLED) && (ACTOR_IDS.empty? || ACTOR_IDS.include?(actor.id))
  end
end

class Game_Actor < Game_Battler
  #--------------------------------------------------------------------------
  # * MP cost: 0 (this is what the game checks, charges, and displays)
  #--------------------------------------------------------------------------
  alias freeskills_skill_mp_cost skill_mp_cost
  def skill_mp_cost(skill)
    return 0 if FreeSkills.opt(:FREE_MP) && FreeSkills.applies?(self)
    freeskills_skill_mp_cost(skill)
  end
  #--------------------------------------------------------------------------
  # * TP cost: 0
  #--------------------------------------------------------------------------
  alias freeskills_skill_tp_cost skill_tp_cost
  def skill_tp_cost(skill)
    return 0 if FreeSkills.opt(:FREE_TP) && FreeSkills.applies?(self)
    freeskills_skill_tp_cost(skill)
  end
end
