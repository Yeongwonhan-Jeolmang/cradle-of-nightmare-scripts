require_relative 'load'
src, out, *pairs = ARGV
s = rload(src)
names = pairs.each_slice(2).map(&:first)
s.reject! { |e| names.include?(e[1].dup.force_encoding('UTF-8')) }
pairs.each_slice(2) do |name, file|
  i = s.rindex { |e| e[1].dup.force_encoding('UTF-8') == 'Main' }
  s.insert(i, [rand(10_000_000..99_999_999), name.dup.force_encoding('UTF-8'), Zlib::Deflate.deflate(File.binread(file)).force_encoding('UTF-8')])
end
File.binwrite(out, Marshal.dump(s))
