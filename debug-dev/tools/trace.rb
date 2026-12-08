# ruby tools/trace.rb V73 [S76 ...]  -> every place a variable/switch is set, checked or gates an event page
require_relative 'load'
require_relative '../config'
D=Cfg::DATA; u=->(s){ s.to_s.dup.force_encoding('UTF-8') }
infos = rload("#{D}/MapInfos.rvdata2")
want = ARGV.map { |a| [a[0], a[1..-1].to_i] }
$dn = {}
def dname(id, u, d); $dn[id] ||= (m = rload("#{d}/Map%03d.rvdata2" % id); n = u[m.iv(:display_name)]; n.empty? ? "(#{id})" : n); end
def ctxt(list, i, u)
  # nearest preceding message lines / choice
  t = []
  (i - 1).downto([i - 25, 0].max) do |j|
    c = list[j]; p = c.iv(:parameters)
    t.unshift(u[p[0]]) if c.iv(:code) == 401
    t.unshift("<#{u[p[1]]}>") if c.iv(:code) == 402
    break if t.size >= 3
  end
  t.join(' / ')[0, 220]
end
scan = lambda do |list, where|
  (list || []).each_with_index do |c, i|
    code = c.iv(:code); p = c.iv(:parameters)
    want.each do |k, id|
      if k == 'V' && code == 122 && id.between?(p[0], p[1])
        puts "  SET V#{id} #{%w[= + - * / %][p[2]]}#{p[3] == 0 ? p[4] : p.drop(3).inspect}  @ #{where}  :: #{ctxt(list, i, u)}"
      elsif k == 'V' && code == 111 && p[0] == 1 && p[1] == id
        puts "  IF  V#{id} #{%w[== >= <= > < !=][p[4]]} #{p[2] == 0 ? p[3] : "V#{p[3]}"}  @ #{where}"
      elsif k == 'S' && code == 121 && id.between?(p[0], p[1])
        puts "  SET S#{id} = #{p[2] == 0 ? 'ON' : 'OFF'}  @ #{where}  :: #{ctxt(list, i, u)}"
      elsif k == 'S' && code == 111 && p[0] == 0 && p[1] == id
        puts "  IF  S#{id} #{p[2] == 0 ? 'ON' : 'OFF'}  @ #{where}"
      elsif k == 'I' && code == 126 && p[0] == id
        puts "  ITEM #{p[1] == 0 ? '+' : '-'}#{id}  @ #{where}  :: #{ctxt(list, i, u)}"
      elsif k == 'I' && code == 111 && p[0] == 8 && p[1] == id
        puts "  IF has I#{id}  @ #{where}"
      end
    end
  end
end
Dir["#{D}/Map[0-9]*.rvdata2"].sort.each do |f|
  id = f[/Map(\d+)/, 1].to_i; m = rload(f)
  (m.iv(:events) || {}).sort.each do |eid, ev|
    (ev.iv(:pages) || []).each_with_index do |pg, pi|
      c = pg.iv(:condition)
      where = "M#{id} #{dname(id, u, D)} E#{eid}'#{u[ev.iv(:name)]}'(#{ev.iv(:x)},#{ev.iv(:y)}) P#{pi + 1}"
      want.each do |k, wid|
        puts "  PAGE needs V#{wid}>=#{c.iv(:variable_value)}  @ #{where} gfx=#{u[pg.iv(:graphic).iv(:character_name)]}" if k == 'V' && c.iv(:variable_valid) && c.iv(:variable_id) == wid
        puts "  PAGE needs S#{wid}  @ #{where} gfx=#{u[pg.iv(:graphic).iv(:character_name)]}" if k == 'S' && ((c.iv(:switch1_valid) && c.iv(:switch1_id) == wid) || (c.iv(:switch2_valid) && c.iv(:switch2_id) == wid))
        puts "  PAGE needs I#{wid}  @ #{where}" if k == 'I' && c.iv(:item_valid) && c.iv(:item_id) == wid
      end
      scan.(pg.iv(:list), where)
    end
  end
end
rload("#{D}/CommonEvents.rvdata2").compact.each { |ce| scan.(ce.iv(:list), "CE#{ce.iv(:id)} #{u[ce.iv(:name)]}") }
