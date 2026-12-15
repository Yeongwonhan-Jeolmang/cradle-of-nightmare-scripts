# The tracker screens share window code that is pasted into each script, so
# each one works on its own. The game only uses the copy in whichever of
# them loads first, so all copies must stay the same.
#
#   ruby tools/sync_shared_ui.rb                     -> check that the copies match
#   ruby tools/sync_shared_ui.rb --write             -> copy the first script's version into the others
#   ruby tools/sync_shared_ui.rb --write --from RouteFinder   -> copy RouteFinder's version into the others
#
# Shared blocks:
#   ModTrackerUI (list, page, header, base screen): Questline Tracker, Collection Tracker,
#     Ally Finder, Map Secrets, Route Finder, Bestiary
#   Window_FastList / Window_FastText (on-screen-only drawing): Route Finder, Bestiary
require_relative '../config'
mods = File.directory?(Cfg::MODS) ? Cfg::MODS : File.expand_path('../../Scripts', __dir__)
write = ARGV.include?('--write')
from = ARGV.include?('--from') ? ARGV[ARGV.index('--from') + 1] : nil
BLOCKS = { 'ModTrackerUI' => "unless defined?(ModTrackerUI)\n", 'Window_FastList' => "unless defined?(Window_FastList)\n" }

# [start, end] character range of the block: its first line up to the first
# line that is just "end" after it.
def block_range(src, head)
  s = src.index(head)
  return nil unless s
  e = src.index(/^end\n/, s)
  e ? [s, e + 4] : nil
end

order = Cfg::SLOTS.map { |_, f| f }
problems = 0
BLOCKS.each do |name, head|
  files = order.map { |f| File.join(mods, f + '.rb') }.select { |f| File.exist?(f) && File.read(f, encoding: 'UTF-8').include?(head) }
  next if files.empty?
  src_file = from ? File.join(mods, from + '.rb') : files.first
  src_text = File.read(src_file, encoding: 'UTF-8')
  r = block_range(src_text, head)
  abort "#{File.basename(src_file)} has no #{name} block" unless r
  master = src_text[r[0]...r[1]]
  differ = 0
  files.each do |f|
    next if f == src_file
    t = File.read(f, encoding: 'UTF-8')
    rr = block_range(t, head)
    next if t[rr[0]...rr[1]] == master
    if write
      File.open(f, 'wb') { |io| io.write(t[0...rr[0]] + master + t[rr[1]..-1]) }
      puts "#{name}: updated #{File.basename(f)} from #{File.basename(src_file)}"
    else
      differ += 1
      puts "#{name}: #{File.basename(f)} differs from #{File.basename(src_file)}"
    end
  end
  problems += differ
  puts "#{name}: #{files.size} copies match" if differ == 0
end
puts "Run with --write to copy the first one into the others (or --from Name to pick the source)." if problems > 0
exit(problems == 0 ? 0 : 1)
