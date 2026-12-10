# encoding: utf-8
# ruby tools/find.rb "Eye of Narora"   -> everything in the game matching that text
# Searches names of enemies, items, weapons, armors, skills, states, actors,
# troops, maps and common events, then lines of event text and dialogue.
# Case-insensitive; English or Chinese. Add -n 50 to show more text hits.
# Event text needs out/events.txt (ruby tools/dumpall.rb).
require_relative 'load'
limit = (i = ARGV.index('-n')) ? ARGV.slice!(i, 2)[1].to_i : 15
q = ARGV.join(' ').downcase
abort 'usage: find.rb TEXT [-n LIMIT]' if q.empty?
hit = ->(s) { u(s).downcase.include?(q) }
%w[Enemies Items Weapons Armors Skills States Actors Troops].each do |t|
  rows = db(t).compact.select { |o| hit[o.iv(:name)] }
  next if rows.empty?
  puts "#{t}:"
  rows.first(limit).each do |o|
    extra = t == 'Enemies' ? "HP #{o.iv(:params)[0]}" : (o.respond_to?(:iv) && o.iv(:description) ? u(o.iv(:description)).gsub(/\s+/, ' ')[0, 90] : '')
    puts "  #{o.iv(:id).to_s.rjust(4)}  #{u(o.iv(:name))}  #{extra}"
  end
end
rooms = world_rooms
infos = db('MapInfos')
maps = infos.select { |id, m| hit[m.iv(:name)] }.map { |id, m| [id, u(m.iv(:name))] }
rooms.each { |r| maps << [r['id'], r['name']] if hit[r['name']] && maps.none? { |id, _| id == r['id'] } }
unless maps.empty?
  puts 'Maps:'
  maps.first(limit).each do |id, n|
    r = rooms.find { |x| x['id'] == id }
    puts "  M#{id.to_s.ljust(4)} #{r ? r['name'] : n}#{r ? "  (#{r['region']})" : ''}  [#{u(infos[id].iv(:name))}]"
  end
end
ces = db('CommonEvents').compact.select { |c| hit[c.iv(:name)] }
puts 'Common events:', ces.first(limit).map { |c| "  CE#{c.iv(:id)}  #{u(c.iv(:name))}" } unless ces.empty?
txt = File.join(Cfg::OUT, 'events.txt')
unless File.exist?(txt)
  puts '(event text not searched: run  ruby tools/dumpall.rb  once to make out/events.txt)'
  exit
end
lines = []; head = nil
File.foreach(txt, encoding: 'UTF-8') do |l|
  if l.start_with?('=== ') then head = l
  elsif l.downcase.include?(q) && head
    h = head.strip[4..-1].sub(/\AM(\d+)\[[^\]]*\]/) { r = rooms.find { |x| x['id'] == $1.to_i }; "M#{$1} #{r ? r['name'] : u(infos[$1.to_i].iv(:name))}" }
    lines << [h[0, 80], l.strip[0, 110]]
  end
end
unless lines.empty?
  puts "Event text (#{lines.size} lines#{lines.size > limit ? ", showing #{limit}" : ''}):"
  lines.first(limit).each { |h, l| puts "  #{h}\n      #{l}" }
end
