# encoding: utf-8
# ruby tools/route.rb FROM_MAP TO_MAP [TO_MAP...]
#   -> the shortest walk from one room to the nearest of the target rooms,
#      door by door, with the tile you leave from and any switch/item the door
#      needs. Uses every transfer event (needs out/events.txt from dumpall.rb).
#      Atlas (world map) jumps are left out; it's on-foot routes only.
require_relative 'load'
WORLD_MAP = 23
abort 'usage: route.rb FROM_MAP TO_MAP [TO_MAP...]' if ARGV.size < 2
R = Hash[world_rooms.map { |r| [r['id'], r] }]
edges = Hash.new { |h, k| h[k] = [] }; cur = nil; cond = nil
File.foreach(events_txt, encoding: 'UTF-8') do |l|
  if l =~ /^=== M(\d+)\[.*?E(\d+) .*@\((\d+),(\d+)\) P\d+ cond=(\S*)/ then cur = [$1.to_i, $3.to_i, $4.to_i]; cond = $5
  elsif l =~ /^=== CE/ then cur = nil
  elsif cur && l =~ /TRANSFER map (\d+)\[/ && cur[0] != WORLD_MAP then edges[cur[0]] << [$1.to_i, cur[1], cur[2], cond]
  end
end
nm = ->(i) { R[i] ? "#{R[i]['name']} (#{R[i]['region']})" : "M#{i}" }
from = ARGV[0].to_i; targets = ARGV.drop(1).map(&:to_i)
prev = { from => nil }; q = [from]; hit = nil
until q.empty?
  c = q.shift; (hit = c; break) if targets.include?(c)
  edges[c].each { |n, x, y, cd| next if prev.key?(n); prev[n] = [c, x, y, cd]; q << n }
end
abort "no walking route from #{nm[from]} (it may only be reachable by the atlas or a scripted event)" unless hit
path = [hit]; path << prev[path.last][0] while prev[path.last]
path.reverse.each_cons(2) { |a, b| p = prev[b]; puts "#{nm[a]} --(#{p[1]},#{p[2]})#{p[3].empty? ? '' : ' needs ' + p[3]}--> #{nm[b]}" }
