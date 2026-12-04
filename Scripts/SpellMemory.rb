#==============================================================================
# ** Spell Memory for Cradle of Nightmare (RPG Maker VX Ace / RGSS3)
#------------------------------------------------------------------------------
#  This game only lets you use spells in combat that you've memorized
#  (Skill menu > "Memorize Spells"), and the number of memory slots is
#  limited. This script removes that limit in two ways (use either or both):
#
#  ALL_SPELLS_IN_BATTLE - every spell/skill you've learned shows up in
#                         combat, memorized or not.
#  UNLIMITED_SLOTS      - the Memorize Spells screen gets a slot for every
#                         spell you've learned, so you can memorize them all.
#                         Memorized spells still give their passive bonuses.
#
#  Not changed: spells that need a specific weapon type (mostly wands) still
#  need it, and costs still apply (unless you use the Free Skills script).
#
#  Works on its own; it doesn't need the other scripts.
#
#  Install: insert a new slot directly ABOVE "Main" (the very last script).
#==============================================================================

module SpellMemory
  # Settings can be changed in-game from the Mod Menu (falls back to the
  # values above when the menu isn't installed).
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # Set to false to turn this script off.
  ENABLED = true

  # Every learned spell/skill is usable in combat without memorizing it.
  ALL_SPELLS_IN_BATTLE = true

  # Enough memory slots for every learned spell.
  UNLIMITED_SLOTS = true

  # Actor IDs this applies to. Empty [] = everyone.
  ACTOR_IDS = []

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
