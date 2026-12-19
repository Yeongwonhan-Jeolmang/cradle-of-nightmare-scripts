#==============================================================================
# ** Developer Menu - Inspect                  Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#
#  Event inspector (Num 1)
#    The event you're facing (or standing on, or the nearest one): its id,
#    which page is active, and for every page each condition with whether
#    it holds right now, plus what the page does (transfers, switches it
#    sets, battles, common events). Answers "why won't this trigger?".
#
#  Tile info (Num 2, on/off)
#    A panel with the map, your x/y, region, terrain tag, which directions
#    you can walk, tile flags, and the events on your tile.
#
#  Battler inspector (Num . in battle)
#    Pauses the fight and shows any fighter's exact stats, action gauge,
#    casting, statuses with turns, buffs and the action it has queued.
#    Left/Right: next fighter. Num . or Esc: back to the fight.
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevInspect
  TRIGGERS = ["Action button", "Player touch", "Event touch", "Autorun", "Parallel"]
  YES = Color.new(140, 230, 140)
  NO  = Color.new(255, 130, 120)
  DIM = Color.new(170, 170, 170)

  #--------------------------------------------------------------------------
  # * Which event: in front of you, under you, else the nearest
  #--------------------------------------------------------------------------
  def self.target_event
    p = $game_player
    x2 = $game_map.round_x_with_direction(p.x, p.direction)
    y2 = $game_map.round_y_with_direction(p.y, p.direction)
    ev = $game_map.events_xy(x2, y2).first || $game_map.events_xy(p.x, p.y).first
    ev || $game_map.events.values.min_by { |e| (e.x - p.x).abs + (e.y - p.y).abs }
  end

  def self.onoff(v); v ? "ON" : "OFF"; end

  def self.cond_lines(ev, page)
    c = page.condition
    out = []
    if c.switch1_valid
      v = $game_switches[c.switch1_id]
      out << ["  Switch #{c.switch1_id} #{DevMenu.switch_name(c.switch1_id)} must be ON: now #{onoff(v)}", v ? YES : NO]
    end
    if c.switch2_valid
      v = $game_switches[c.switch2_id]
      out << ["  Switch #{c.switch2_id} #{DevMenu.switch_name(c.switch2_id)} must be ON: now #{onoff(v)}", v ? YES : NO]
    end
    if c.variable_valid
      v = $game_variables[c.variable_id]
      ok = v >= c.variable_value
      out << ["  Variable #{c.variable_id} #{DevMenu.variable_name(c.variable_id)} must be >= #{c.variable_value}: now #{v}", ok ? YES : NO]
    end
    if c.self_switch_valid
      v = $game_self_switches[[ev.instance_variable_get(:@map_id) || $game_map.map_id, ev.id, c.self_switch_ch]]
      out << ["  Self switch #{c.self_switch_ch} must be ON: now #{onoff(v)}", v ? YES : NO]
    end
    if c.item_valid
      it = $data_items[c.item_id]
      n = it ? $game_party.item_number(it) : 0
      out << ["  Item #{it ? it.name : c.item_id} in the bag: have #{n}", n > 0 ? YES : NO]
    end
    if c.actor_valid
      a = $game_actors[c.actor_id]
      inp = $game_party.members.include?(a)
      out << ["  Actor #{a ? a.name : c.actor_id} in the party: #{inp ? 'yes' : 'no'}", inp ? YES : NO]
    end
    out << ["  No conditions", DIM] if out.empty?
    out
  end

  # What a page does, in a few words per command worth knowing.
  def self.does(list)
    out = []
    msgs = 0
    (list || []).each do |cmd|
      p = cmd.parameters
      case cmd.code
      when 101 then msgs += 1
      when 201 then out << (p[0] == 0 ? "Transfer to #{p[1]} #{DevMenu.map_name(p[1])} (#{p[2]}, #{p[3]})" : "Transfer (map from variables)")
      when 121 then out << "Switch #{p[0]}#{p[1] != p[0] ? "-#{p[1]}" : ''} #{p[2] == 0 ? 'ON' : 'OFF'}"
      when 122 then out << "Variable #{p[0]}#{p[1] != p[0] ? "-#{p[1]}" : ''} #{['=', '+=', '-=', '*=', '/=', '%='][p[2]]} ..."
      when 123 then out << "Self switch #{p[0]} #{p[1] == 0 ? 'ON' : 'OFF'}"
      when 117 then out << "Common event #{p[0]} #{($data_common_events[p[0]].name rescue '')}"
      when 301 then out << (p[0] == 0 ? "Battle: troop #{p[1]}" : "Battle")
      when 355 then out << "Script: #{p[0].to_s[0, 40]}"
      end
    end
    out.uniq!
    out.unshift("#{msgs} message#{msgs == 1 ? '' : 's'}") if msgs > 0
    out
  end

  def self.event_lines(ev)
    return [["No event on this map.", DIM]] unless ev
    rpg = ev.instance_variable_get(:@event)
    cur = ev.instance_variable_get(:@page)
    pages = rpg.pages
    active = pages.index(cur)
    l = []
    l << ["Event #{ev.id} \"#{rpg.name}\" at (#{ev.x}, #{ev.y})   map #{$game_map.map_id} #{DevMenu.map_name($game_map.map_id)}", nil]
    l << ["Active page: #{active ? active + 1 : 'none (the event is hidden)'} of #{pages.size}", active ? YES : NO]
    l << ["Position on screen: #{ev.screen_x}, #{ev.screen_y}   moving: #{ev.moving? ? 'yes' : 'no'}   through: #{ev.through ? 'yes' : 'no'}", DIM]
    pages.each_with_index.to_a.reverse.each do |pg, i|
      met = (ev.send(:conditions_met?, pg) rescue nil)
      head = "Page #{i + 1}#{i == active ? '  (ACTIVE)' : ''}  trigger: #{TRIGGERS[pg.trigger]}  "
      head += met.nil? ? "" : (met ? "conditions met" : "conditions NOT met")
      l << ["", nil]
      l << [head, i == active ? YES : (met ? nil : DIM)]
      l.concat(cond_lines(ev, pg))
      g = pg.graphic
      l << ["  Graphic: #{g.character_name.to_s.empty? ? (g.tile_id > 0 ? "tile #{g.tile_id}" : 'none') : "#{g.character_name} [#{g.character_index}]"}", DIM]
      does(pg.list).first(8).each { |d| l << ["  » #{d}", DIM] }
    end
    l << ["", nil]
    l << ["Pages are checked from the last to the first; the first one whose conditions hold is the active one.", DIM]
    l
  end

  def self.inspect_event
    ev = target_event
    DevMenu.text("Event inspector", lambda { event_lines(ev) }, "Up/Down scroll. Esc closes. Conditions show what holds right now.")
  end

  #--------------------------------------------------------------------------
  # * Tile info panel
  #--------------------------------------------------------------------------
  def self.tile_lines
    p = $game_player
    x, y = p.x, p.y
    m = $game_map
    dirs = { 8 => "up", 2 => "down", 4 => "left", 6 => "right" }.select { |d, _| m.passable?(x, y, d) }.map { |_, n| n }
    flags = []
    flags << "bush" if m.bush?(x, y)
    flags << "ladder" if m.ladder?(x, y)
    flags << "counter" if m.counter?(x, y)
    flags << "damage floor" if m.damage_floor?(x, y)
    evs = m.events_xy(x, y).map(&:id)
    [
      ["Map #{m.map_id} #{DevMenu.map_name(m.map_id)}", nil],
      ["x #{x}, y #{y}   facing #{{ 2 => 'down', 4 => 'left', 6 => 'right', 8 => 'up' }[p.direction]}", nil],
      ["Region #{m.region_id(x, y)}   terrain tag #{m.terrain_tag(x, y)}", nil],
      ["Can walk: #{dirs.empty? ? 'nowhere' : dirs.join(', ')}", dirs.empty? ? NO : nil],
      ["Tile: #{flags.empty? ? 'plain' : flags.join(', ')}", DIM],
      ["Events here: #{evs.empty? ? 'none' : evs.join(', ')}", DIM],
    ]
  end

  def self.tile_on?;  DevMenu.get(:tile_info, false); end
  def self.toggle_tile
    DevMenu.set(:tile_info, !tile_on?)
    DevMenu.note("Tile info: #{tile_on? ? 'ON' : 'OFF'}")
  end

  #--------------------------------------------------------------------------
  # * Battler inspector
  #--------------------------------------------------------------------------
  PARAMS  = ["Max HP", "Max MP", "ATK", "DEF", "MAT", "MDF", "AGI", "LUK"]
  XPARAMS = ["Hit", "Evasion", "Critical", "Crit evasion", "Magic evasion", "Magic reflect", "Counter", "HP regen", "MP regen", "TP regen"]

  def self.battlers
    ($game_party.battle_members + $game_troop.members).select(&:exist?)
  end

  def self.battler_lines(b)
    l = []
    l << ["#{b.name}  (#{b.actor? ? 'party' : "enemy #{b.enemy_id}"})#{b.dead? ? '  DEAD' : ''}", b.actor? ? YES : NO]
    l << ["HP #{b.hp}/#{b.mhp}   MP #{b.mp}/#{b.mmp}   TP #{b.tp.to_i}", nil]
    l << [PARAMS.each_with_index.map { |n, i| "#{n} #{b.param(i)}" }.drop(2).join("   "), nil]
    l << [XPARAMS.first(7).each_with_index.map { |n, i| "#{n} #{(b.xparam(i) * 100).round}%" }.join("   "), DIM]
    if b.respond_to?(:ap) && defined?(ATB)
      rate = (b.ap_gain_point rescue 0)
      l << ["Action gauge #{b.ap.to_i}/#{ATB::MAX_AP}   +#{rate.round(1)} a frame   #{b.respond_to?(:chanting?) && b.chanting? ? "casting #{b.instance_variable_get(:@chant_count).to_i}/#{b.instance_variable_get(:@max_chant_count).to_i}" : ''}", nil]
    end
    act = b.current_action
    l << ["Next action: #{act && act.item ? act.item.name : '—'}#{act && act.item && act.target_index >= 0 ? " → target #{act.target_index}" : ''}", nil]
    turns = b.instance_variable_get(:@state_turns) || {}
    l << ["States:", nil]
    if b.states.empty?
      l << ["  none", DIM]
    else
      b.states.each { |st| l << ["  #{st.id} #{DevMenu.state_name(st.id)}   #{turns[st.id] ? "#{turns[st.id]} turns left" : 'until removed'}", nil] }
    end
    buffs = b.instance_variable_get(:@buffs) || []
    bt = b.instance_variable_get(:@buff_turns) || {}
    bl = buffs.each_with_index.select { |lv, _| lv.to_i != 0 }.map { |lv, i| "#{PARAMS[i]} #{lv > 0 ? '+' : ''}#{lv * 15}% (#{bt[i].to_i} turns)" }
    l << ["Buffs: #{bl.empty? ? 'none' : bl.join(', ')}", nil]
    l
  end
end

#==============================================================================
# ** The battler inspector: a window over the fight, which waits meanwhile
#==============================================================================
class Window_DevBattler < Window_DevText
  def initialize
    super(40, 40, Graphics.width - 80, Graphics.height - 80)
    self.z = 950
    self.back_opacity = 230
    @i = 0
    show
  end

  def show
    list = DevInspect.battlers
    @i %= [list.size, 1].max
    b = list[@i]
    lines = b ? DevInspect.battler_lines(b) : ["No fighters."]
    lines += ["", ["Left/Right: next fighter (#{@i + 1}/#{list.size})   Num . or Esc: back to the fight", DevInspect::DIM]]
    self.lines = lines
  end

  def step(d)
    @i += d
    show
  end
end

class Scene_Battle < Scene_Base
  alias devinspect_update update
  def update
    return dev_battler_update if @dev_battler
    devinspect_update
  end

  def dev_open_battler
    @dev_battler = Window_DevBattler.new
  end

  def dev_battler_update
    Graphics.update
    Input.update
    DevMenu.tick_note
    if DevKeys.trigger?(0x6E) || DevKeys.trigger?(DevKeys::ESC) || Input.trigger?(:B)
      @dev_battler.dispose
      @dev_battler = nil
      return
    end
    @dev_battler.step(1) if Input.repeat?(:RIGHT)
    @dev_battler.step(-1) if Input.repeat?(:LEFT)
    @dev_battler.scroll(1) if Input.repeat?(:DOWN)
    @dev_battler.scroll(-1) if Input.repeat?(:UP)
  end

  alias devinspect_terminate terminate
  def terminate
    @dev_battler.dispose if @dev_battler
    @dev_battler = nil
    devinspect_terminate
  end
end

DevMenu.panel(:tile, :bottom_left, 6, lambda { DevInspect.tile_on? }) { DevInspect.tile_lines }

DevMenu.add("Inspect", "Event inspector", "The event you're facing: its pages, which one is active, and each condition with whether it holds now.", :key => 0x61) { DevInspect.inspect_event }
DevMenu.add("Inspect", "Tile info", "Panel with map, x/y, region, terrain tag, where you can walk and the events on your tile.", :key => 0x62, :get => lambda { DevInspect.tile_on? }) { DevInspect.toggle_tile }
DevMenu.add("Inspect", "Battler inspector", "In battle: pauses the fight and shows any fighter's exact stats, gauge, states and buffs.", :key => 0x6E, :where => :battle) { s = SceneManager.scene; s.dev_open_battler if s.is_a?(Scene_Battle) && !s.instance_variable_get(:@dev_battler) }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
