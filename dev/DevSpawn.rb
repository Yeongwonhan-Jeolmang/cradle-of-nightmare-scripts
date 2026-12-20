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
#    "Their own music and background" (on by default) plays the fight with
#    the music and battle background it has in the game: found by reading
#    the map events and common events that start it (the music set right
#    before it, or for its map; the background set right before it, or the
#    one its map sets when you enter it, or the map's own, or else that
#    map's view blurred, as the game does). Your current
#    music and background settings come back after the fight.
#    "Keep the story as it was" (on by default): everything the fight's own
#    events change on the way (switches, variables, self switches, the
#    party, key items) is put back when it ends, and nothing it queued runs
#    afterwards, so beating a boss here counts as never having fought it.
#    Items you used up stay used. The first
#    fight after starting the game reads every map once, which can take a
#    few seconds.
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
  def self.own_setting?; DevMenu.get(:own_setting, true); end
  def self.keep_story?; DevMenu.get(:keep_story, true); end

  #--------------------------------------------------------------------------
  # Keep the story as it was: the fight's own events (and the common events
  # and skills they run) set switches and variables while it's on, and some
  # change the party or hand over key items. All of that is put back when
  # the fight ends, as if it never happened. Items you used up stay used.
  #--------------------------------------------------------------------------
  def self.save_story
    @story = nil
    return unless keep_story?
    keys = {}
    $data_items.each { |it| keys[it.id] = $game_party.item_number(it) if it && it.key_item? }
    data = [$game_switches, $game_variables, $game_self_switches].map { |o| o.instance_variable_get(:@data) } + [$game_party.instance_variable_get(:@actors)]
    data = (Marshal.load(Marshal.dump(data)) rescue data.map { |d| d.dup })
    queue = [$game_temp.instance_variable_get(:@common_event_id), ($game_temp.instance_variable_get(:@reserved_common_events) || []).dup]
    @story = data + [keys, queue]
  end

  def self.restore_story
    return unless @story
    sw, var, self_sw, actors, keys, queue = @story
    @story = nil
    $game_switches.instance_variable_set(:@data, sw)
    $game_variables.instance_variable_set(:@data, var)
    $game_self_switches.instance_variable_set(:@data, self_sw)
    if $game_party.instance_variable_get(:@actors) != actors
      $game_party.instance_variable_set(:@actors, actors)
      $game_player.refresh
    end
    $data_items.each do |it|
      next unless it && it.key_item?
      extra = $game_party.item_number(it) - (keys[it.id] || 0)
      $game_party.lose_item(it, extra) if extra > 0
    end
    # nothing the fight queued runs on the map afterwards (the game queues
    # several common events at once, so the whole queue goes back)
    $game_temp.instance_variable_set(:@common_event_id, queue[0])
    $game_temp.instance_variable_set(:@reserved_common_events, queue[1]) if $game_temp.instance_variable_get(:@reserved_common_events)
    $game_map.need_refresh = true
  end

  #--------------------------------------------------------------------------
  # Where the game fights each troop: { troop id => { :map, :x, :y, :bgm,
  # :own (music set by that fight itself), :bb ([back1, back2] or nil) } }
  #--------------------------------------------------------------------------
  def self.homes
    return @homes if @homes
    @homes = {}
    infos = load_data("Data/MapInfos.rvdata2") rescue {}
    infos.keys.sort.each do |mid|
      map = load_data(sprintf("Data/Map%03d.rvdata2", mid)) rescue next
      # Music and background set for the whole map, by an event that doesn't
      # start a fight itself (most maps set their battle background from a
      # parallel event when you enter; those come first).
      zone = zone_bb = nil
      pages = map.events.keys.sort.map { |eid| map.events[eid].pages }.flatten.reject { |pg| pg.list.any? { |c| c.code == 301 } }
      pages.sort_by { |pg| [3, 4].include?(pg.trigger) ? 0 : 1 }.each do |pg|
        c = pg.list.find { |x| x.code == 132 }
        zone ||= c.parameters[0] if c
        c = pg.list.find { |x| x.code == 283 }
        zone_bb ||= c.parameters[0, 2] if c
      end
      own_bb = zone_bb || (map.specify_battleback ? [map.battleback1_name, map.battleback2_name] : nil)
      map.events.keys.sort.each do |eid|
        ev = map.events[eid]
        ev.pages.each do |pg|
          pg.list.each_with_index do |c, i|
            next unless c.code == 301 && c.parameters[0] == 0
            bgm = set_before(pg.list, i, 132)
            bb = set_before(pg.list, i, 283)
            add_home(c.parameters[1], :map => mid, :x => ev.x, :y => ev.y, :own => !!bgm, :unused => unused_map?(mid),
              :bgm => bgm ? bgm.parameters[0] : zone, :bb => bb ? bb.parameters[0, 2] : own_bb)
          end
        end
      end
      map.encounter_list.each do |enc|
        add_home(enc.troop_id, :map => mid, :x => map.width / 2, :y => map.height / 2, :own => false, :bgm => zone, :bb => own_bb, :random => true, :unused => unused_map?(mid))
      end
    end
    $data_common_events.each do |ce|
      next unless ce
      ce.list.each_with_index do |c, i|
        next unless c.code == 301 && c.parameters[0] == 0
        bgm = set_before(ce.list, i, 132)
        bb = set_before(ce.list, i, 283)
        add_home(c.parameters[1], :map => nil, :own => !!bgm, :bgm => bgm && bgm.parameters[0], :bb => bb && bb.parameters[0, 2], :ce => true)
      end
    end
    @homes
  end

  # The last command with this code before list[i], looking inside the
  # common events called on the way too (bosses often set their music in one).
  def self.set_before(list, i, code, depth = 0)
    list[0, i].reverse_each do |c|
      return c if c.code == code
      if c.code == 117 && depth < 3 && (ce = $data_common_events[c.parameters[0]])
        found = set_before(ce.list, ce.list.size, code, depth + 1)
        return found if found
      end
    end
    nil
  end

  # The developers' test maps (the warp list's "unused" ones, if Dev Warp is
  # installed; map 1 otherwise) count only when there's nothing else.
  def self.unused_map?(mid)
    defined?(DevWarp::UNUSED) ? DevWarp::UNUSED.include?(mid) : mid == 1
  end

  # A fight with its own music wins (that's the boss version); then a fight
  # placed by an event; then a random encounter; then a common event. Test
  # maps come last.
  def self.add_home(id, h)
    old = @homes[id]
    rank = lambda { |x| (x[:unused] ? 0 : 10) + (x[:own] ? 3 : x[:ce] ? 0 : x[:random] ? 1 : 2) }
    @homes[id] = h if !old || rank.call(h) > rank.call(old)
  end

  def self.home_name(id)
    h = homes[id]
    return nil unless h && h[:map]
    info = (load_data("Data/MapInfos.rvdata2") rescue {})[h[:map]]
    info ? info.name : "map #{h[:map]}"
  end

  # Set the fight's music and background, keeping the current ones to put back.
  def self.prepare(id)
    @restore = nil
    @render = nil
    return unless own_setting?
    h = homes[id]
    return unless h
    @restore = [$game_system.instance_variable_get(:@battle_bgm),
                $game_map.instance_variable_get(:@battleback1_name), $game_map.instance_variable_get(:@battleback2_name)]
    $game_system.battle_bgm = h[:bgm] if h[:bgm]
    if h[:bb]
      $game_map.change_battleback(h[:bb][0], h[:bb][1])
    elsif h[:map] && h[:map] != $game_map.map_id
      # that map's view, blurred: the game's own background for maps without one
      $game_map.instance_variable_set(:@battleback1_name, nil)
      $game_map.instance_variable_set(:@battleback2_name, nil)
      @render = h
    end
  end

  def self.restore
    if @restore
      $game_system.instance_variable_set(:@battle_bgm, @restore[0])
      $game_map.instance_variable_set(:@battleback1_name, @restore[1])
      $game_map.instance_variable_set(:@battleback2_name, @restore[2])
    end
    @restore = nil
    @render = nil
  end

  # Draws the fight's map (its tiles and parallax, around where the fight
  # is) over the screen for the background snapshot. The screen is frozen
  # for the battle transition by then, so this is never seen.
  def self.with_home_view
    h = @render
    @render = nil
    return yield unless h
    sprites = []
    black = nil
    begin
      map = load_data(sprintf("Data/Map%03d.rvdata2", h[:map]))
      ts = $data_tilesets[map.tileset_id]
      w, hh = Graphics.width, Graphics.height
      vp = Viewport.new(0, 0, w, hh)
      vp.z = 100000
      sprites << vp
      black = Sprite.new(vp)
      black.bitmap = Bitmap.new(w, hh)
      black.bitmap.fill_rect(0, 0, w, hh, Color.new(0, 0, 0))
      black.z = -200
      sprites << black
      unless map.parallax_name.to_s.empty?
        par = Plane.new(vp)
        par.bitmap = Cache.parallax(map.parallax_name)
        par.z = -100
        sprites << par
      end
      tm = Tilemap.new(vp)
      ts.tileset_names.each_with_index { |n, i| tm.bitmaps[i] = Cache.tileset(n) }
      tm.map_data = map.data
      tm.flags = ts.flags
      tm.ox = [[h[:x] * 32 + 16 - w / 2, map.width * 32 - w].min, 0].max
      tm.oy = [[h[:y] * 32 + 16 - hh / 2, map.height * 32 - hh].min, 0].max
      tm.update
      sprites << tm
      yield
    rescue StandardError
      yield
    ensure
      sprites.reverse_each { |s| s.dispose rescue nil }
      black.bitmap.dispose if black && black.bitmap && !black.bitmap.disposed?
    end
  end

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
        DevSpawn.prepare(id)
        DevSpawn.save_story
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
      if DevSpawn.dev_battle
        DevSpawn.restore
        DevSpawn.restore_story
      end
      DevSpawn.dev_battle = false
    end
  end
end

module SceneManager
  class << self
    alias devspawn_snapshot_for_background snapshot_for_background
    def snapshot_for_background
      DevSpawn.with_home_view { devspawn_snapshot_for_background }
    end
  end
end

DevMenu.add("Move & spawn", "Start a battle", "Any troop by number or enemy name. Losing won't end the game.") { DevSpawn.battle_picker }
DevMenu.add("Move & spawn", "Their own music and background", "Battles started here play with the music and battle background they have in the game.", :get => lambda { DevSpawn.own_setting? }) { DevMenu.set(:own_setting, !DevSpawn.own_setting?) }
DevMenu.add("Move & spawn", "Keep the story as it was", "Switches, variables, party and key items changed by battles started here are put back afterwards, as if you never fought.", :get => lambda { DevSpawn.keep_story? }) { DevMenu.set(:keep_story, !DevSpawn.keep_story?) }
DevMenu.add("Move & spawn", "No rewards from those battles", "Souls, drops and EXP from battles started here don't count.", :get => lambda { DevSpawn.no_rewards? }) { DevMenu.set(:no_rewards, !DevSpawn.no_rewards?) }
DevMenu.add("Move & spawn", "Run a common event", "Any common event by number or name, run on the map.") { DevSpawn.ce_picker }
DevMenu.add("Move & spawn", "Give anything", "Every item, weapon and armour (key items too) and souls.") { DevSpawn.give_picker }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
