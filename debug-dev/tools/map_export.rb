# encoding: utf-8
# ruby tools/map_export.rb 107 [...]  -> out/maps/map107.json (tiles + event graphics) for render_map.py.
# tools/map.rb runs this for you; you only need it on its own to script the renderer yourself.
require_relative '../config'
require_relative '../emu/full_stub'
require 'json'
require 'fileutils'
dir = File.join(Cfg::OUT, 'maps'); FileUtils.mkdir_p(dir)
ts = Marshal.load(File.binread(File.join(Cfg::DATA, 'Tilesets.rvdata2')))
abort 'usage: map_export.rb MAP_ID [...]' if ARGV.empty?
ARGV.each do |arg|
  mid = arg.to_i
  m = Marshal.load(File.binread(File.join(Cfg::DATA, 'Map%03d.rvdata2' % mid)))
  xs, ys, zs = m.data.xsize, m.data.ysize, m.data.zsize
  t = ts[m.tileset_id]
  evs = m.events.values.map do |e|
    pg = e.pages.find { |p| p.graphic.character_name.to_s != '' || p.graphic.tile_id > 0 }
    g = pg && pg.graphic
    { 'id' => e.id, 'name' => e.name.to_s, 'x' => e.x, 'y' => e.y,
      'char' => g ? g.character_name.to_s : '', 'index' => g ? g.character_index : 0,
      'dir' => g ? g.direction : 2, 'pattern' => g ? g.pattern : 1, 'tile' => g ? g.tile_id : 0,
      'priority' => pg ? pg.priority_type : 1 }
  end
  out = { 'id' => mid, 'name' => m.display_name.to_s, 'w' => xs, 'h' => ys, 'z' => zs,
          'data' => m.data.instance_variable_get(:@d), 'tilesets' => t.tileset_names.map(&:to_s),
          'flags' => t.flags.instance_variable_get(:@d).map { |f| f & 0xffff },
          'parallax' => m.parallax_name.to_s, 'events' => evs }
  f = File.join(dir, 'map%03d.json' % mid)
  File.write(f, JSON.generate(out))
  puts "#{f}  #{xs}x#{ys}, #{evs.size} events"
end
