#==============================================================================
# ** Developer Menu - Errors and reloading     Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#  "Keep running after an error" leaves the game in whatever half-finished
#  state the error left it in: don't save after it unless you're sure.
#
#  Error catcher (on by default)
#    When a script crashes, a box names the script, the line and the
#    error, and everything (with the full list of calls) goes into
#    DevErrors.txt next to Game.exe. Then the game closes as usual, or
#    with "Keep running after an error" on, goes back to the map.
#
#  Error log (Num / on the map)
#    The last errors from DevErrors.txt, newest first.
#
#  Reload mods (Num . on the map)
#    Runs again every .rb file in the folder below that changed since the
#    game started (or since the last reload), so you can try an edit
#    without restarting. The mod's hooks into the game stay connected to
#    the game's own methods; only the mod's code is replaced. Constants
#    and saved settings keep their old values until you restart.
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevErrors
  LOG_FILE   = "DevErrors.txt"
  RELOAD_DIR = "scripts"   # the folder with your .rb files, next to Game.exe (or a full path)

  def self.catching?; DevMenu.get(:catch_errors, true); end
  def self.keep_running?; DevMenu.get(:keep_running, false); end

  # "{0123}:45:in `update'" -> "God Mode line 45 (update)"
  def self.where(line)
    if line =~ /\{(\d+)\}:(\d+)(?::in `(.*)')?/
      s = $RGSS_SCRIPTS && $RGSS_SCRIPTS[$1.to_i]
      name = s ? s[1].to_s : "script #{$1}"
      "#{name} line #{$2}#{$3 ? " (#{$3})" : ''}"
    else
      line.to_s
    end
  end

  def self.describe(e)
    bt = (e.backtrace || []).map { |l| where(l) }
    ["#{e.class}: #{e.message}", bt]
  end

  def self.record(e)
    msg, bt = describe(e)
    File.open(LOG_FILE, "a") do |f|
      f.puts "=" * 60
      f.puts "#{Time.now.strftime('%Y-%m-%d %H:%M:%S')}  #{msg}"
      f.puts "  map #{$game_map ? $game_map.map_id : '-'}  scene #{SceneManager.scene.class}"
      bt.each { |l| f.puts "    #{l}" }
    end
  rescue
    nil
  ensure
    @last = [msg, bt]
  end

  def self.last; @last; end

  def self.show(e)
    msg, bt = describe(e)
    text = "Script error\n\n#{bt[0]}\n\n#{msg}\n\nCalled from:\n" + bt[1, 6].join("\n") + "\n\nThe details are in #{LOG_FILE}." + (keep_running? ? "\n\nThe game will go back to the map." : "")
    msgbox(text)
  rescue
    nil
  end

  def self.log_lines
    return [["No errors logged (#{LOG_FILE} doesn't exist yet).", nil]] unless File.exist?(LOG_FILE)
    blocks = File.read(LOG_FILE).split(/^=+\n/).reject { |b| b.strip.empty? }.last(20).reverse
    blocks.flat_map { |b| b.split("\n").map { |l| [l, l.start_with?("    ") ? Color.new(170, 170, 170) : nil] } + [""] }
  end

  #--------------------------------------------------------------------------
  # * Reloading mods
  #--------------------------------------------------------------------------
  @loaded_at = Time.now

  def self.reload_dir
    File.expand_path(RELOAD_DIR)
  end

  # An alias whose new name already exists is skipped, so running a file
  # again keeps it pointing at the game's method, not at the mod's own.
  def self.guard_aliases(src)
    src.gsub(/^(\s*)alias\s+:?([^\s#]+)\s+:?([^\s#]+)([ \t]*#.*)?$/) { "#{$1}alias #{$2} #{$3} unless method_defined?(:#{$2}) || private_method_defined?(:#{$2})#{$4}" }
       .gsub(/^(\s*)alias_method\s+:([^\s,#]+)\s*,\s*:([^\s#]+)([ \t]*#.*)?$/) { "#{$1}alias_method :#{$2}, :#{$3} unless method_defined?(:#{$2}) || private_method_defined?(:#{$2})#{$4}" }
  end

  def self.reload(files)
    done, failed = [], []
    files.each do |f|
      begin
        eval(guard_aliases(File.read(f, encoding: "UTF-8")), TOPLEVEL_BINDING, File.basename(f))
        done << File.basename(f)
      rescue Exception => e
        record(e)
        failed << "#{File.basename(f)}: #{e.class}: #{e.message[0, 80]}"
      end
    end
    @loaded_at = Time.now
    [done, failed]
  end

  def self.changed_files
    Dir[File.join(reload_dir, "*.rb")].select { |f| File.mtime(f) > @loaded_at }.sort
  end

  def self.reload_changed
    unless File.directory?(reload_dir)
      return DevMenu.note("No folder #{RELOAD_DIR} next to Game.exe")
    end
    files = changed_files
    return DevMenu.note("No changed .rb files in #{RELOAD_DIR}") if files.empty?
    done, failed = reload(files)
    DevMenu.note(failed.empty? ? "Reloaded #{done.size}: #{done.join(', ')[0, 40]}" : "Reload error: #{failed[0][0, 50]}")
    $game_map.need_refresh = true if $game_map
  end

  def self.picker
    unless File.directory?(reload_dir)
      return DevMenu.text("Reload mods", [["There's no folder \"#{RELOAD_DIR}\" next to Game.exe.", nil], ["Make one and put your .rb files in it (or change RELOAD_DIR in DevErrors.rb).", nil]])
    end
    rows = Dir[File.join(reload_dir, "*.rb")].sort.map { |f| [File.basename(f), File.mtime(f) > @loaded_at ? "changed" : "", nil, true, f] }
    DevMenu.pick("Reload mods (#{RELOAD_DIR})", rows, "Enter runs that file again. Num . on the map reloads every changed file.") do |row, sc|
      done, failed = reload([row[4]])
      DevMenu.note(failed.empty? ? "Reloaded #{done[0]}" : "Error: #{failed[0][0, 60]}")
      row[1] = failed.empty? ? "reloaded" : "ERROR"
      sc.list.redraw_current
    end
  end
end

#==============================================================================
# ** Catching errors around the whole game
#==============================================================================
module SceneManager
  class << self
    alias deverrors_run run
    def run
      first = true
      begin
        if first
          first = false
          deverrors_run
        else
          @scene.main while @scene
        end
      rescue Exception => e
        raise if e.is_a?(SystemExit) || (defined?(RGSSReset) && e.is_a?(RGSSReset)) || !DevErrors.catching? || !DevMenu.enabled?
        DevErrors.record(e)
        DevErrors.show(e)
        raise unless DevErrors.keep_running? && $game_map && $game_map.map_id > 0
        @stack = []
        @scene = Scene_Map.new
        retry
      end
    end
  end
end

DevMenu.add("Errors & code", "Error catcher", "On a script error: name the script and line, and log it to DevErrors.txt.", :get => lambda { DevErrors.catching? }) { DevMenu.set(:catch_errors, !DevErrors.catching?) }
DevMenu.add("Errors & code", "Keep running after an error", "Go back to the map instead of closing. The game may be half-broken: don't save.", :get => lambda { DevErrors.keep_running? }) { DevMenu.set(:keep_running, !DevErrors.keep_running?) }
DevMenu.add("Errors & code", "Error log", "The last errors from DevErrors.txt, newest first.", :key => 0x6F, :where => :map) { DevMenu.text("Error log", lambda { DevErrors.log_lines }) }
DevMenu.add("Errors & code", "Reload mods", "Run your .rb files again without restarting (folder: #{DevErrors::RELOAD_DIR}). Num . reloads the changed ones.") { DevErrors.picker }
DevMenu.add("Errors & code", "Reload changed mods", "Every .rb file in #{DevErrors::RELOAD_DIR} changed since the game started or the last reload.", :key => 0x6E, :where => :map) { DevErrors.reload_changed }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
