# ruby tools/replace_slot.rb IN.rvdata2 OUT.rvdata2 "Slot Name" file.rb [...]  -> replace scripts in their
# existing slots, so the load order stays the same (patch2.rb re-inserts them above Main instead)
require_relative 'load'
src, out, *pairs = ARGV
abort 'usage: replace_slot.rb IN.rvdata2 OUT.rvdata2 "Slot Name" file.rb ["Slot" file.rb ...]' if pairs.empty? || pairs.size.odd?
s = rload(src)
pairs.each_slice(2) do |name, file|
  i = s.index { |e| e[1].dup.force_encoding('UTF-8') == name } or abort "no slot #{name}"
  s[i] = [s[i][0], s[i][1], Zlib::Deflate.deflate(File.binread(file)).force_encoding('UTF-8')]
  puts "slot #{i + 1} #{name} <- #{file}"
end
File.binwrite(out, Marshal.dump(s))
