# encoding: utf-8
# ruby tools/enemy.rb 273            -> everything about one enemy
# ruby tools/enemy.rb "Union Marks"  -> same, found by (part of) its name
# Stats, what it does and when, resistances, immunities, drops, and every
# troop it's in with where that fight happens (needs out/events.txt from dumpall.rb).
require_relative 'load'
en = db('Enemies'); sk = db('Skills')
arg = ARGV.join(' ')
abort "usage: enemy.rb ID|name" if arg.empty?
list = arg =~ /\A\d+\z/ ? [en[arg.to_i]].compact : en.compact.select { |e| u(e.iv(:name)).downcase.include?(arg.downcase) }
abort "no enemy matches #{arg}" if list.empty?
if list.size > 1
  list.each { |e| puts "#{e.iv(:id)}  #{u(e.iv(:name))}  HP #{e.iv(:params)[0]}" }
  exit
end
e = list.first
P = %w[HP MP ATK DEF MAT MDF AGI LUK]
X = %w[hit evasion crit crit-evasion magic-evasion magic-reflect counter hp-regen mp-regen tp-regen]
COND = ->(a) {
  p1, p2 = a.iv(:condition_param1), a.iv(:condition_param2)
  case a.iv(:condition_type)
  when 0 then 'always'
  when 1 then "turn #{p1.to_i}#{p2.to_i > 0 ? " + every #{p2.to_i}" : ''}"
  when 2 then "HP #{(p1 * 100).round}-#{(p2 * 100).round}%"
  when 3 then "MP #{(p1 * 100).round}-#{(p2 * 100).round}%"
  when 4 then "while it has [#{state_name(p1)}]"
  when 5 then "party level >= #{p1.to_i}"
  when 6 then "switch #{p1.to_i} on"
  end
}
puts "#{e.iv(:id)}  #{u(e.iv(:name))}   EXP #{e.iv(:exp)}  gold #{e.iv(:gold)}"
puts '  ' + P.each_with_index.map { |n, i| "#{n} #{e.iv(:params)[i]}" }.join('  ')
puts '', 'Actions (rating, when):'
e.iv(:actions).each do |a|
  s = sk[a.iv(:skill_id)]
  eff = s.iv(:effects).map { |f|
    case f.iv(:code)
    when 21 then "adds #{state_name(f.iv(:data_id))} #{(f.iv(:value1) * 100).round}%"
    when 22 then "removes #{state_name(f.iv(:data_id))}"
    when 44 then "runs CE#{f.iv(:data_id)} #{u(db('CommonEvents')[f.iv(:data_id)].iv(:name))}"
    end }.compact
  dmg = s.iv(:damage)
  kind = [nil, 'dmg', 'MP dmg', 'heal', 'MP heal', 'drain', 'MP drain'][dmg ? dmg.iv(:type) : 0]
  d = kind ? " #{kind}[#{u(dmg.iv(:formula))}#{dmg.iv(:element_id) > 0 ? ' ' + element_name(dmg.iv(:element_id)) : ''}]" : ''
  puts "  #{a.iv(:rating).to_s.rjust(2)}  #{COND[a]}: #{u(s.iv(:name))} (skill #{s.iv(:id)})#{d}#{eff.empty? ? '' : ' -> ' + eff.join(', ')}"
end
puts '', 'Traits:'
e.iv(:features).each do |f|
  c, id, v = f.iv(:code), f.iv(:data_id), f.iv(:value)
  line = case c
    when 11 then id == 0 ? next : "damage from #{element_name(id)} x#{v}"
    when 12 then "debuff rate #{P[id]} x#{v}"
    when 13 then "#{state_name(id)} chance x#{v}#{v == 0 ? ' (immune)' : ''}"
    when 14 then "immune to #{state_name(id)}"
    when 21 then "#{P[id]} x#{v}"
    when 22 then "#{X[id]} +#{(v * 100).round}%"
    when 31 then "attacks are #{element_name(id)}"
    when 32 then "attacks add #{state_name(id)} #{(v * 100).round}%"
    when 34 then "attack speed #{v}"
    when 61 then "extra action #{(v * 100).round}%"
    when 62 then %w[auto-battle guard substitute keep-TP][id]
    else "trait #{c} #{id} #{v}"
  end
  puts "  #{line}"
end
drops = e.iv(:drop_items).select { |d| d.iv(:kind) > 0 }.map { |d|
  t = [nil, db('Items'), db('Weapons'), db('Armors')][d.iv(:kind)][d.iv(:data_id)]
  "#{u(t.iv(:name))} (1/#{d.iv(:denominator)})" }
puts '', "Drops: #{drops.empty? ? 'none' : drops.join(', ')}"
note = u(e.iv(:note)).strip
puts '', "Note: #{note[0, 300]}" unless note.empty?
troops = db('Troops').compact.select { |t| t.iv(:members).any? { |m| m.iv(:enemy_id) == e.iv(:id) } }
puts '', 'Fought in:'
troops.each do |t|
  where = []; head = nil
  File.foreach(events_txt, encoding: 'UTF-8') do |l|
    head = l if l.start_with?('=== ')
    where << head.strip[4..-1].sub(/\AM(\d+)\[[^\]]*\]/) { "#{room_name($1.to_i)} (M#{$1})" }.split(' cond=').first if l.include?("BATTLE troop #{t.iv(:id)}[")
  end
  puts "  troop #{t.iv(:id)} #{u(t.iv(:name))} (#{t.iv(:members).size} enemies): #{where.uniq.first(4).join(' | ')}#{where.uniq.size > 4 ? " +#{where.uniq.size - 4} more" : ''}#{where.empty? ? 'no event starts it (random encounter or unused)' : ''}"
end
