#==============================================================================
# ** Always Escape                             Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Choosing Escape in a battle always works, instead of failing at random.
#
#    Only where the game already lets you run: fights where Escape is
#    greyed out (bosses, story fights) and the "No retreat" status still
#    keep you there, so nothing the story needs is skipped. A successful
#    escape is the game's own, so whatever the game does after you run
#    away (the enemy on the map, events after the fight) happens as usual.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional. No hotkey: switch it in the Mod Menu or with ENABLED below.
#
#==============================================================================

module AlwaysEscape
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED = true  # false = escaping can fail, as in the normal game

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # On, and the game allows running from this fight right now.
  def self.active?
    opt(:ENABLED) && BattleManager.can_escape?
  end
end

class << BattleManager
  #--------------------------------------------------------------------------
  # * The chance to escape is worked out again before each try (by the
  #   game's escape script), so it's set to a sure thing here. rand is
  #   always below 1.0, so the game's own "rand < chance" check succeeds.
  #--------------------------------------------------------------------------
  alias alwaysescape_make_escape_ratio make_escape_ratio
  def make_escape_ratio
    alwaysescape_make_escape_ratio
    @escape_ratio = 1.0 if AlwaysEscape.active?
  end

  #--------------------------------------------------------------------------
  # * Also set it right before the try, for a game without that script
  #   (the default only works the chance out once, when the fight starts).
  #--------------------------------------------------------------------------
  alias alwaysescape_process_escape process_escape
  def process_escape
    @escape_ratio = 1.0 if AlwaysEscape.active?
    alwaysescape_process_escape
  end
end
