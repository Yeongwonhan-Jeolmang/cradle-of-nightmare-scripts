# Build an index of where every item/weapon/armor comes from -> out/sources.dump
require_relative 'load'
require_relative '../config'
require 'json'
D = Cfg::DATA; u = ->(s){ s.to_s.dup.force_encoding('UTF-8') }
W = JSON.parse(File.read(Cfg::WORLD)); ROOM = Hash[W['rooms'].map { |r| [r['id'], r] }]
src = File.read(Cfg.mod('BossTracker'), encoding: 'UTF-8')
BOSSES = eval(src[/^  BOSSES = (\[.*?\n  \])/m, 1])   # ^: not MADNESS_BOSSES
BOSS_BY_SW = {}; BOSS_BY_MAP = {}
BOSSES.each { |_, name, room, basket, recs| recs.each { |r| r[0] == :sw ? BOSS_BY_SW[r[1]] = name : BOSS_BY_MAP[r[1]] = name } }
troops = rload("#{D}/Troops.rvdata2")
enemies = rload("#{D}/Enemies.rvdata2")
$dn = {}
def room(id, u)
  r = ROOM[id]; return nil unless r
  $dn[id] ||= begin; m = rload(File.join(Cfg::DATA, "Map%03d.rvdata2" % id)); n = u[m.iv(:display_name)]; n = r['name'] if n.empty? || n =~ /\p{Han}/; n; end
  $dn[id] = TR[$dn[id]] || $dn[id]
  reg = r['region'].to_s
  reg.empty? || $dn[id].start_with?(reg) ? $dn[id] : "#{$dn[id]} (#{reg})"
end
TR = { '遗骸硫池' => 'Sulfur Pool of Corpses', '郊区墓地' => 'Suburban Cemetery', '偏外野山村' => 'Remote Mountain Village',
       '空虚街道' => 'Empty Street', '小后院' => 'Small Backyard', '小仓库' => 'Small Storeroom' }
S = Hash.new { |h, k| h[k] = [] }   # [kind,id] => [[type, text]]
KIND = { 126 => :i, 127 => :w, 128 => :a }
def scan_list(list, ctx, u)
  list ||= []
  battle_ind = nil; boss = nil
  shop_owner = ctx[:owner]
  list.each_with_index do |c, i|
    code = c.iv(:code); p = c.iv(:parameters); ind = c.iv(:indent)
    if battle_ind && ind <= battle_ind && ![601, 602, 603, 604].include?(code) then battle_ind = nil; boss = nil; end
    case code
    when 301
      battle_ind = ind; boss = nil
      # look ahead in the win branch for a defeat switch
      (i + 1...[i + 60, list.size].min).each do |j|
        cj = list[j]; pj = cj.iv(:parameters)
        break if cj.iv(:indent) <= ind && ![601, 602, 603, 604].include?(cj.iv(:code))
        boss ||= BOSS_BY_SW[pj[0]] if cj.iv(:code) == 121 && pj[2] == 0
      end
      boss ||= BOSS_BY_MAP[ctx[:map]]
    when 126, 127, 128
      next unless p[1] == 0
      k = [KIND[code], p[0]]
      type, text =
        if ctx[:map] == 22
          [:npc, "Starting weapon choice (prologue)"]
        elsif battle_ind
          [:boss, boss ? "Beat #{boss}" : "Win the fight in #{ctx[:where]}"]
        elsif ctx[:ce]
          [:other, ctx[:where]]
        elsif ctx[:gfx] =~ /Chest/i
          [:chest, "Chest in #{ctx[:where]}"]
        elsif ctx[:gfx] =~ /尸体/
          [:pickup, "Search a body in #{ctx[:where]}"]
        elsif ctx[:gfx] =~ /\A乐晴|\AActor|德洛丽丝|NPC/
          [:npc, "Given by someone in #{ctx[:where]}"]
        elsif ctx[:gfx] =~ /敌人代表|影之众|Monster|怪物|BOSS|伏行者|爬行兽|Animal|Damage/
          [:boss, "Beat a special enemy in #{ctx[:where]}"]
        elsif ctx[:gfx] =~ /child_05/
          [:other, "Story event in #{ctx[:where]}"]
        elsif ctx[:search] || !ctx[:gfx].to_s.empty? || ctx[:tile].to_i != 0
          [:pickup, "Pick up in #{ctx[:where]}"]
        else
          [:pickup, "Find in #{ctx[:where]}"]
        end
      S[k] << [type, text]
    when 302, 605
      k = [[:i, :w, :a][p[0]], p[1]]
      S[k] << [:shop, "Sold #{shop_owner ? "by #{shop_owner}" : 'by a merchant'} in #{ctx[:where]}"] if k[0] && ctx[:where]
    when 117
      (ctx[:calls] ||= []) << p[0]
    end
  end
end
CE_CALLERS = Hash.new { |h, k| h[k] = [] }
Dir["#{D}/Map[0-9]*.rvdata2"].sort.each do |f|
  id = f[/Map(\d+)/, 1].to_i; where = room(id, u); next unless where
  m = rload(f)
  (m.iv(:events) || {}).each_value do |ev|
    (ev.iv(:pages) || []).each do |pg|
      g = pg.iv(:graphic); list = pg.iv(:list) || []
      gives = list.count { |c| [126, 127, 128].include?(c.iv(:code)) && c.iv(:parameters)[1] == 0 }
      next if gives >= 12   # developer / debug chests that hand out everything
      search = list.any? { |c| c.iv(:code) == 102 && c.iv(:parameters)[0].any? { |x| u[x] =~ /Search|Examine|Take/ } }
      ctx = { map: id, where: where, gfx: u[g.iv(:character_name)], tile: g.iv(:tile_id), search: search }
      scan_list(list, ctx, u)
      (ctx[:calls] || []).each { |ce| CE_CALLERS[ce] << where }
    end
  end
end
# common-event shops: credit them to the rooms that call them
rload("#{D}/CommonEvents.rvdata2").compact.each do |ce|
  callers = CE_CALLERS[ce.iv(:id)].uniq
  next if callers.empty?
  where = callers.first(2).join(' / ')
  scan_list(ce.iv(:list), { ce: true, where: "#{where}", owner: nil }, u)
end
# enemy drops
enemies.compact.each do |e|
  n = u[e.iv(:name)]; next if n.strip.empty? || n =~ /\p{Han}/
  (e.iv(:drop_items) || []).each do |d|
    next if d.iv(:kind) == 0
    k = [[nil, :i, :w, :a][d.iv(:kind)], d.iv(:data_id)]
    S[k] << [:drop, "Dropped by #{n} (1 in #{d.iv(:denominator)})"]
  end
end
S.each_value(&:uniq!)
File.binwrite(File.join(Cfg::OUT, 'sources.dump'), Marshal.dump(Hash[S]))
puts "#{S.size} things with sources"
