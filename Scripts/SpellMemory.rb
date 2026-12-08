#==============================================================================
# ** Spell Memory                              Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    This game only lets you use spells in combat that you've memorized
#    (Skill menu > "Memorize Spells"), and memory slots are limited. This
#    script removes that limit in two ways (use either or both):
#
#    - ALL_SPELLS_IN_BATTLE: every spell or skill you've learned shows up
#      in combat, memorized or not.
#    - UNLIMITED_SLOTS: the Memorize Spells screen gets a slot for every
#      spell you've learned, so you can memorize them all. Memorized
#      spells still give their passive bonuses.
#
#  NOT CHANGED
#    Spells that need a specific weapon type (mostly wands) still need it,
#    and costs still apply (unless you use Free Skills).
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module SpellMemory
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED              = true  # false = this script does nothing
  ALL_SPELLS_IN_BATTLE = true  # every learned spell is usable in combat
  UNLIMITED_SLOTS      = true  # a memory slot for every learned spell
  ACTOR_IDS            = []    # who it applies to; [] = everyone

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  def self.applies?(actor)
    SpellMemory.opt(:ENABLED) && (ACTOR_IDS.empty? || ACTOR_IDS.include?(actor.id))
  end
end

class Game_Actor < Game_Battler
  #--------------------------------------------------------------------------
  # * Spells available in battle: all learned ones
  #   (the memory script adds the "always available" ones on top, so those
  #   are left out here to avoid listing them twice)
  #--------------------------------------------------------------------------
  alias spellmemory_equipped_skills equipped_skills
  def equipped_skills
    if SpellMemory.opt(:ALL_SPELLS_IN_BATTLE) && SpellMemory.applies?(self)
      return all_skills.collect { |id| $data_skills[id] }.compact.reject do |s|
        s.non_equip_skill
      end
    end
    spellmemory_equipped_skills
  end
  #--------------------------------------------------------------------------
  # * Memory slots: at least one per learned spell
  #--------------------------------------------------------------------------
  alias spellmemory_skill_slots skill_slots
  def skill_slots
    base = spellmemory_skill_slots
    return base unless SpellMemory.opt(:UNLIMITED_SLOTS) && SpellMemory.applies?(self)
    return base unless @skills
    [base, spellmemory_learned_count].max
  end

  def spellmemory_learned_count
    all_skills.count do |id|
      s = $data_skills[id]
      s && !s.non_equip_skill
    end
  end
end
