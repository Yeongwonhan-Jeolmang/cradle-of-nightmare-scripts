#==============================================================================
# ** Developer Menu - Warp                     Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#  Warping skips the events that normally run on the way (cutscenes,
#  switches being set), and walking through walls can leave you stuck
#  somewhere the game never expected.
#
#  Map warp (Num 4)
#    Every map by number and name (English where Route Finder knows it),
#    including the 41 the game never uses. Type to search. You arrive on a
#    walkable tile near one of the map's doors, never on an event that
#    would fire when stepped on.
#
#  Back to where I was
#    Returns to the exact spot you warped from.
#
#  Walk through walls (Num 3, on/off)
#    You pass through walls and events (the game's own test-play
#    "hold Ctrl" mode, switched on). Off again each time you start the game.
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevWarp
  # Maps no event or common event ever sends you to (found from the game's data)
  UNUSED = [1, 13, 16, 25, 26, 32, 34, 43, 80, 83, 84, 96, 97, 98, 101, 120, 133, 144, 145, 157, 183, 194, 222, 259, 266, 277, 301, 306, 348, 365, 370, 412, 414, 415, 416, 417, 418, 452, 454, 455, 456]

  @noclip = false
  @fix = false
  class << self; attr_accessor :fix; end

  def self.noclip?; @noclip; end
  def self.toggle_noclip
    @noclip = !@noclip
    DevMenu.note("Walk through walls: #{@noclip ? 'ON' : 'OFF'}")
  end

  def self.rows
    ($data_mapinfos.keys.sort).map do |id|
      info = $data_mapinfos[id]
      en = DevMenu.map_name(id)
      name = en == info.name.to_s ? en : "#{en}  (#{info.name})"
      ["#{'%03d' % id}  #{name}", UNUSED.include?(id) ? "unused" : "", UNUSED.include?(id) ? Color.new(200, 200, 150) : nil, true, id]
    end
  end

  def self.picker
    DevMenu.pick("Map warp", rows, "Type a number or name. Enter warps there (you land near a door). Esc closes.") do |row, sc|
      id = row[4]
      DevMenu.later { go(id) }
      DevMenu.to_map
    end
  end

  def self.go(id, x = nil, y = nil, dir = nil)
    @back = [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction]
    if x
      $game_player.reserve_transfer(id, x, y, dir || 2)
    else
      @fix = true
      $game_player.reserve_transfer(id, 0, 0, 2)
    end
    DevMenu.note("Warp to map #{id}")
  end

  def self.back
    return DevMenu.note("Nothing to go back to") unless @back
    m, x, y, d = @back
    DevMenu.later { go(m, x, y, d) }
    DevMenu.to_map
  end

  # After arriving with no spot given: a walkable tile next to a door
  # (or the middle of the map), never on an event you'd step into.
  def self.place
    @fix = false
    m = $game_map
    doors = m.events.values.select { |e| (e.instance_variable_get(:@event).pages.any? { |pg| pg.list.any? { |c| c.code == 201 } } rescue false) }
    starts = doors.map { |e| [e.x, e.y] }
    starts << [m.width / 2, m.height / 2]
    seen = {}
    starts.each do |sx, sy|
      queue = [[sx, sy]]
      steps = 0
      until queue.empty? || steps > 4000
        x, y = queue.shift
        steps += 1
        next if seen[[x, y]] || !m.valid?(x, y)
        seen[[x, y]] = true
        if good_tile?(x, y)
          $game_player.moveto(x, y)
          return
        end
        [[0, 1], [1, 0], [0, -1], [-1, 0]].each { |dx, dy| queue << [x + dx, y + dy] }
      end
    end
  end

  def self.good_tile?(x, y)
    m = $game_map
    return false unless [2, 4, 6, 8].count { |d| m.passable?(x, y, d) } >= 2
    m.events_xy(x, y).empty?
  end
end

class Game_Player < Game_Character
  alias devwarp_debug_through? debug_through?
  def debug_through?
    DevWarp.noclip? || devwarp_debug_through?
  end

  alias devwarp_perform_transfer perform_transfer
  def perform_transfer
    go = transfer?
    devwarp_perform_transfer
    DevWarp.place if go && DevWarp.fix
  end
end

DevMenu.add("Move & spawn", "Map warp", "Jump to any map by number or name, including unused ones. You land near a door.", :key => 0x64) { DevWarp.picker }
DevMenu.add("Move & spawn", "Back to where I was", "Return to the exact spot of the last warp.") { DevWarp.back }
DevMenu.add("Move & spawn", "Walk through walls", "Pass through walls and events. Turns off again when you restart the game.", :key => 0x63, :get => lambda { DevWarp.noclip? }) { DevWarp.toggle_noclip }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
