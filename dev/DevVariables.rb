#==============================================================================
# ** Developer Menu - Switches & variables     Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#  Flipping story switches can skip events or lock quests for good.
#
#  Browser (Num 5)
#    Every switch and variable with the game's own name. Type to search
#    (a name, or "s12" / "v23"). Enter: flip a switch / type a variable's
#    value. Left/Right: variable -1/+1 (Shift: 10). Delete: variable to 0.
#    Insert: pin to the watch list.
#
#  Watch list (Num 6, on/off)
#    Pinned switches and variables in a corner panel; one that just
#    changed lights up for a second.
#
#  Change log
#    Every switch, variable and self switch change while you play, newest
#    first, with the event or common event that made it.
#
#  Snapshot (Num 7) and compare (Num 8)
#    Take a snapshot, play a bit, then list everything that changed:
#    switches, variables, self switches, items, souls, where you are.
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevVariables
  LOG_SIZE = 400
  FLASH = Color.new(255, 230, 120)
  @log = []
  $dev_var_src = nil   # what's running now (a global: it's set around every event command)
  @watch_seen = {}
  class << self; attr_reader :log; end
  def self.src; $dev_var_src; end
  def self.src=(v); $dev_var_src = v; end

  def self.logging?; DevMenu.get(:log_changes, true); end

  #--------------------------------------------------------------------------
  # * Change log
  #--------------------------------------------------------------------------
  def self.record(kind, id, old, new)
    @log.unshift([Graphics.frame_count, kind, id, old, new, $dev_var_src, ($game_map.map_id rescue 0)])
    @log.pop while @log.size > LOG_SIZE
    @changed_at = Graphics.frame_count
  end

  def self.src_name(s)
    return "a script or mod" unless s
    s[0] == :ce ? "common event #{s[1]} #{($data_common_events[s[1]].name rescue '')}" : "event #{s[1]} on map #{s[2]}"
  end

  def self.log_lines
    return [["Nothing has changed yet#{logging? ? '' : ' (the change log is off)'}.", DevInspect_DIM]] if @log.empty?
    @log.map do |f, kind, id, old, new, src, map|
      secs = ((Graphics.frame_count - f) / 60.0).round
      what = case kind
             when :s  then "Switch #{id} #{DevMenu.switch_name(id)}: #{old ? 'ON' : 'OFF'} → #{new ? 'ON' : 'OFF'}"
             when :v  then "Variable #{id} #{DevMenu.variable_name(id)}: #{old.inspect} → #{new.inspect}"
             when :ss then "Self switch #{id[2]} of event #{id[1]} (map #{id[0]}): #{old ? 'ON' : 'OFF'} → #{new ? 'ON' : 'OFF'}"
             end
      "#{secs}s ago  #{what}   by #{src_name(src)}"
    end
  end
  DevInspect_DIM = Color.new(170, 170, 170)

  # Common event lists, to tell a common event apart from a map event.
  def self.ce_of(list)
    @ce_lists ||= begin
      h = {}
      $data_common_events.each { |ce| h[ce.list.object_id] = ce.id if ce }
      h
    end
    @ce_lists[list.object_id]
  end

  #--------------------------------------------------------------------------
  # * Browser
  #--------------------------------------------------------------------------
  def self.row_for(kind, id)
    if kind == :s
      v = $game_switches[id]
      ["S#{'%04d' % id}  #{DevMenu.switch_name(id)}", v ? "ON" : "OFF", v ? DevMenu::ON_COLOR : nil, true, [:s, id]]
    else
      ["V#{'%04d' % id}  #{DevMenu.variable_name(id)}", $game_variables[id].inspect, nil, true, [:v, id]]
    end
  end

  def self.refresh_row(row)
    fresh = row_for(*row[4])
    row[0, 4] = fresh[0, 4]
  end

  def self.browser
    rows = []
    (1...$data_system.switches.size).each { |i| rows << row_for(:s, i) }
    (1...$data_system.variables.size).each { |i| rows << row_for(:v, i) }
    nudge = lambda do |d|
      lambda do |row, sc|
        kind, id = row[4]
        return unless kind == :v
        step = DevKeys.shift? ? 10 : 1
        $game_variables[id] = $game_variables[id].to_i + d * step
        refresh_row(row)
        sc.list.redraw_current
        $game_map.need_refresh = true
      end
    end
    DevMenu.pick("Switches & variables", rows,
      "Type to search. Enter: flip / set value. Left/Right: -1/+1 (Shift 10). Del: 0. Ins: pin to watch list.",
      :left => nudge.call(-1), :right => nudge.call(1),
      :zero => lambda { |row, sc| next unless row[4][0] == :v; $game_variables[row[4][1]] = 0; refresh_row(row); sc.list.redraw_current; $game_map.need_refresh = true },
      :extra => lambda { |row, sc| toggle_watch(row[4]); DevMenu.note("#{watching?(row[4]) ? 'Pinned' : 'Unpinned'} #{row[4][0] == :s ? 'switch' : 'variable'} #{row[4][1]}") }
    ) do |row, sc|
      kind, id = row[4]
      if kind == :s
        $game_switches[id] = !$game_switches[id]
        refresh_row(row)
        sc.list.redraw_current
        $game_map.need_refresh = true
      else
        DevMenu.ask_number("Variable #{id} #{DevMenu.variable_name(id)}", $game_variables[id]) do |n|
          $game_variables[id] = n
          refresh_row(row)
          $game_map.need_refresh = true
        end
      end
    end
  end

  #--------------------------------------------------------------------------
  # * Watch list
  #--------------------------------------------------------------------------
  def self.watch;  DevMenu.get(:watch, []); end
  def self.watching?(k); watch.include?(k); end

  def self.toggle_watch(k)
    w = watch.dup
    w.include?(k) ? w.delete(k) : w << k
    DevMenu.set(:watch, w)
  end

  def self.watch_on?; DevMenu.get(:watch_on, false); end

  def self.watch_lines
    w = watch
    return [["Watch list is empty: Insert on a switch", nil], ["or variable in the browser (Num 5).", nil]] if w.empty?
    now = Graphics.frame_count
    w.map do |kind, id|
      v = kind == :s ? $game_switches[id] : $game_variables[id]
      seen = @watch_seen[[kind, id]]
      if seen.nil? || seen[0] != v
        @watch_seen[[kind, id]] = [v, seen ? now : -999]
        seen = @watch_seen[[kind, id]]
      end
      txt = kind == :s ? "S#{id} #{DevMenu.switch_name(id)[0, 22]}: #{v ? 'ON' : 'OFF'}" : "V#{id} #{DevMenu.variable_name(id)[0, 22]}: #{v.inspect}"
      [txt, now - seen[1] < 60 ? FLASH : nil]
    end
  end

  #--------------------------------------------------------------------------
  # * Snapshot and compare
  #--------------------------------------------------------------------------
  def self.take_snapshot
    @snap = {
      :s => $game_switches.instance_variable_get(:@data).dup,
      :v => $game_variables.instance_variable_get(:@data).dup,
      :ss => $game_self_switches.instance_variable_get(:@data).dup,
      :items => [$game_party.instance_variable_get(:@items).dup, $game_party.instance_variable_get(:@weapons).dup, $game_party.instance_variable_get(:@armors).dup],
      :gold => $game_party.gold,
      :where => [$game_map.map_id, $game_player.x, $game_player.y],
      :frame => Graphics.frame_count,
    }
    DevMenu.note("Snapshot taken")
  end

  def self.compare_lines
    return [["No snapshot yet: Num 7 takes one.", nil]] unless @snap
    l = [["Changes since the snapshot (#{((Graphics.frame_count - @snap[:frame]) / 60.0).round}s ago):", nil]]
    s0, s1 = @snap[:s], $game_switches.instance_variable_get(:@data)
    [s0.size, s1.size].max.times { |i| l << ["Switch #{i} #{DevMenu.switch_name(i)}: #{s0[i] ? 'ON' : 'OFF'} → #{s1[i] ? 'ON' : 'OFF'}", nil] if !!s0[i] != !!s1[i] }
    v0, v1 = @snap[:v], $game_variables.instance_variable_get(:@data)
    [v0.size, v1.size].max.times { |i| l << ["Variable #{i} #{DevMenu.variable_name(i)}: #{(v0[i] || 0).inspect} → #{(v1[i] || 0).inspect}", nil] if (v0[i] || 0) != (v1[i] || 0) }
    a, b = @snap[:ss], $game_self_switches.instance_variable_get(:@data)
    (a.keys | b.keys).sort_by(&:inspect).each { |k| l << ["Self switch #{k[2]} of event #{k[1]} on map #{k[0]}: #{a[k] ? 'ON' : 'OFF'} → #{b[k] ? 'ON' : 'OFF'}", nil] if !!a[k] != !!b[k] }
    now = [$game_party.instance_variable_get(:@items), $game_party.instance_variable_get(:@weapons), $game_party.instance_variable_get(:@armors)]
    [$data_items, $data_weapons, $data_armors].each_with_index do |db, k|
      (@snap[:items][k].keys | now[k].keys).each do |id|
        x, y = @snap[:items][k][id].to_i, now[k][id].to_i
        l << ["#{db[id] ? db[id].name : id}: #{x} → #{y}", nil] if x != y
      end
    end
    l << ["Souls: #{@snap[:gold]} → #{$game_party.gold}", nil] if @snap[:gold] != $game_party.gold
    w = [$game_map.map_id, $game_player.x, $game_player.y]
    l << ["Position: map #{@snap[:where][0]} (#{@snap[:where][1]}, #{@snap[:where][2]}) → map #{w[0]} (#{w[1]}, #{w[2]})", nil] if w != @snap[:where]
    l << ["Nothing changed.", nil] if l.size == 1
    l
  end
end

#==============================================================================
# ** Recording changes (cheap: one comparison when nothing is logged)
#==============================================================================
class Game_Switches
  alias devvars_set []=
  def []=(id, value)
    if DevVariables.logging?
      old = @data[id]
      devvars_set(id, value)
      DevVariables.record(:s, id, !!old, !!@data[id]) if !!old != !!@data[id]
    else
      devvars_set(id, value)
    end
  end
end

class Game_Variables
  alias devvars_set []=
  def []=(id, value)
    if DevVariables.logging?
      old = @data[id] || 0
      devvars_set(id, value)
      DevVariables.record(:v, id, old, @data[id] || 0) if old != (@data[id] || 0)
    else
      devvars_set(id, value)
    end
  end
end

class Game_SelfSwitches
  alias devvars_set []=
  def []=(key, value)
    if DevVariables.logging?
      old = @data[key]
      devvars_set(key, value)
      DevVariables.record(:ss, key, !!old, !!@data[key]) if !!old != !!@data[key]
    else
      devvars_set(key, value)
    end
  end
end

# Who is running: the event or common event behind each command.
class Game_Interpreter
  alias devvars_setup setup
  def setup(list, event_id = 0)
    devvars_setup(list, event_id)
    ce = DevVariables.ce_of(list)
    @dev_src = ce ? [:ce, ce] : (event_id > 0 ? [:ev, event_id, @map_id] : nil)
  end

  alias devvars_execute_command execute_command
  def execute_command
    prev = $dev_var_src
    $dev_var_src = @dev_src
    devvars_execute_command
  ensure
    $dev_var_src = prev
  end
end

DevMenu.panel(:watch, :top_right, 5, lambda { DevVariables.watch_on? }) { DevVariables.watch_lines }

DevMenu.add("Switches & variables", "Switch & variable browser", "Every switch and variable with its name. Search, flip, set; Insert pins one to the watch list.", :key => 0x65) { DevVariables.browser }
DevMenu.add("Switches & variables", "Watch list", "Corner panel with the pinned switches and variables; a change lights up.", :key => 0x66, :get => lambda { DevVariables.watch_on? }) { DevMenu.set(:watch_on, !DevVariables.watch_on?); DevMenu.note("Watch list: #{DevVariables.watch_on? ? 'ON' : 'OFF'}") }
DevMenu.add("Switches & variables", "Change log", "Every switch, variable and self switch change, newest first, with what changed it.") { DevMenu.text("Change log", lambda { DevVariables.log_lines }, "Newest first. Esc closes.", 30) }
DevMenu.add("Switches & variables", "Record changes", "Keep the change log (costs almost nothing).", :get => lambda { DevVariables.logging? }) { DevMenu.set(:log_changes, !DevVariables.logging?) }
DevMenu.add("Switches & variables", "Take a snapshot", "Remember every switch, variable, self switch, item, souls and position now.", :key => 0x67) { DevVariables.take_snapshot }
DevMenu.add("Switches & variables", "Compare with the snapshot", "Everything that changed since the snapshot.", :key => 0x68) { DevMenu.text("Since the snapshot", lambda { DevVariables.compare_lines }) }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
