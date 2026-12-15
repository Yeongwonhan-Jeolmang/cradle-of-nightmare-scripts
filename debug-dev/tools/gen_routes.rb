# encoding: utf-8
# Route Finder's data block: rooms, doors (with the game's own conditions), bosses, baskets.
#   ruby tools/gen_routes.rb              -> out/routes.json, out/route_data.rb, and updates Scripts/RouteFinder.rb
#   ruby tools/gen_routes.rb --no-write   -> only the files in out/
# Rooms and regions come from data/worldmap.json, boss rooms from Scripts/BossTracker.rb.
require_relative 'load'
require 'json'
W = JSON.parse(File.read(Cfg::WORLD, encoding: 'UTF-8')); WR = W['rooms'].map { |r| [r['id'], r] }.to_h
mi = db('MapInfos'); sw = db('System').iv(:switches); items = db('Items'); weapons = db('Weapons'); armors = db('Armors')
maps = {}; Dir[File.join(Cfg::DATA, 'Map[0-9]*.rvdata2')].each { |f| maps[f[/Map(\d+)/, 1].to_i] = rload(f) }
# reachability (same as the cut-content scan): from the start map through direct transfers
edges0 = Hash.new { |h, k| h[k] = [] }
maps.each { |id, m| m.iv(:events).each_value { |e| e.iv(:pages).each { |p| p.iv(:list).each { |c| edges0[id] << c.iv(:parameters)[1] if c.iv(:code) == 201 && c.iv(:parameters)[0] == 0 } } } }
start = db('System').iv(:start_map_id); seen = { start => 1 }; q = [start]
db('CommonEvents').compact.each { |ce| ce.iv(:list).each { |c| q << c.iv(:parameters)[1] if c.iv(:code) == 201 && c.iv(:parameters)[0] == 0 } }
q.each { |x| seen[x] = 1 }
until q.empty?; x = q.shift; edges0[x].each { |y| next if seen[y]; seen[y] = 1; q << y }; end
anc = ->(k) { a = [u(mi[k].iv(:name))]; p = mi[k].iv(:parent_id); while p && p > 0; a << u(mi[p].iv(:name)); p = mi[p].iv(:parent_id); end; a }
SKIP = [23, 195, 239, 1]
live = maps.keys.select { |k| seen[k] && !SKIP.include?(k) && anc[k].none? { |s| s =~ /测试/ } }
# names / regions
EXTRA = { 372 => 'Hazy Thoughts', 265 => 'Stomach of a Dead Corpse', 7 => 'Empty Street', 38 => 'Suburban Cemetery', 89 => 'Outer Mountain Village', 126 => 'Outer Mountain Village',
          91 => 'Eerie Street', 36 => 'Sulfur Pool of Corpses', 117 => 'Outhouse', 102 => 'Small Storeroom', 146 => 'Small Backyard' }
name = ->(k) { r = WR[k]; n = r && r['name'] && r['name'] !~ /[一-鿿]/ ? r['name'] : EXTRA[k]; n }
region = ->(k) { WR[k] && WR[k]['region'] }
# conditions
def cnd_page(c, mid, eid)
  l = []
  l << [:sw, c.iv(:switch1_id)] if c.iv(:switch1_valid)
  l << [:sw, c.iv(:switch2_id)] if c.iv(:switch2_valid)
  l << [:var, c.iv(:variable_id), c.iv(:variable_value)] if c.iv(:variable_valid)
  l << [:ss, mid, eid, c.iv(:self_switch_ch)] if c.iv(:self_switch_valid)
  l << [:item, c.iv(:item_id)] if c.iv(:item_valid)
  l << [:actor, c.iv(:actor_id)] if c.iv(:actor_valid)
  l
end
def cnd_branch(pr, mid, eid)
  case pr[0]
  when 0 then pr[2] == 0 ? [:sw, pr[1]] : [:swoff, pr[1]]
  when 1 then pr[2] == 0 ? [:vcmp, pr[1], pr[3], pr[4]] : nil
  when 2 then pr[2] == 0 ? [:ss, mid, eid, pr[1]] : [:ssoff, mid, eid, pr[1]]
  when 8 then [:item, pr[1]]
  when 9 then [:weapon, pr[1]]
  when 10 then [:armor, pr[1]]
  else nil
  end
end
NEG = { :sw => :swoff, :swoff => :sw, :ss => :ssoff, :ssoff => :ss, :item => :noitem, :noitem => :item, :weapon => :noweapon, :armor => :noarmor }
def neg(c)
  return nil unless c
  return [:vcmp, c[1], c[2], { 0 => 5, 1 => 4, 2 => 3, 3 => 2, 4 => 1, 5 => 0 }[c[3]]] if c[0] == :vcmp
  n = NEG[c[0]]; n ? [n] + c[1..-1] : nil
end
events = []   # [map, ev, x, y, [[pageconds, trig, [[dest, conds], ...]], ...]]
live.sort.each do |mid|
  m = maps[mid]; next unless name.(mid)
  m.iv(:events).each do |eid, e|
    pages = e.iv(:pages).map do |p|
      st = []; tr = []
      p.iv(:list).each do |c|
        code = c.iv(:code); ind = c.iv(:indent); pr = c.iv(:parameters)
        st = st.select { |s| s[0] < ind }
        if code == 111 then st << [ind, cnd_branch(pr, mid, eid)]
        elsif code == 411 then
          last = st.pop; st << [ind, neg(last && last[1])] if last
        elsif code == 201 && pr[0] == 0
          d = pr[1]
          next unless live.include?(d) && name.(d) && d != mid
          g = p.iv(:graphic); gn = u(g.iv(:character_name))
          kind = p.iv(:trigger) >= 3 ? 2 : (!gn.empty? && gn !~ /^[!$]/ && gn !~ /阴影|通道|素材|BOSS/ ? 1 : 0)
          tr << [d, st.map { |s| s[1] }.compact] + (kind > 0 ? [kind] : [])
        end
      end
      [cnd_page(p.iv(:condition), mid, eid), p.iv(:trigger), tr]
    end
    next unless pages.any? { |_, t, tr| !tr.empty? }
    pages = pages.map { |c, t, tr| [c, tr] }
    events << [mid, eid, e.iv(:x), e.iv(:y), pages]
  end
end
# keep only rooms you can get to at all (from the Ballroom or any basket, ignoring locks)
wm_dest = []
maps[23].iv(:events).each_value { |e| e.iv(:pages).each { |p| p.iv(:list).each { |c| wm_dest << c.iv(:parameters)[1] if c.iv(:code) == 201 && c.iv(:parameters)[0] == 0 } } }
adj0 = Hash.new { |h, k| h[k] = [] }
events.each { |ev| ev[4].each { |_, tr| tr.each { |d, _| adj0[ev[0]] << d } } }
seen2 = {}; qq = ([20] + wm_dest).uniq; qq.each { |x| seen2[x] = true }
until qq.empty?; x = qq.shift; adj0[x].each { |y| next if seen2[y]; seen2[y] = true; qq << y }; end
events.select! { |ev| seen2[ev[0]] }
# rooms that take part
used = events.flat_map { |ev| [ev[0]] + ev[4].flat_map { |_, tr| tr.map(&:first) } }.uniq.select { |k| seen2[k] }
STAGE = { 'P' => 0, 'H' => 1, '1' => 2, '2' => 3, '3' => 4, '4' => 5, '5' => 6, '6' => 7, '7' => 8, 'E' => 9 }
rooms = used.sort.map { |k| [k, name.(k), region.(k) || (anc[k].any? { |s| s =~ /The End|终焉/ } ? 'Distant Land of The End' : 'Other'), maps[k].iv(:width), maps[k].iv(:height)] }
# labels for conditions
iname = ->(t, i) { o = { :item => items, :noitem => items, :weapon => weapons, :armor => armors }[t][i]; o ? u(o.iv(:name)).sub(/\s*\(DNT\)/, '') : "item #{i}" }
label = lambda do |c|
  case c[0]
  when :item, :weapon, :armor then "Needs #{iname.(c[0], c[1])}"
  when :noitem then nil
  when :sw
    n = u(sw[c[1]]); next "After defeating a boss" if n =~ /击破|击败|撃破/
    next 'Shortcut: open it from the other side first' if n =~ /近路|近道|捷径/
    'Opens after an event'
  when :ss then 'Opens after an event in this room'
  when :var, :vcmp then 'Opens later in the story'
  when :actor then nil
  else nil
  end
end
labels = {}
events.each { |ev| ev[4].each { |c, tr| (c + tr.flat_map { |_, cc| cc }).each { |x| l = label.(x); labels[x] = l if l } } }
# bosses (from the Boss Tracker list: room from its first self-switch record, else by name)
bt = File.read(Cfg.mod('BossTracker'), encoding: 'UTF-8')[/^  BOSSES = \[(.*?)^  \]/m, 1]
bosses = []
bt.scan(/^\s*\["([^"]+)", "([^"]+)", "([^"]+)", "([^"]*)", (\[.*\])\],?\s*$/) do |sec, b, room, basket, rec|
  mm = rec[/\[:ss, (\d+),/, 1]
  mm = mm ? mm.to_i : (WR.values.find { |r| r['bosses'].any? { |x| x['name'] == b } } || {})['id']
  bosses << [b, sec, mm, room]
end
# put each boss in the room the Boss Tracker names (nearest one with that name to the record's map)
und = Hash.new { |h, k| h[k] = [] }
events.each { |ev| ev[4].each { |_, tr| tr.each { |d, _| und[ev[0]] << d; und[d] << ev[0] } } }
dist_from = lambda do |s0|
  dd = { s0 => 0 }; qq = [s0]
  until qq.empty?; x = qq.shift; und[x].each { |y| next if dd[y]; dd[y] = dd[x] + 1; qq << y }; end
  dd
end
troops = db('Troops'); enemies = db('Enemies')
bosses.map! do |b, sec, mm, room|
  cands = rooms.select { |r| r[1] == room }.map(&:first)
  if mm.nil? || !used.include?(mm)
    hit = nil
    maps.each { |id, m| next unless used.include?(id); m.iv(:events).each_value { |e| e.iv(:pages).each { |p| p.iv(:list).each { |c| next unless c.iv(:code) == 301 && c.iv(:parameters)[0] == 0; t = troops[c.iv(:parameters)[1]]; next unless t
      hit ||= id if t.iv(:members).any? { |x| en = enemies[x.iv(:enemy_id)]; en && u(en.iv(:name)) == b } } } } }
    mm = hit
  end
  if cands.size == 1 then mm = cands[0]
  elsif cands.size > 1 && mm then dd = dist_from.(mm); mm = cands.min_by { |c| dd[c] || 999 }
  end
  note = nil
  if b =~ /Victorique/ then mm = 208; note = 'An invasion: use a Redstained Wedge Chalk in this room.'
  elsif b =~ /August 31/ then mm = 197; note = 'An invasion: use a Redstained Wedge Chalk in this room.'
  elsif b =~ /Mobile Execution Device/ then note = 'It roams several areas; this is one of them.'
  end
  [b, sec, mm, room, note]
end
# flower baskets: world map events
wm = maps[23]; baskets = []
wm.iv(:events).values.each do |ev|
  ev.iv(:pages).each do |pg|
    l = pg.iv(:list); t = l.find { |x| x.iv(:code) == 201 && x.iv(:parameters)[0] == 0 }; next unless t && pg.iv(:trigger) == 0
    nm = l.map { |x| [108, 408].include?(x.iv(:code)) ? u(x.iv(:parameters)[0]) : '' }.join(' ')[/<Text\s*=\s*([^>]+)>/i, 1].to_s.gsub(/\\[A-Za-z]\[\d*\]/, '').gsub(/\\n/i, ' ').gsub(/\\[A-Za-z]+/, '').gsub(/\s+/, ' ').strip
    nm = 'Catacombs Entrance' if nm == 'Entrance' || ev.iv(:id) == 15
    baskets << [ev.iv(:id), nm, t.iv(:parameters)[1]] unless baskets.any? { |b| b[0] == ev.iv(:id) }
  end
end
# switch notes: bosses (named from the Boss Tracker's records) and shortcuts
bt_sw = {}
bt.scan(/^\s*\["[^"]+", "([^"]+)", "[^"]+", "[^"]*", (\[.*\])\],?\s*$/) { |b, rec| rec.scan(/\[:sw, (\d+)\]/) { |x| bt_sw[x[0].to_i] ||= b } }
sw_notes = {}
events.each { |ev| ev[4].each { |c, tr| (c + tr.flat_map { |_, cc| cc }).each { |x| next unless x[0] == :sw
  i = x[1]; n = u(sw[i])
  if bt_sw[i] then sw_notes[i] = "After defeating #{bt_sw[i]}"
  elsif n =~ /击破|击败|撃破/ then sw_notes[i] = 'After defeating a boss'
  elsif n =~ /近路|近道|捷径/ then sw_notes[i] = 'Shortcut: open it from the other side first'
  end } } }
labels = sw_notes.to_a
File.write(File.join(Cfg::OUT, 'routes.json'), JSON.generate({ rooms: rooms, events: events, labels: labels.to_a, bosses: bosses, baskets: baskets }))
puts "live #{live.size} rooms #{rooms.size} events #{events.size} doors #{events.sum { |e| e[4].sum { |_, tr| tr.size } }} labels #{labels.size} bosses #{bosses.size} (no room: #{bosses.count { |b| !used.include?(b[2]) }}) baskets #{baskets.size}"
puts bosses.reject { |b| used.include?(b[2]) }.inspect
puts "baskets not in graph: #{baskets.reject { |b| used.include?(b[2]) }.inspect}"
puts "unnamed live maps: #{live.reject { |k| name.(k) }.size}"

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
d = JSON.parse(File.read(File.join(Cfg::OUT, 'routes.json')))
def lit(x)
  case x
  when Array
    if x[0].is_a?(String) && %w[sw swoff var vcmp ss ssoff item noitem weapon noweapon armor noarmor actor].include?(x[0]) && x.size >= 2 && x[1].is_a?(Integer)
      "[:#{x[0]}, " + x[1..-1].map { |y| lit(y) }.join(", ") + "]"
    else
      "[" + x.map { |y| lit(y) }.join(", ") + "]"
    end
  when String then x.inspect
  when nil then "nil"
  else x.to_s
  end
end
out = []
out << "  # map id => [name, region, width, height]"
out << "  ROOMS = {"
d['rooms'].each { |id, n, r, w, h| out << "    #{id} => [#{n.inspect}, #{r.inspect}, #{w}, #{h}]," }
out << "  }"
out << ""
ST = { 'P' => 0, 'H' => 1, '1' => 2, '2' => 3, '3' => 4, '4' => 5, '5' => 6, '6' => 7, '7' => 8, 'E' => 9 }
order = d['rooms'].group_by { |r| r[2] }.map { |reg, rs| [reg, rs.map { |r| WR[r[0]] ? ST[WR[r[0]]['stage']] || 10 : 10 }.min] }.sort_by { |reg, st| [st, reg] }.map(&:first)
out << "  # Regions in the order the story reaches them"
out << "  REGIONS = #{order.inspect}"
out << ""
out << "  # Every door, ladder and passage: [map, event, x, y, pages]. Each page is"
out << "  # [page conditions, [[destination map, conditions around the transfer], ...]]"
out << "  # in the event's own page order, so the game's page rules can be applied."
out << "  DOORS = ["
d['events'].each { |m, e, x, y, pages| out << "    [#{m}, #{e}, #{x}, #{y}, #{lit(pages)}]," }
out << "  ]"
out << ""
out << "  # Switches that open a door: which boss it waits for, or a shortcut."
out << "  SWITCH_NOTES = {"
d['labels'].sort.each { |i, t| out << "    #{i} => #{t.inspect}," }
out << "  }"
out << ""
out << "  # [boss, section, map, room, note] (same bosses and rooms as the Boss Tracker)"
out << "  BOSSES = ["
d['bosses'].each { |b| out << "    #{lit(b)}," }
out << "  ]"
out << ""
out << "  # Flower baskets: [world map event, name, map]"
out << "  BASKETS = ["
d['baskets'].each { |b| out << "    #{lit(b)}," }
out << "  ]"
block = out.join("\n") + "\n"
File.write(File.join(Cfg::OUT, 'route_data.rb'), block)
puts "#{out.size} lines, longest #{out.map(&:size).max}"
splice(Cfg.mod("RouteFinder"), "  # map id => [name, region, width, height]", "\n  WORLD_MAP_ID = 23", block)
