#==============================================================================
# ** Developer Menu - Spawn                    Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#  Story fights and common events often set switches as they go; starting
#  one out of order can skip or repeat story.
#
#  Start a battle
#    Any troop, by number or the enemies in it. It starts the way the
#    game's own "Battle Processing" command does (escaping and losing
#    allowed, so losing doesn't end the game). "No rewards" (on by
#    default) keeps souls, items and EXP from these fights out of your save.
#
#  Run a common event
#    Any common event by number or name, on the map, as the game would.
#
#  Give anything
#    Every item, weapon and armour, key items included, and souls. Enter
#    asks how many (a negative number takes them away).
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevSpawn
  @dev_battle = false
  class << self; attr_accessor :dev_battle; end

  def self.no_rewards?; DevMenu.get(:no_rewards, true); end

  # A one-off event that runs the game's own battle command.
  def self.run_commands(cmds)
    list = cmds.map { |code, params| RPG::EventCommand.new(code, 0, params) } + [RPG::EventCommand.new(0, 0, [])]
    @interp = Game_Interpreter.new
    @interp.setup(list, 0)
  end

  def self.update
    return unless @interp
    @interp.update
    @interp = nil unless @interp.running?
  end

  def self.troop_rows
    $data_troops.each_with_index.select { |t, _| t && !t.members.empty? }.map do |t, id|
      names = t.members.map { |m| $data_enemies[m.enemy_id] ? $data_enemies[m.enemy_id].name : "?" }
      counts = names.each_with_object(Hash.new(0)) { |n, h| h[n] += 1 }.map { |n, c| c > 1 ? "#{n} ×#{c}" : n }
      ["#{'%03d' % id}  #{counts.join(', ')}", t.name.to_s, nil, true, id]
    end
  end

  def self.battle_picker
    DevMenu.pick("Start a battle", troop_rows, "Type a number or an enemy's name. Enter starts the fight (losing won't end the game).") do |row, sc|
      id = row[4]
      DevMenu.later do
        DevSpawn.dev_battle = true
        DevSpawn.run_commands([[301, [0, id, true, true]]])
      end
      DevMenu.to_map
    end
  end

  def self.ce_rows
    $data_common_events.each_with_index.select { |ce, _| ce }.map do |ce, id|
      trig = ["", "autorun", "parallel"][ce.trigger]
      ["#{'%03d' % id}  #{ce.name}", trig.empty? ? "#{ce.list.size - 1} commands" : trig, nil, true, id]
    end
  end

  def self.ce_picker
    DevMenu.pick("Run a common event", ce_rows, "Type a number or name. Enter runs it on the map.") do |row, sc|
      id = row[4]
      DevMenu.later { $game_temp.reserve_common_event(id) }
      DevMenu.to_map
    end
  end

  def self.give_rows
    rows = [["Souls", $game_party.gold.to_s, DevMenu::ON_COLOR, true, [:gold]]]
    [[$data_items, "Item"], [$data_weapons, "Weapon"], [$data_armors, "Armour"]].each do |db, kind|
      db.each do |it|
        next unless it && !it.name.to_s.strip.empty?
        rows << ["#{kind} #{'%03d' % it.id}  #{it.name}#{it.is_a?(RPG::Item) && it.key_item? ? '  (key item)' : ''}", "have #{$game_party.item_number(it)}", nil, true, [:item, it]]
      end
    end
    rows
  end

  def self.give_picker
    DevMenu.pick("Give anything", give_rows, "Type to search. Enter: how many to give (negative takes away). Right/Left: +1/-1.",
      :right => lambda { |row, sc| give(row, 1); sc.list.redraw_current },
      :left => lambda { |row, sc| give(row, -1); sc.list.redraw_current }
    ) do |row, sc|
      DevMenu.ask_number(row[0].sub(/\A\w+ \d+  /, ""), row[4][0] == :gold ? 1000 : 1) { |n| give(row, n) }
    end
  end

  def self.give(row, n)
    if row[4][0] == :gold
      $game_party.gain_gold(n)
      row[1] = $game_party.gold.to_s
    else
      it = row[4][1]
      $game_party.gain_item(it, n)
      row[1] = "have #{$game_party.item_number(it)}"
    end
  end
end

#==============================================================================
# ** Running the battle command, and "no rewards"
#==============================================================================
class Scene_Map < Scene_Base
  alias devspawn_update update
  def update
    devspawn_update
    DevSpawn.update if SceneManager.scene.equal?(self)
  end
end

module BattleManager
  class << self
    alias devspawn_gain_gold gain_gold
    def gain_gold
      devspawn_gain_gold unless DevSpawn.dev_battle && DevSpawn.no_rewards?
    end

    alias devspawn_gain_drop_items gain_drop_items
    def gain_drop_items
      devspawn_gain_drop_items unless DevSpawn.dev_battle && DevSpawn.no_rewards?
    end

    alias devspawn_gain_exp gain_exp
    def gain_exp
      devspawn_gain_exp unless DevSpawn.dev_battle && DevSpawn.no_rewards?
    end

    alias devspawn_battle_end battle_end
    def battle_end(result)
      devspawn_battle_end(result)
    ensure
      DevSpawn.dev_battle = false
    end
  end
end

DevMenu.add("Move & spawn", "Start a battle", "Any troop by number or enemy name. Losing won't end the game.") { DevSpawn.battle_picker }
DevMenu.add("Move & spawn", "No rewards from those battles", "Souls, drops and EXP from battles started here don't count.", :get => lambda { DevSpawn.no_rewards? }) { DevMenu.set(:no_rewards, !DevSpawn.no_rewards?) }
DevMenu.add("Move & spawn", "Run a common event", "Any common event by number or name, run on the map.") { DevSpawn.ce_picker }
DevMenu.add("Move & spawn", "Give anything", "Every item, weapon and armour (key items too) and souls.") { DevSpawn.give_picker }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
