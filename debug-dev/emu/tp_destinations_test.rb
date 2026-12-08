# Flower Basket Teleport: with everything unlocked, every place the world map
# (map 23) can send you to shows up in the teleport list, each with a name.
require_relative 'harness'

# Unlock every world-map event page: set its switches, variables, self switches, items.
w = load_data("Data/Map023.rvdata2")
w.events.each do |id, e|
  e.pages.each do |pg|
    c = pg.condition
    $game_switches[c.switch1_id] = true if c.switch1_valid
    $game_switches[c.switch2_id] = true if c.switch2_valid
    $game_variables[c.variable_id] = 9999 if c.variable_valid
    $game_self_switches[[23, id, c.self_switch_ch]] = true if c.self_switch_valid
    $game_party.gain_item($data_items[c.item_id], 1) if c.item_valid
  end
end

d = BasketTeleport.destinations
puts "  #{d.size} destinations"
# Every "Transfer Player" (code 201, direct) on the world map.
all = w.events.values.flat_map { |e| e.pages.map { |pg| pg.list.find { |c| c.code == 201 && c.parameters[0] == 0 } }.compact.map { |c| c.parameters[1] } }.uniq
missing = all - d.map(&:map_id)
check "every world-map destination is listed#{missing.empty? ? '' : " (missing maps: #{missing.inspect})"}", missing.empty?
check "no blank names", d.none? { |x| x.name.to_s.strip.empty? }
finish
