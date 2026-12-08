# Runs every test and prints one line per test.
#
#   ruby run_all.rb        -> summary only
#   ruby run_all.rb -v     -> also prints the PASS/FAIL lines of any test that failed
#
# Exits 0 when everything passes, 1 otherwise.
require 'open3'
require_relative '../config'

HERE    = __dir__
VERBOSE = ARGV.include?('-v')
mods    = Cfg::SLOTS.map { |_, f| Cfg.mod(f) }.select { |f| File.exist?(f) }

runs = []
runs << ['whole game (game scripts + mods)', ['integration.rb']]
runs << ["all #{mods.size} mods together", ['standalone.rb']]
mods.each { |m| runs << ["#{File.basename(m, '.rb')} alone", ['standalone.rb', m]] }
Dir["#{HERE}/*_test.rb"].sort.each { |t| runs << [File.basename(t, '.rb'), [File.basename(t)]] }

failed = 0
runs.each do |label, args|
  out, status = Open3.capture2e('ruby', *args, chdir: HERE)
  out = out.force_encoding('UTF-8').scrub
  lines  = out.lines.grep(/\b(PASS|FAIL)\b/)
  passes = lines.count { |l| l =~ /^\s*PASS\b/ }
  fails  = lines.select { |l| l =~ /^\s*FAIL\b/ }
  crash  = out.lines.find { |l| l =~ /\(\w*Error\)|\(\w*Exception\)/ }
  ok = status.success? && fails.empty? && !crash
  failed += 1 unless ok
  note = ok ? "#{passes} checks" : (crash ? "CRASHED: #{crash.strip[0, 100]}" : "#{fails.size} of #{passes + fails.size} checks failed")
  puts "#{ok ? 'ok  ' : 'FAIL'}  #{label.ljust(36)} #{note}"
  fails.each { |l| puts "        #{l.strip}" } if VERBOSE && !ok
end

puts
puts failed == 0 ? "Everything passed (#{runs.size} runs)." : "#{failed} of #{runs.size} runs failed."
exit(failed == 0 ? 0 : 1)
