# encoding: utf-8
# Bestiary's data block: one entry per enemy name, with its ids, souls, drops and the rooms it's fought in.
#   ruby tools/gen_bestiary.rb              -> out/bestiary_data.rb, and updates scripts/Bestiary.rb
#   ruby tools/gen_bestiary.rb --no-write   -> only the files in out/
# Run tools/gen_routes.rb first (it uses out/routes.json for the room names).
require_relative 'load'
require 'json'
R = JSON.parse(File.read(File.join(Cfg::OUT, 'routes.json')))
ROOM = R['rooms'].map { |r| [r[0], r] }.to_h
W = JSON.parse(File.read(Cfg::WORLD, encoding: 'UTF-8')); WR = W['rooms'].map { |r| [r['id'], r] }.to_h
mi = db('MapInfos'); troops = db('Troops'); enemies = db('Enemies')
maps = {}; Dir[File.join(Cfg::DATA, 'Map[0-9]*.rvdata2')].each { |f| maps[f[/Map(\d+)/, 1].to_i] = rload(f) }
# maps you can reach at all: from the start map (and common events) through any transfer
edges0 = Hash.new { |h, k| h[k] = [] }
maps.each { |id, m| m.iv(:events).each_value { |e| e.iv(:pages).each { |p| p.iv(:list).each { |c| edges0[id] << c.iv(:parameters)[1] if c.iv(:code) == 201 && c.iv(:parameters)[0] == 0 } } } }
q = [db('System').iv(:start_map_id)]
db('CommonEvents').compact.each { |ce| ce.iv(:list).each { |c| q << c.iv(:parameters)[1] if c.iv(:code) == 201 && c.iv(:parameters)[0] == 0 } }
cls = {}; q.each { |x| cls[x] = :live }
until q.empty?; x = q.shift; edges0[x].each { |y| next if cls[y]; cls[y] = :live; q << y }; end
anc = ->(k) { a = [u(mi[k].iv(:name))]; p = mi[k].iv(:parent_id); while p && p > 0; a << u(mi[p].iv(:name)); p = mi[p].iv(:parent_id); end; a }
live = maps.keys.select { |k| cls[k] == :live && ![23, 1].include?(k) && anc[k].none? { |s| s =~ /测试/ } }
RNAME = {}
live.each { |k| n = ROOM[k] ? ROOM[k][1] : u(maps[k].iv(:display_name)).strip; RNAME[k] = n unless n.empty? || n =~ /[\u4e00-\u9fff]/ }
# where each troop is fought: battle events and random encounters on rooms in the route graph
tr_maps = Hash.new { |h, k| h[k] = [] }
maps.each do |id, m|
  next unless live.include?(id)
  m.iv(:events).each_value { |e| e.iv(:pages).each { |p| p.iv(:list).each { |c| tr_maps[c.iv(:parameters)[1]] << id if c.iv(:code) == 301 && c.iv(:parameters)[0] == 0 } } }
  (m.iv(:encounter_list) || []).each { |en| tr_maps[en.iv(:troop_id)] << id }
end
db('CommonEvents').compact.each { |ce| ce.iv(:list).each { |c| tr_maps[c.iv(:parameters)[1]] << :ce if c.iv(:code) == 301 && c.iv(:parameters)[0] == 0 } }
# the map sprite of the event that starts each troop's battle
tr_sprite = {}
maps.each do |id, m|
  next unless live.include?(id)
  m.iv(:events).each_value { |e| e.iv(:pages).each { |p| g = p.iv(:graphic); n = u(g.iv(:character_name)); next if n.empty? || n =~ /^!|阴影/
    p.iv(:list).each { |c| tr_sprite[c.iv(:parameters)[1]] ||= [n, g.iv(:character_index), g.iv(:direction), g.iv(:pattern)] if c.iv(:code) == 301 && c.iv(:parameters)[0] == 0 } } }
end
# enemies that a troop turns into during the fight (transform commands)
morph = Hash.new { |h, k| h[k] = [] }
troops.compact.each { |t| t.iv(:pages).each { |p| p.iv(:list).each { |c| morph[t.iv(:id)] << c.iv(:parameters)[1] if c.iv(:code) == 336 } } }
en_maps = Hash.new { |h, k| h[k] = [] }
en_sprite = {}
troops.compact.each do |t|
  ms = tr_maps[t.iv(:id)]; next if ms.empty?
  ids = t.iv(:members).map { |x| x.iv(:enemy_id) } + morph[t.iv(:id)]
  ids.uniq.each { |e| en_maps[e] += ms }
  t.iv(:members).each { |x| en_sprite[x.iv(:enemy_id)] ||= tr_sprite[t.iv(:id)] if t.iv(:members).size == 1 || x == t.iv(:members)[0] }
end
STAGE = { 'P' => 0, 'H' => 1, '1' => 2, '2' => 3, '3' => 4, '4' => 5, '5' => 6, '6' => 7, '7' => 8, 'E' => 9 }
stage_of = ->(m) { r = WR[m]; r ? STAGE[r['stage']] || 10 : 10 }
items = db('Items'); weapons = db('Weapons'); armors = db('Armors')
groups = {}
enemies.compact.each do |e|
  n = u(e.iv(:name)).strip
  next if n.empty? || n =~ /^[=\-▲■|]/ && n !~ /■■■■ from/
  next if n =~ /^AI|【AI】|测试|test/i
  ms = en_maps[e.iv(:id)]; next if ms.empty?
  rooms = ms.reject { |x| x == :ce || !RNAME[x] }.uniq
  g = (groups[n] ||= { name: n, ids: [], hp: [], gold: [], drops: {}, rooms: [], boss: false, ce: false, sprite: nil })
  g[:sprite] ||= en_sprite[e.iv(:id)]
  g[:ids] << [e.iv(:id), e.iv(:params)[0], e.iv(:gold), rooms]; g[:hp] << e.iv(:params)[0]; g[:gold] << e.iv(:gold)
  g[:boss] ||= u(e.iv(:note)) =~ /<Boss HP Meter>/i ? true : false
  g[:ce] ||= ms.include?(:ce)
  g[:rooms] |= rooms
  e.iv(:drop_items).each do |d|
    k = d.iv(:kind); next if k == 0
    o = [nil, items, weapons, armors][k][d.iv(:data_id)]; next unless o
    nm = u(o.iv(:name)).sub(/\s*\(DNT\)/, ''); next if nm.strip.empty?
    pct = (100.0 / [d.iv(:denominator), 1].max)
    g[:drops][nm] = [g[:drops][nm] || 0, pct].max
  end
end
list = groups.values.map do |g|
  rs = g[:rooms].sort_by { |m| [stage_of.(m), m] }
  st = rs.empty? ? 10 : stage_of.(rs[0])
  region = rs.empty? ? 'Invasions and special fights' : (WR[rs[0]] ? WR[rs[0]]['region'] : (ROOM[rs[0]] ? ROOM[rs[0]][2] : 'Other'))
  [g[:name], g[:boss], st, region,
   g[:drops].map { |k, v| [k, v >= 1 ? v.round : v.round(2)] }.sort_by { |k, v| -v },
   g[:ids].sort.map { |i, hp, gold, r| [i, hp, gold, r.sort_by { |m| [stage_of.(m), m] }] }, g[:sprite]]
end
list.sort_by! { |x| [x[2], x[3], x[1] ? 0 : 1, x[0]] }
File.write(File.join(Cfg::OUT, 'bestiary.json'), JSON.generate(list))
used = list.flat_map { |x| x[5].flat_map { |v| v[3] } }.uniq
File.write(File.join(Cfg::OUT, 'bestiary_rooms.json'), JSON.generate(used.sort.map { |m| [m, RNAME[m], WR[m] ? WR[m]['region'] : (ROOM[m] ? ROOM[m][2] : '')] }))
puts "entries #{list.size} (bosses #{list.count { |x| x[1] }}), ids #{list.sum { |x| x[5].size }}, rooms #{used.size}"
puts list.select { |x| x[5].all? { |v| v[3].empty? } }.map { |x| x[0] }.inspect[0, 600]

# ---- the data block ----

# Put the block into the script (between its first data line and the line given), unless --no-write.
def splice(script, first_line, stop_line, block)
  return puts("left #{File.basename(script)} alone (--no-write)") if ARGV.include?('--no-write')
  return puts("#{script} not found; the block is in out/") unless File.exist?(script)
  s = File.read(script, encoding: 'UTF-8')
  a = s.index(first_line); b = s.index(stop_line, a || 0)
  return puts("couldn't find the data block in #{File.basename(script)}; the block is in out/") unless a && b
  File.write(script, s[0...a] + block + s[b..-1])
  puts "updated #{File.basename(script)}"
end
list = JSON.parse(File.read(File.join(Cfg::OUT, 'bestiary.json')))
rooms = JSON.parse(File.read(File.join(Cfg::OUT, 'bestiary_rooms.json')))
bt = File.read(Cfg.mod('BossTracker'), encoding: 'UTF-8')[/^  BOSSES = \[(.*?)^  \]/m, 1]
recs = {}
bt.scan(/^\s*\["[^"]+", "([^"]+)", "[^"]+", "[^"]*", (\[.*\])\],?\s*$/) { |b, rec| recs[b] = rec }
out = []
out << "  # map id => [room, region]"
out << "  ROOMS = {"
rooms.each { |m, n, r| out << "    #{m} => [#{n.inspect}, #{r.inspect}]," }
out << "  }"
out << ""
out << "  # [name, boss?, region, [[drop, chance %], ...], [[enemy id, HP, souls, [rooms]], ...]]"
out << "  # One entry per name; the same enemy can have several versions (ids)."
out << "  ENEMIES = ["
list.each do |name, boss, st, region, drops, vars, sprite|
  out << "    [#{name.inspect}, #{boss}, #{region.inspect}, #{drops.map { |n, c| [n, c] }.inspect.gsub('=>', ', ')}, #{vars.inspect}],"
end
out << "  ]"
out << ""
out << "  # Bosses beaten before this script was installed still count as fought:"
out << "  # the same records the Boss Tracker uses (switches / self-switches)."
out << "  BEATEN = {"
list.each { |name, boss, *| out << "    #{name.inspect} => #{recs[name]}," if recs[name] }
out << "  }"
block = out.join("\n") + "\n"
File.write(File.join(Cfg::OUT, 'bestiary_data.rb'), block)
puts "#{out.size} lines, beaten #{recs.keys.count { |k| list.any? { |x| x[0] == k } }}"
splice(Cfg.mod('Bestiary'), "  # map id => [room, region]", "\n  # Reads a setting", block)
