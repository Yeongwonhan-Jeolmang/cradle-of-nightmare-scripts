# encoding: utf-8
# Generate the data block for CollectionTracker.rb -> out/collection_data.rb
require_relative 'load'
require_relative '../config'
D = Cfg::DATA; u = ->(s){ s.to_s.dup.force_encoding('UTF-8') }
S = Marshal.load(File.binread(File.join(Cfg::OUT, 'sources.dump')))
items = rload("#{D}/Items.rvdata2"); weps = rload("#{D}/Weapons.rvdata2"); arms = rload("#{D}/Armors.rvdata2")
skills = rload("#{D}/Skills.rvdata2"); ces = rload("#{D}/CommonEvents.rvdata2")
BAD = /\p{Han}|DNT|={3,}|占位|？|\?\?\?|【X】|【？】|\AXX\z|测试/
TIER = /\s*[ⅠⅡⅢⅣⅤⅥⅦⅧⅨⅩ]+\z|\s*\+\d+\z/
ORDER = { boss: 0, npc: 1, chest: 2, pickup: 3, other: 4, shop: 5, drop: 6 }
def src_text(list)
  return nil if list.nil? || list.empty?
  l = list.sort_by { |t, _| ORDER[t] || 9 }
  drops = l.select { |t, _| t == :drop }.sort_by { |_, s| s[/1 in (\d+)/, 1].to_i }
  rest = l.reject { |t, _| t == :drop }
  picked = rest.first(3).map(&:last)
  picked += drops.first(picked.size >= 2 ? 1 : 2).map(&:last)
  picked.uniq.join("; ")
end
def ok_name?(n) !(n.strip.empty? || n =~ BAD) end
out = []
q = ->(s) { '"' + s.gsub('\\', '\\\\').gsub('"', '\\"') + '"' }
# ---- weapons, grouped by tier
groups = {}
weps.compact.each do |w|
  n = u[w.iv(:name)]; next unless ok_name?(n)
  base = n.sub(TIER, '')
  (groups[base] ||= []) << w
end
cat_w = [2, 3, 4]
wl = { weapons: [], catalysts: [] }
groups.each do |base, ws|
  ids = ws.map { |w| w.iv(:id) }
  srcs = ws.flat_map { |w| S[[:w, w.iv(:id)]] || [] }.uniq
  t = src_text(srcs); next unless t
  key = cat_w.include?(ws.first.iv(:wtype_id)) ? :catalysts : :weapons
  wl[key] << [base, ids, t]
end
# ---- armors: sets + singles by slot
def slot(a, u)
  types = u[a.iv(:note)].scan(/<equip[-_ ]type:\s*(\d+)/i).flatten.map(&:to_i)
  return :wedges if a.iv(:atype_id) == 2
  return :outer if types.include?(10)
  return :gloves if types.include?(8)
  return :acc if (types & [4, 5, 6, 7, 9]).any?
  { 1 => :offhand, 2 => :head, 3 => :body }[a.iv(:etype_id)] || :acc
end
clothes = arms.compact.select { |a| ok_name?(u[a.iv(:name)]) && [:head, :body, :gloves, :outer].include?(slot(a, u)) && S[[:a, a.iv(:id)]] }
prefix = ->(n) { n.split(/\s+/).first.sub(/'s\z/, '') }
sets = []; used = {}
clothes.each_with_index do |a, i|
  next if used[a.iv(:id)]
  run = [a]
  clothes[(i + 1)..-1].each do |b|
    break if b.iv(:id) - run.last.iv(:id) > 2
    break unless prefix[u[b.iv(:name)]] == prefix[u[a.iv(:name)]]
    run << b
  end
  next if run.size < 2
  run.each { |x| used[x.iv(:id)] = true }
  words = run.map { |x| u[x.iv(:name)].split(/\s+/) }
  common = []
  words.first.each_with_index { |w, wi| break unless words.all? { |ws| ws[wi] == w } && wi < words.first.size - 1; common << w }
  common = [prefix[u[a.iv(:name)]]] if common.empty?
  sets << [common.join(' ').sub(/'s\z/, ''), run.map { |x| [x.iv(:id), src_text(S[[:a, x.iv(:id)]])] }]
end
singles = { head: [], body: [], gloves: [], outer: [], acc: [], offhand: [] }
arms.compact.each do |a|
  n = u[a.iv(:name)]; next unless ok_name?(n); next if used[a.iv(:id)]
  sl = slot(a, u); next if sl == :wedges
  t = src_text(S[[:a, a.iv(:id)]]); next unless t
  singles[sl] << [a.iv(:id), t]
end
# ---- spells: books that teach a skill (the skill is the one the book's common event checks)
spells = []
items.compact.each do |it|
  d = u[it.iv(:description)]
  next unless d =~ /Teaches (?:skill|spell)s? *\|/i
  ce_id = (it.iv(:effects) || []).find { |e| e.iv(:code) == 44 }&.iv(:data_id)
  ce = ce_id && ces[ce_id]; next unless ce
  c = (ce.iv(:list) || []).find { |x| x.iv(:code) == 111 && x.iv(:parameters)[0] == 4 && x.iv(:parameters)[2] == 3 }
  next unless c
  sk = c.iv(:parameters)[3]
  t = src_text(S[[:i, it.iv(:id)]]); next unless t
  spells << [sk, it.iv(:id), t]
end
# ---- key items (not boss souls, not spell books)
keys = []
items.compact.each do |it|
  n = u[it.iv(:name)]; next unless ok_name?(n)
  next unless it.iv(:itype_id) == 2
  next if n =~ /Soul/
  t = src_text(S[[:i, it.iv(:id)]]); next unless t
  keys << [it.iv(:id), t]
end
File.open(File.join(Cfg::OUT, 'collection_data.rb'), 'w') do |f|
  f.puts "  # [name, [weapon ids, every upgrade level], where to get it]"
  f.puts "  WEAPONS = ["
  wl[:weapons].each { |b, ids, t| f.puts "    [#{q[b]}, #{ids.inspect}, #{q[t]}]," }
  f.puts "  ]"
  f.puts "  CATALYSTS = ["
  wl[:catalysts].each { |b, ids, t| f.puts "    [#{q[b]}, #{ids.inspect}, #{q[t]}]," }
  f.puts "  ]"
  f.puts "  # [set name, [[armor id, where to get it], ...]]"
  f.puts "  ARMOR_SETS = ["
  sets.each { |n, pcs| f.puts "    [#{q[n]}, [#{pcs.map { |id, t| "[#{id}, #{q[t]}]" }.join(', ')}]]," }
  f.puts "  ]"
  { head: 'HEAD', body: 'BODY', gloves: 'GLOVES', outer: 'OUTERWEAR', acc: 'ACCESSORIES', offhand: 'OFFHAND' }.each do |k, c|
    f.puts "  #{c} = ["
    singles[k].each { |id, t| f.puts "    [#{id}, #{q[t]}]," }
    f.puts "  ]"
  end
  f.puts "  # [skill id, book item id, where to get the book]"
  f.puts "  SPELLS = ["
  spells.each { |sk, id, t| f.puts "    [#{sk}, #{id}, #{q[t]}]," }
  f.puts "  ]"
  f.puts "  KEY_ITEMS = ["
  keys.each { |id, t| f.puts "    [#{id}, #{q[t]}]," }
  f.puts "  ]"
end
puts "weapons #{wl[:weapons].size} catalysts #{wl[:catalysts].size} sets #{sets.size} singles #{singles.map { |k, v| "#{k}=#{v.size}" }.join(' ')} spells #{spells.size} keys #{keys.size}"
