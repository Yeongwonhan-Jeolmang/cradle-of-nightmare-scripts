# Runs every test and prints one line per test.
#
#   ruby run_all.rb        -> summary only
#   ruby run_all.rb -v     -> also prints the PASS/FAIL lines of any test that failed
#   ruby run_all.rb -j 4   -> run 4 tests at a time (default: one per CPU core;
#                             -j 1 runs them one after another like before)
#
# Tests run side by side, each worker in its own folder under work\ (they all
# read one shared copy of the game's Data). The lines still print in the same
# order every time. Exits 0 when everything passes, 1 otherwise.
require 'open3'
require 'etc'
require_relative '../config'

HERE    = __dir__
VERBOSE = ARGV.include?('-v')
JOBS    = [(ARGV.include?('-j') ? ARGV[ARGV.index('-j') + 1] : ENV['CON_JOBS'] || Etc.nprocessors).to_i, 1].max
mods    = Cfg::SLOTS.map { |_, f| Cfg.mod(f) }.select { |f| File.exist?(f) }

runs = []
runs << ['whole game (game scripts + mods)', ['integration.rb']]
runs << ["all #{mods.size} mods together", ['standalone.rb']]
mods.each { |m| runs << ["#{File.basename(m, '.rb')} alone", ['standalone.rb', m]] }
Dir["#{HERE}/*_test.rb"].sort.each { |t| runs << [File.basename(t, '.rb'), [File.basename(t)]] }
runs << ["dev tools with all mods", %w[dev_test.rb all]]   # the dev tools are not in the pack; check they get along with every mod
runs << ["dev tools above DevCore", %w[dev_test.rb core_last]]   # tool files installed above DevCore.rb
runs << ["dev tools without DevCore", %w[dev_test.rb no_core]]
runs << ["katana with all mods", %w[katana_test.rb all]]   # the katana is not in the pack either

Cfg.prepare_work   # copy the game's Data once, before the workers start reading it

# The slowest tests start first, so the last few aren't left running alone.
SLOW = %w[dev_test effects_test logic_test newmods_test godmode_electro_test trackers2_test meters_test anysanity_test]
order = (0...runs.size).sort_by { |i| SLOW.index(runs[i][0]) || SLOW.size }

results = Array.new(runs.size)
queue = Queue.new
order.each { |i| queue << i }
workers = [JOBS, runs.size].min.times.map do |w|
  Thread.new do
    env = JOBS > 1 ? { 'CON_WORK' => File.join(Cfg::ROOT, 'work', "job#{w + 1}") } : {}
    loop do
      i = (queue.pop(true) rescue nil)
      break unless i
      out, status = Open3.capture2e(env, 'ruby', *runs[i][1], chdir: HERE)
      results[i] = [out.force_encoding('UTF-8').scrub, status]
    end
  end
end

failed = 0
runs.each_with_index do |(label, _), i|
  sleep 0.02 until results[i]
  out, status = results[i]
  lines  = out.lines.grep(/\b(PASS|FAIL)\b/)
  passes = lines.count { |l| l =~ /^\s*PASS\b/ }
  fails  = lines.select { |l| l =~ /^\s*FAIL\b/ }
  crash  = out.lines.find { |l| l =~ /\(\w*Error\)|\(\w*Exception\)/ }
  ok = status.success? && fails.empty? && !crash
  failed += 1 unless ok
  note = ok ? "#{passes} checks" : (crash ? "CRASHED: #{crash.strip[0, 100]}" : "#{fails.size} of #{passes + fails.size} checks failed")
  puts "#{ok ? 'ok  ' : 'FAIL'}  #{label.ljust(36)} #{note}"
  $stdout.flush
  fails.each { |l| puts "        #{l.strip}" } if VERBOSE && !ok
end
workers.each(&:join)

puts
puts failed == 0 ? "Everything passed (#{runs.size} runs)." : "#{failed} of #{runs.size} runs failed."
exit(failed == 0 ? 0 : 1)
