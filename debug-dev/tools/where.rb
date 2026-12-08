# ruby tools/where.rb 282 184 ...  -> name, region, nearest flower basket(s) by room hops
require 'json'
require_relative '../config'
d = JSON.parse(File.read(Cfg::WORLD))
R = Hash[d['rooms'].map { |r| [r['id'], r] }]
adj = Hash.new { |h, k| h[k] = [] }
d['links'].each { |l| adj[l['a']] << l['b']; adj[l['b']] << l['a'] }
ARGV.map(&:to_i).each do |id|
  r = R[id]
  unless r then puts "#{id}: (not in map data)"; next; end
  seen = { id => 0 }; q = [id]; found = []
  until q.empty?
    c = q.shift
    if R[c] && !R[c]['baskets'].empty?
      found << "#{R[c]['baskets'].map { |b| b.is_a?(Hash) ? b['name'] : b }.join('/')} (#{seen[c]} rooms)"
      break if found.size >= 2
    end
    adj[c].each { |n| next if seen[n]; seen[n] = seen[c] + 1; q << n }
  end
  puts "#{id}: #{r['name']} | #{r['region']} | stage #{r['stage']} | basket: #{found.join(', ')}"
end
