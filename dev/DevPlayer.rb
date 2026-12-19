#==============================================================================
# ** Developer Menu - Player                   Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#  Stat and level changes are saved with your game and can't be undone
#  except by setting them back by hand.
#
#  Stats and level
#    Level, every stat, full heal. Left/Right: -1/+1 (Shift 10), Enter:
#    type the value. The stat becomes exactly that with your current gear
#    and statuses (their bonuses are worked into the base); changing gear
#    afterwards changes it again as usual.
#
#  Statuses
#    Every status in the game, the hidden internal ones too. Enter adds or
#    removes it (forced, even if you'd normally resist it).
#
#  Meters
#    Sanity, Horror, Blight and Stumble. Left/Right: -1/+1 (Shift 10),
#    Enter: type the value. The game's own bars pick up the new value.
#
#  Learn every skill
#    Every named skill in the game, spells included.
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevPlayer
  PARAMS = ["Max HP", "Max MP", "ATK", "DEF", "MAT", "MDF", "AGI", "LUK"]
  METERS = [[23, "Sanity"], [31, "Horror"], [30, "Blight"], [33, "Stumble"]]

  def self.actor; $game_party.members[0]; end

  #--------------------------------------------------------------------------
  # * Stats
  #--------------------------------------------------------------------------
  def self.stat_rows
    a = actor
    rows = [["Level", a.level.to_s, nil, true, [:level]]]
    PARAMS.each_with_index { |n, i| rows << [n, a.param(i).to_s, nil, true, [:param, i]] }
    rows << ["Full heal (HP, MP, statuses)", "", DevMenu::ON_COLOR, true, [:heal]]
    rows
  end

  def self.value(k)
    k[0] == :level ? actor.level : actor.param(k[1])
  end

  def self.set_value(k, n)
    a = actor
    if k[0] == :level
      a.change_level([[n, 1].max, a.max_level].min, false)
    else
      # Gear and statuses multiply the base, so step the base until the
      # stat itself is the number asked for (or as close as the game allows).
      i = k[1]
      8.times do
        d = n - a.param(i)
        break if d == 0
        m = (a.param_rate(i) * a.param_buff_rate(i)) rescue 1.0
        step = m > 0 ? (d / m).round : d
        step = d > 0 ? 1 : -1 if step == 0
        before = a.param(i)
        a.add_param(i, step)
        break if a.param(i) == before   # capped
      end
    end
    a.refresh
  end

  def self.redo_rows(sc)
    fresh = stat_rows
    sc.list.shown.each_with_index { |r, i| r[1] = fresh.find { |f| f[4] == r[4] }[1] }
    sc.list.refresh
  end

  def self.stats
    step = lambda do |d|
      lambda do |row, sc|
        k = row[4]
        next if k[0] == :heal
        set_value(k, value(k) + d * (DevKeys.shift? ? 10 : 1))
        redo_rows(sc)
      end
    end
    DevMenu.pick("Stats and level: #{actor.name}", stat_rows, "Left/Right: -1/+1 (Shift 10). Enter: type the value. Set with your current gear and statuses counted in.",
      :left => step.call(-1), :right => step.call(1), :rows => lambda { stat_rows }) do |row, sc|
      k = row[4]
      if k[0] == :heal
        actor.recover_all
        DevMenu.note("Fully healed")
      else
        DevMenu.ask_number(row[0], value(k)) { |n| set_value(k, n) }
      end
    end
  end

  #--------------------------------------------------------------------------
  # * Statuses
  #--------------------------------------------------------------------------
  def self.state_rows
    a = actor
    $data_states.each_with_index.select { |st, _| st && !st.name.to_s.strip.empty? }.map do |st, id|
      name = DevMenu.state_name(id)
      ["#{'%03d' % id}  #{name}#{name != st.name ? "  (#{st.name})" : ''}", a.state?(id) ? "ON" : "", a.state?(id) ? DevMenu::ON_COLOR : nil, true, id]
    end
  end

  def self.states
    DevMenu.pick("Statuses: #{actor.name}", state_rows, "Type to search. Enter adds or removes the status (forced).") do |row, sc|
      id = row[4]
      a = actor
      if a.state?(id)
        a.remove_state(id)
      else
        a.add_new_state(id)
        a.reset_state_counts(id)
      end
      a.refresh
      on = a.state?(id)
      row[1] = on ? "ON" : ""
      row[2] = on ? DevMenu::ON_COLOR : nil
      sc.list.redraw_current
    end
  end

  #--------------------------------------------------------------------------
  # * Meters
  #--------------------------------------------------------------------------
  def self.meter_rows
    METERS.map { |v, n| [n, $game_variables[v].to_s, nil, true, v] }
  end

  def self.meters
    step = lambda do |d|
      lambda do |row, sc|
        v = row[4]
        $game_variables[v] = $game_variables[v].to_i + d * (DevKeys.shift? ? 10 : 1)
        row[1] = $game_variables[v].to_s
        sc.list.redraw_current
      end
    end
    DevMenu.pick("Meters", meter_rows, "Left/Right: -1/+1 (Shift 10). Enter: type the value.", :left => step.call(-1), :right => step.call(1)) do |row, sc|
      v = row[4]
      DevMenu.ask_number(row[0], $game_variables[v]) { |n| $game_variables[v] = n; row[1] = n.to_s }
    end
  end

  def self.learn_all
    a = actor
    n = 0
    $data_skills.each do |sk|
      next unless sk && !sk.name.to_s.strip.empty? && !a.skill_learn?(sk)
      a.learn_skill(sk.id)
      n += 1
    end
    DevMenu.note("Learned #{n} skills")
  end
end

DevMenu.add("Player", "Stats and level", "Level, every stat, full heal.") { DevPlayer.stats }
DevMenu.add("Player", "Statuses", "Add or remove any status, hidden ones too.") { DevPlayer.states }
DevMenu.add("Player", "Meters", "Sanity, Horror, Blight and Stumble.") { DevPlayer.meters }
DevMenu.add("Player", "Learn every skill", "Every named skill in the game, spells included.") { DevPlayer.learn_all }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
