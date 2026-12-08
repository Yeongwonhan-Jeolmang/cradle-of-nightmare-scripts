# Dump every map event + common event as readable lines for grepping.
require_relative 'load'
require_relative '../config'
D=Cfg::DATA; u=->(s){ s.to_s.dup.force_encoding('UTF-8') }
infos = rload("#{D}/MapInfos.rvdata2")
items = rload("#{D}/Items.rvdata2"); weps = rload("#{D}/Weapons.rvdata2"); arms = rload("#{D}/Armors.rvdata2")
sys = rload("#{D}/System.rvdata2"); sw = sys.iv(:switches).map{|x| u[x]}; vr = sys.iv(:variables).map{|x| u[x]}
skills = rload("#{D}/Skills.rvdata2") rescue []
actors = rload("#{D}/Actors.rvdata2")
troops = rload("#{D}/Troops.rvdata2")
nm = ->(arr,i){ (arr[i] ? u[arr[i].iv(:name)] : "?") rescue "?" }
OPS = %w[= + - * / %]
def cmdline(c, u, nm, items, weps, arms, sw, vr, skills, actors, troops, infos)
  code=c.iv(:code); p=c.iv(:parameters); ind="  "*c.iv(:indent).to_i
  s = case code
  when 101 then "MSG face=#{u[p[0]]}"
  when 401 then "  \"#{u[p[0]]}\""
  when 102 then "CHOICES #{p[0].map{|x|u[x]}.inspect}"
  when 402 then "WHEN [#{u[p[1]]}]"
  when 403 then "WHEN cancel"
  when 404 then nil
  when 111
    case p[0]
    when 0 then "IF S#{p[1]}[#{sw[p[1]]}] == #{p[2]==0 ? 'ON' : 'OFF'}"
    when 1 then "IF V#{p[1]}[#{vr[p[1]]}] #{%w[== >= <= > < !=][p[4]]} #{p[2]==0 ? p[3] : "V#{p[3]}"}"
    when 2 then "IF SelfSw #{p[1]} == #{p[2]==0 ? 'ON' : 'OFF'}"
    when 4 then "IF actor #{p[1]}[#{nm.(actors,p[1])}] cond #{p[2]} #{p[3].inspect}"
    when 8 then "IF has item #{p[1]}[#{nm.(items,p[1])}]"
    when 9 then "IF has weapon #{p[1]}[#{nm.(weps,p[1])}]"
    when 10 then "IF has armor #{p[1]}[#{nm.(arms,p[1])}]"
    when 7 then "IF gold #{p[1]} #{p[2]}"
    when 12 then "IF script #{u[p[1]]}"
    else "IF #{p.inspect}"
    end
  when 411 then "ELSE"
  when 412 then nil
  when 121 then "SW #{p[0]}..#{p[1]}[#{sw[p[0]]}] = #{p[2]==0 ? 'ON' : 'OFF'}"
  when 122 then "VAR #{p[0]}..#{p[1]}[#{vr[p[0]]}] #{OPS[p[2]]}= #{p[3]==0 ? p[4] : p.drop(3).inspect}"
  when 123 then "SELFSW #{p[0]} = #{p[1]==0 ? 'ON' : 'OFF'}"
  when 125 then "GOLD #{p[0]==0 ? '+' : '-'}#{p[2]}"
  when 126 then "ITEM #{p[1]==0 ? '+' : '-'} #{p[0]}[#{nm.(items,p[0])}] x#{p[3]}"
  when 127 then "WEAPON #{p[1]==0 ? '+' : '-'} #{p[0]}[#{nm.(weps,p[0])}] x#{p[3]}"
  when 128 then "ARMOR #{p[1]==0 ? '+' : '-'} #{p[0]}[#{nm.(arms,p[0])}] x#{p[3]}"
  when 129 then "PARTY #{p[1]==0 ? 'ADD' : 'REMOVE'} actor #{p[0]}[#{nm.(actors,p[0])}]"
  when 201 then "TRANSFER #{p[0]==0 ? "map #{p[1]}[#{infos[p[1]] ? u[infos[p[1]].iv(:name)] : '?'}] (#{p[2]},#{p[3]})" : 'by var'}"
  when 301 then "BATTLE troop #{p[0]==0 ? "#{p[1]}[#{nm.(troops,p[1])}]" : p.inspect}"
  when 117 then "CALL CE #{p[0]}"
  when 318 then "SKILL #{p[1]==0 ? 'LEARN' : 'FORGET'} actor #{p[0]} skill #{p[2]}[#{nm.(skills,p[2])}]"
  when 355 then "SCRIPT #{u[p[0]]}"
  when 655 then "  SCRIPT+ #{u[p[0]]}"
  when 230 then nil
  when 0 then nil
  when 108 then "COMMENT #{u[p[0]]}"
  when 408 then "  COMMENT+ #{u[p[0]]}"
  when 118 then "LABEL #{u[p[0]]}"
  when 119 then "GOTO #{u[p[0]]}"
  when 115 then "EXIT EVENT"
  when 214 then "ERASE EVENT"
  when 250 then nil
  when 241 then nil
  when 245, 249, 223, 224, 225, 205, 505, 213, 212, 232, 233, 234, 235, 236, 211, 221, 222, 242, 246, 216, 217, 251, 203, 204, 206, 231, 101 then nil
  else "C#{code} #{p.inspect[0,60]}"
  end
  s && "#{ind}#{s}"
end
out = File.open(File.join(Cfg::OUT, "events.txt"),"w")
Dir["#{D}/Map[0-9]*.rvdata2"].sort.each do |f|
  id=f[/Map(\d+)/,1].to_i; m=rload(f); mn = infos[id] ? u[infos[id].iv(:name)] : "?"
  (m.iv(:events)||{}).sort.each do |eid, ev|
    (ev.iv(:pages)||[]).each_with_index do |pg, pi|
      c=pg.iv(:condition); conds=[]
      conds << "S#{c.iv(:switch1_id)}[#{sw[c.iv(:switch1_id)]}]" if c.iv(:switch1_valid)
      conds << "S#{c.iv(:switch2_id)}[#{sw[c.iv(:switch2_id)]}]" if c.iv(:switch2_valid)
      conds << "V#{c.iv(:variable_id)}[#{vr[c.iv(:variable_id)]}]>=#{c.iv(:variable_value)}" if c.iv(:variable_valid)
      conds << "Self#{c.iv(:self_switch_ch)}" if c.iv(:self_switch_valid)
      conds << "item#{c.iv(:item_id)}[#{nm.(items,c.iv(:item_id))}]" if c.iv(:item_valid)
      conds << "actor#{c.iv(:actor_id)}" if c.iv(:actor_valid)
      g = pg.iv(:graphic)
      out.puts "=== M#{id}[#{mn}] E#{eid} '#{u[ev.iv(:name)]}' @(#{ev.iv(:x)},#{ev.iv(:y)}) P#{pi+1} cond=#{conds.join(',')} trig=#{pg.iv(:trigger)} gfx=#{u[g.iv(:character_name)]}:#{g.iv(:character_index)} tile=#{g.iv(:tile_id)} thru=#{pg.iv(:through)} prio=#{pg.iv(:priority_type)}"
      (pg.iv(:list)||[]).each{|cm| l=cmdline(cm,u,nm,items,weps,arms,sw,vr,skills,actors,troops,infos); out.puts "  #{l}" if l }
    end
  end
end
rload("#{D}/CommonEvents.rvdata2").compact.each do |ce|
  out.puts "=== CE#{ce.iv(:id)} '#{u[ce.iv(:name)]}' trig=#{ce.iv(:trigger)} sw=#{ce.iv(:switch_id)}"
  (ce.iv(:list)||[]).each{|cm| l=cmdline(cm,u,nm,items,weps,arms,sw,vr,skills,actors,troops,infos); out.puts "  #{l}" if l }
end
out.close
