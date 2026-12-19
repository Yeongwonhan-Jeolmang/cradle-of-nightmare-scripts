#==============================================================================
# ** Developer Menu - Speed                    Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#  Timed events (chases, timers) run faster too, so at high speed some
#  can't be won.
#
#  Game speed (Num + faster, Num - slower)
#    ×1, ×2, ×4 or ×8: everything moves that much faster (walking,
#    animations, battles). Only 1 in N frames is shown, so the game logic
#    runs N times per shown frame; music plays at normal speed. Back to ×1
#    each time you start the game.
#
#  Pause (Num *)
#    Freezes everything (map, battle, timers) until you press Num * again.
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevSpeed
  SPEEDS = [1, 2, 4, 8]
  PAUSE_KEY = 0x6A
  @speed = 1
  @paused = false
  class << self; attr_reader :speed; attr_accessor :paused; end

  def self.change(d)
    i = [[SPEEDS.index(@speed) + d, 0].max, SPEEDS.size - 1].min
    @speed = SPEEDS[i]
    DevMenu.note("Game speed ×#{@speed}")
  end

  def self.toggle_pause
    @paused = !@paused
  end

  # Holds the game until Num * is pressed again; the screen stays live.
  def self.pause_loop(real)
    s = Sprite.new
    s.bitmap = Bitmap.new(Graphics.width, 40)
    s.bitmap.fill_rect(0, 0, Graphics.width, 40, Color.new(0, 0, 0, 170))
    s.bitmap.font.size = 22
    s.bitmap.draw_text(0, 0, Graphics.width, 40, "PAUSED  (Num * to resume)", 1)
    s.y = Graphics.height / 2 - 20
    s.z = 9999
    loop do
      real.call
      DevKeys.update
      break if DevKeys.trigger?(PAUSE_KEY) || !DevMenu.enabled?
    end
    @paused = false
  ensure
    if s
      s.bitmap.dispose
      s.dispose
    end
  end
end

module Graphics
  class << self
    alias devspeed_update update
    def update
      if DevSpeed.paused
        DevSpeed.pause_loop(method(:devspeed_update))
      end
      n = DevSpeed.speed
      if n > 1
        @dev_skip = ((@dev_skip || 0) + 1) % n
        if @dev_skip != 0
          self.frame_count += 1   # a frame of game time passes without being shown
          return
        end
      end
      devspeed_update
    end
  end
end

DevMenu.add("Speed & display", "Game faster", "×2, ×4, ×8: everything moves faster (only some frames are shown).", :key => 0x6B, :where => :any) { DevSpeed.change(1) }
DevMenu.add("Speed & display", "Game slower", "Back towards normal speed.", :key => 0x6D, :where => :any) { DevSpeed.change(-1) }
DevMenu.add("Speed & display", "Pause", "Freezes everything until Num * again.", :key => 0x6A, :where => :any) { DevSpeed.toggle_pause; DevMenu.to_map if DevSpeed.paused && !SceneManager.scene.is_a?(Scene_Map) && !SceneManager.scene.is_a?(Scene_Battle) }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
