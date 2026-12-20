#==============================================================================
# ** Developer Menu - Overlays                 Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#  These only draw; they don't change the game.
#
#  Event ids (Num 9, on/off)
#    Each event's number and active page above it ("#12 p2").
#
#  Passability grid (on/off)
#    Red edges where you can't walk across, red tiles you can't enter at
#    all. Worked out once per map and redrawn only when the view moves by
#    a tile, so walking stays smooth.
#
#  Region grid (on/off)
#    Each tile's region number, coloured by region.
#
#  Performance (on/off)
#    FPS, time per frame, how many events and parallel processes run, and
#    the three events that took the most time in the last second. Events
#    are only timed while this panel is on.
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevOverlays
  def self.on?(k); DevMenu.get(k, false); end
  def self.toggle(k, label)
    DevMenu.set(k, !on?(k))
    DevMenu.note("#{label}: #{on?(k) ? 'ON' : 'OFF'}")
  end

  #--------------------------------------------------------------------------
  # * Performance numbers
  #--------------------------------------------------------------------------
  @ev_time = Hash.new(0.0)
  @frames = 0
  @frame_secs = 0.0
  @last_t = nil
  @report = nil
  class << self; attr_reader :ev_time; end

  def self.timing?; on?(:perf); end

  def self.frame_shown
    now = Time.now
    if @last_t
      @frame_secs += now - @last_t
      @frames += 1
    end
    @last_t = now
    return unless @frame_secs >= 1.0
    top = @ev_time.sort_by { |_, t| -t }.first(3)
    @report = [@frames / @frame_secs, @frame_secs / @frames * 1000, top]
    @frames = 0
    @frame_secs = 0.0
    @ev_time.clear
  end

  def self.perf_lines
    m = $game_map
    evs = m.events.values
    par = evs.count { |e| e.trigger == 4 && e.instance_variable_get(:@page) }
    ces = (m.instance_variable_get(:@common_events) || []).count { |c| c.active? }
    l = []
    if @report
      fps, ms, top = @report
      l << ["FPS #{fps.round}   #{ms.round(1)} ms a frame", fps < 55 ? Color.new(255, 130, 120) : nil]
    else
      l << ["FPS: measuring...", nil]
    end
    l << ["Events #{evs.size}   parallel #{par}   common #{ces}", nil]
    l << ["Map #{m.map_id}   speed ×#{defined?(DevSpeed) ? DevSpeed.speed : 1}", nil]
    if @report && !@report[2].empty?
      l << ["Slowest events (ms in the last second):", Color.new(170, 170, 170)]
      @report[2].each { |id, t| l << ["  ##{id} #{(m.events[id].instance_variable_get(:@event).name rescue '')[0, 18]}  #{(t * 1000).round(1)}", nil] }
    end
    l
  end

  #--------------------------------------------------------------------------
  # * Per-map tile data for the grids (worked out once per map)
  #--------------------------------------------------------------------------
  def self.tile_info(x, y)
    @tiles = {} if @tiles_map != $game_map.map_id
    @tiles_map = $game_map.map_id
    @tiles[[x, y]] ||= begin
      m = $game_map
      [[2, 4, 6, 8].map { |d| m.passable?(x, y, d) }, m.region_id(x, y)]
    end
  end

  def self.forget_tiles; @tiles = nil; @tiles_map = nil; end
end

#==============================================================================
# ** Event id labels
#==============================================================================
class Sprite_DevEventId < Sprite
  def initialize(vp, ev)
    super(vp)
    @ev = ev
    self.bitmap = Bitmap.new(64, 16)
    self.z = 400
    self.ox = 32
    @shown = nil
    update
  end

  def update
    pages = @ev.instance_variable_get(:@event).pages
    pg = pages.index(@ev.instance_variable_get(:@page))
    t = "##{@ev.id}#{pg ? " p#{pg + 1}" : ' off'}"
    if t != @shown
      @shown = t
      bitmap.clear
      bitmap.font.size = 13
      w = bitmap.text_size(t).width + 6
      bitmap.fill_rect(32 - w / 2, 0, w, 16, Color.new(0, 0, 0, 160))
      bitmap.font.color = pg ? Color.new(255, 255, 160) : Color.new(170, 170, 170)
      bitmap.draw_text(0, 0, 64, 16, t, 1)
    end
    self.x = @ev.screen_x
    self.y = @ev.screen_y - 48
  end

  def dispose
    bitmap.dispose
    super
  end
end

#==============================================================================
# ** Passability / region grid: a screen-sized picture redrawn only when the
#    view moves onto new tiles
#==============================================================================
class Sprite_DevGrid < Sprite
  def initialize(vp)
    super(vp)
    @cols = Graphics.width / 32 + 2
    @rows = Graphics.height / 32 + 2
    self.bitmap = Bitmap.new(@cols * 32, @rows * 32)
    self.z = 350
    @key = nil
  end

  def update
    pass = DevOverlays.on?(:pass_grid)
    reg  = DevOverlays.on?(:region_grid)
    self.visible = pass || reg
    return unless visible
    dx = $game_map.display_x
    dy = $game_map.display_y
    tx, ty = dx.floor, dy.floor
    key = [$game_map.map_id, tx, ty, pass, reg]
    redraw(tx, ty, pass, reg) if key != @key
    @key = key
    self.x = ((tx - dx) * 32).round
    self.y = ((ty - dy) * 32).round
  end

  RED = Color.new(255, 60, 60, 190)
  RED_FILL = Color.new(255, 40, 40, 70)
  REGION_COLORS = (0..63).map { |i| Color.new((i * 97) % 200 + 55, (i * 57) % 200 + 55, (i * 151) % 200 + 55, 90) }

  def redraw(tx, ty, pass, reg)
    b = bitmap
    b.clear
    b.font.size = 12
    m = $game_map
    @rows.times do |r|
      @cols.times do |c|
        x, y = tx + c, ty + r
        next unless m.valid?(x, y)
        dirs, region = DevOverlays.tile_info(x, y)
        px, py = c * 32, r * 32
        if reg && region > 0
          b.fill_rect(px, py, 32, 32, REGION_COLORS[region % 64])
          b.draw_text(px, py, 32, 32, region.to_s, 1)
        end
        next unless pass
        if dirs.none?
          b.fill_rect(px, py, 32, 32, RED_FILL)
        else
          b.fill_rect(px, py + 30, 32, 2, RED) unless dirs[0]
          b.fill_rect(px, py, 2, 32, RED) unless dirs[1]
          b.fill_rect(px + 30, py, 2, 32, RED) unless dirs[2]
          b.fill_rect(px, py, 32, 2, RED) unless dirs[3]
        end
      end
    end
  end

  def dispose
    bitmap.dispose
    super
  end
end

class Spriteset_Map
  alias devoverlays_create_characters create_characters
  def create_characters
    devoverlays_create_characters
    @dev_ids = nil
    @dev_grid = Sprite_DevGrid.new(@viewport1)
  end

  alias devoverlays_update update
  def update
    devoverlays_update
    dev_update_ids
    @dev_grid.update if @dev_grid
  end

  # Labels exist only while the overlay is on.
  def dev_update_ids
    if DevOverlays.on?(:event_ids)
      @dev_ids ||= $game_map.events.values.map { |e| Sprite_DevEventId.new(@viewport1, e) }
      @dev_ids.each(&:update)
    elsif @dev_ids
      @dev_ids.each(&:dispose)
      @dev_ids = nil
    end
  end

  alias devoverlays_dispose dispose
  def dispose
    @dev_ids.each(&:dispose) if @dev_ids
    @dev_grid.dispose if @dev_grid
    devoverlays_dispose
  end
end

class Game_Map
  alias devoverlays_setup setup
  def setup(map_id)
    devoverlays_setup(map_id)
    DevOverlays.forget_tiles
  end
end

# Timing (only while the performance panel is on)
class Game_Event < Game_Character
  # Runs for every event every frame, so it only reads a flag that the map
  # sets once per frame (below).
  alias devoverlays_update update
  def update
    return devoverlays_update unless $dev_perf_timing
    t = Time.now
    devoverlays_update
    DevOverlays.ev_time[@id] += Time.now - t
  end
end

class Scene_Map < Scene_Base
  alias devoverlays_update_basic update_basic
  def update_basic
    $dev_perf_timing = DevOverlays.timing?
    devoverlays_update_basic
    DevOverlays.frame_shown if $dev_perf_timing
  end
end

DevMenu.panel(:perf, :top_left, 30, lambda { DevOverlays.on?(:perf) }) { DevOverlays.perf_lines }

DevMenu.add("Speed & display", "Event ids", "Each event's number and active page above it.", :key => 0x69, :get => lambda { DevOverlays.on?(:event_ids) }) { DevOverlays.toggle(:event_ids, "Event ids") }
DevMenu.add("Speed & display", "Passability grid", "Red edges where you can't walk across; red tiles you can't enter.", :get => lambda { DevOverlays.on?(:pass_grid) }) { DevOverlays.toggle(:pass_grid, "Passability grid") }
DevMenu.add("Speed & display", "Region grid", "Each tile's region number, coloured by region.", :get => lambda { DevOverlays.on?(:region_grid) }) { DevOverlays.toggle(:region_grid, "Region grid") }
DevMenu.add("Speed & display", "Performance", "FPS, frame time, event counts and the slowest events.", :get => lambda { DevOverlays.on?(:perf) }) { DevOverlays.toggle(:perf, "Performance") }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
