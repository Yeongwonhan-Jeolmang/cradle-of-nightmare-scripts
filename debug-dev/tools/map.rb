# encoding: utf-8
# ruby tools/map.rb MAP OUT.png [options] ["x,y,label[,color]" ...]
#   --title "text"          title bar (default: the room's English name)
#   --crop x0,y0,x1,y1      only this part of the map, in tiles
#   --scale 0.8             shrink the picture
#   --arrow x0,y0,x1,y1     draw an arrow (repeatable)
#   --exits                 mark every door/transfer with where it leads
#   --exits needs out/events.txt (ruby tools/dumpall.rb). Needs Python 3 + Pillow.
#   Set PYTHON if your Python isn't called python (Windows) / python3.
# Colors: green #7dff7d, yellow #ffd84a, red #ff5a5a (default), grey #aaaaaa.
# Example: ruby tools/map.rb 107 out/apartment.png --exits "43,11,stuck door,#ffd84a"
require_relative 'load'
require 'json'
HERE = __dir__
PY = ENV['PYTHON'] || (Gem.win_platform? ? 'python' : 'python3')
args = ARGV.dup
map = args.shift.to_i; out = args.shift.to_s
abort 'usage: map.rb MAP OUT.png [options] ["x,y,label[,color]" ...]' if map <= 0 || out.empty?
out = File.expand_path(out)
name = ->(id) { room_name(id) }
ann = { 'title' => name[map], 'markers' => [], 'arrows' => [] }
exits = false
until args.empty?
  a = args.shift
  case a
  when '--title' then ann['title'] = args.shift
  when '--crop'  then ann['crop'] = args.shift.split(',').map(&:to_i)
  when '--scale' then ann['scale'] = args.shift.to_f
  when '--arrow' then x0, y0, x1, y1 = args.shift.split(',').map(&:to_i); ann['arrows'] << { 'from' => [x0, y0], 'to' => [x1, y1] }
  when '--exits' then exits = true
  else
    x, y, label, color = a.split(',', 4)
    ann['markers'] << { 'x' => x.to_i, 'y' => y.to_i, 'label' => label, 'color' => color || '#ff5a5a' }
  end
end
if exits
  seen = {}; cur = nil
  File.foreach(events_txt, encoding: 'UTF-8') do |l|
    if l.start_with?('=== ')
      cur = l =~ /\A=== M#{map}\[.*@\((\d+),(\d+)\)/ ? [$1.to_i, $2.to_i] : nil
    elsif cur && l =~ /TRANSFER map (\d+)\[/ && $1.to_i != map && $1.to_i != 23
      dest = name[$1.to_i]
      next if seen.any? { |(x, y), d| d == dest && (x - cur[0]).abs + (y - cur[1]).abs <= 3 }
      seen[cur] = dest
    end
  end
  seen.each { |(x, y), d| ann['markers'] << { 'x' => x, 'y' => y, 'label' => "to #{d}", 'color' => '#7dff7d', 'r' => 18 } }
end
json = File.join(Cfg::OUT, 'maps', format('map%03d.json', map))
system('ruby', File.join(HERE, 'map_export.rb'), map.to_s, out: File::NULL) or abort 'map_export.rb failed' unless File.exist?(json)
annf = File.join(Cfg::OUT, 'maps', "ann#{map}.json"); File.write(annf, JSON.dump(ann))
system(PY, File.join(HERE, 'render_map.py'), json, out, annf) or abort "render_map.py failed (is #{PY} installed, with Pillow?)"
File.delete(annf)
