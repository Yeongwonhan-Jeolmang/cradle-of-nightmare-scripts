# Load every script in order, like Game.exe does: the game's own scripts with
# the mods from the mods folder inserted above Main (or a built
# Scripts.rvdata2 given as the first argument).
require_relative '../config'
Cfg.prepare_work
require_relative 'full_stub'
require 'zlib'
Dir.chdir(Cfg::WORK)
if ARGV[0]
  scripts = Marshal.load(File.binread(ARGV[0]))
else
  orig = Marshal.load(File.binread(Cfg::ORIG)).reject { |_, n, _| Cfg::SLOT_NAMES.include?(n.dup.force_encoding('UTF-8')) }
  main = orig.rindex { |_, n, _| n.dup.force_encoding('UTF-8') == 'Main' }
  mods = Cfg::SLOTS.select { |_, f| File.exist?(Cfg.mod(f)) }.map { |slot, f| [rand(1 << 30), slot, Zlib::Deflate.deflate(File.binread(Cfg.mod(f)))] }
  scripts = orig[0...main] + mods + orig[main..-1]
end
errors = []
scripts.each_with_index do |(id, name, code), i|
  name = name.force_encoding('UTF-8')
  next if name == 'Main'
  src = Zlib::Inflate.inflate(code).force_encoding('UTF-8')
  begin
    eval(src, TOPLEVEL_BINDING, "#{i}:#{name}")
  rescue Exception => e
    errors << [i, name, "#{e.class}: #{e.message[0, 150]}"]
  end
end
puts "loaded #{scripts.size - 1} scripts, #{errors.size} raised errors"
errors.each { |i, n, m| puts "  #{i} #{n}: #{m}" }
$LOAD_ERRORS = errors
