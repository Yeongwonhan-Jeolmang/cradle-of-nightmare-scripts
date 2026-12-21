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
#
# Where the system has fork (Linux, macOS), the game's scripts are loaded
# once here and each test starts as a copy of this process, instead of
# loading them again (about half a second per test). On Windows, or with
# CON_NO_PRELOAD=1, every test runs as its own Ruby process as before.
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
require 'fileutils'
# Each worker's folder, made now: once the game's scripts are loaded (see
# PRELOAD), one of them replaces Dir.mkdir with a version that can't make them.
JOB_DIRS = [JOBS, runs.size].min.times.map { |w| File.join(Cfg::ROOT, 'work', "job#{w + 1}") }
JOB_DIRS.each { |d| FileUtils.mkdir_p(d) } if JOBS > 1

# The slowest tests start first, so the last few aren't left running alone.
SLOW = ['katana with all mods', 'katana_test'] + %w[dev_test effects_test logic_test newmods_test godmode_electro_test godmode_mouth_test trackers2_test meters_test anysanity_test]
order = (0...runs.size).sort_by { |i| SLOW.index(runs[i][0]) || SLOW.size }

# A test that sets the game up through harness.rb can start from the
# already-loaded game; the others load it their own way.
PRELOAD = !ENV['CON_NO_PRELOAD'] && !Gem.win_platform? && Process.respond_to?(:fork)
if PRELOAD
  require_relative 'game_base'
  USES_HARNESS = Hash.new { |h, f| h[f] = File.read(File.join(HERE, f), encoding: 'UTF-8').include?("require_relative 'harness'") }
  runs.each { |_, args| USES_HARNESS[args[0]] }   # read them now, before the workers start
end

# Runs one test in a copy of this process; returns [output, status] like Open3.
def run_forked(env, args)
  rd, wr = IO.pipe
  pid = fork do
    rd.close
    $stdout.reopen(wr); $stderr.reopen(wr); $stdout.sync = $stderr.sync = true
    if env['CON_WORK']
      ENV['CON_WORK'] = env['CON_WORK']
      Cfg.send(:remove_const, :WORK); Cfg.const_set(:WORK, File.expand_path(env['CON_WORK']))
    end
    Dir.chdir(HERE)
    ARGV.replace(args[1..-1]); $0 = args[0]
    code = 0
    begin
      load File.join(HERE, args[0])
    rescue SystemExit => e
      code = e.status
    rescue Exception => e
      $stderr.puts "#{(e.backtrace || ['?'])[0]}: #{e.message} (#{e.class})"
      (e.backtrace || [])[1, 8].to_a.each { |l| $stderr.puts "\tfrom #{l}" }
      code = 1
    end
    $stdout.flush; $stderr.flush
    exit!(code)
  end
  wr.close
  out = rd.read
  rd.close
  Process.wait(pid)
  [out, $?]
end

results = Array.new(runs.size)
queue = Queue.new
order.each { |i| queue << i }
workers = [JOBS, runs.size].min.times.map do |w|
  Thread.new do
    env = JOBS > 1 ? { 'CON_WORK' => JOB_DIRS[w] } : {}
    loop do
      i = (queue.pop(true) rescue nil)
      break unless i
      out, status = PRELOAD && USES_HARNESS[runs[i][1][0]] ? run_forked(env, runs[i][1]) : Open3.capture2e(env, 'ruby', *runs[i][1], chdir: HERE)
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
