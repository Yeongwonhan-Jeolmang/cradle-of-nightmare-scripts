# Questline Tracker, Ally Finder, Collection Tracker and Map Secrets on the
# real game data: progress shows the right next step, allies unlock from the
# game's own checks, the collection ticks what you carry, Map Secrets finds
# the Hidden Room stairs and the Witch set chest, and every screen builds.
require_relative 'harness'

def quest(sym); QuestlineTracker.send(sym); end
def fight(boss, ally = nil)
  AllyFinder::FIGHTS.find { |f| f[0] == boss && (ally.nil? || f[4].start_with?(ally)) }
end
def screen(klass)
  map_scene; SceneManager.call(klass); s = SceneManager.scene; s.start; s
end

puts "Questline Tracker"
check "nothing met at the start: Raggy Vagrant 'not met'", quest(:vagrant).state == :not_met
$game_self_switches[[31, 3, "A"]] = true
$game_switches[32] = true
check "after the Hound: 'talk to him again'", quest(:vagrant).next_step == "Talk to him again."
$game_variables[72] = 2
check "Raggy Vagrant step 2 asks for the 2,500 souls", quest(:vagrant).next_step.include?("2,500 souls")
check "  ...and ticks the first two steps", quest(:vagrant).steps.first(2).all? { |_, d| d } && !quest(:vagrant).steps[2][1]
$game_variables[72] = 7
check "Raggy Vagrant done at 7", quest(:vagrant).state == :done
$game_self_switches[[136, 105, "A"]] = true
check "ratmen: hungry one met, asks for the Strawberry Cake", quest(:ratmen).next_step.include?("Strawberry Cake")
$game_self_switches[[136, 105, "C"]] = true; $game_self_switches[[140, 85, "A"]] = true; $game_variables[73] = 2
check "ratmen: two done, next is the Sewer Flowerbed", quest(:ratmen).next_step.start_with?("Talk to the ratman in the Sewer Flowerbed")
$game_self_switches[[142, 48, "A"]] = true; $game_variables[73] = 3
check "ratmen: all three, next is the False Dragon", quest(:ratmen).next_step.include?("False Dragon")
check "Union Gunblade: missable warning before the chalk", quest(:gunblade).next_step.include?("ends it for good")
$game_self_switches[[47, 29, "A"]] = true
check "Union Gunblade: missed once the scene is over without the chalk", quest(:gunblade).next_step.include?("can't be summoned")
check "Fang Yu uses the Fang Yu Tracker's text when installed", !has('FangYuTracker') || quest(:fangyu).where == FangYuTracker.where_and_next(0)[0]
check "every questline has steps and text", QuestlineTracker.all.all? { |q| !q.steps.empty? && !q.where.to_s.empty? && !q.next_step.to_s.empty? }

puts "Ally Finder"
cc = fight("Corpse Collector")
check "Charred Skeleton locked at the start", !AllyFinder.unlocked?(cc)
$game_variables[70] = 4
check "  ...unlocked once she agrees to teach (variable 70 = 4)", AllyFinder.unlocked?(cc)
check "False Dragon: ratmen unlocked at 3", AllyFinder.unlocked?(fight("False Dragon of the Depths"))
bw = fight("Shadow of the Stars' Mana", "BrightWays")
check "BrightWays Keeper needs Offer Gratitude", !AllyFinder.unlocked?(bw)
$game_switches[65] = true
$game_actors[1].learn_skill(506)
check "  ...unlocked with the skill and the Nightdew Angel beaten", AllyFinder.unlocked?(bw)
rv = fight("Phantom of the Great Ocean")
check "Raven note says the ring is missing", AllyFinder.notes(rv).any? { |n| n.include?("don't have Cruosatia's Ring") }
$game_switches[119] = true
check "Corpse Collector shows as beaten", AllyFinder.beaten?(cc)
s = screen(Scene_AllyFinder)
rows = s.instance_variable_get(:@list).instance_variable_get(:@rows)
check "the two Stars' Mana rows are told apart", rows.map(&:first).include?("Stars' Mana: BrightWays Keeper") && rows.map(&:first).include?("Stars' Mana: Fang Yu")

puts "Collection Tracker"
ws = CollectionTracker.entries(:weapons)
sc = ws.find { |e| e[:name] == "Scythe" }
check "Scythe listed with where to get it", sc && sc[:sources].include?("Chest")
$game_party.gain_item($data_weapons[8], 1)   # an upgraded Scythe
check "an upgraded Scythe counts as having it", CollectionTracker.entries(:weapons).find { |e| e[:name] == "Scythe" }[:owned]
witch = CollectionTracker.entries(:sets).find { |e| e[:name] == "Witch set" }
check "Witch set has 3 pieces, none owned", witch && witch[:pieces].size == 3 && witch[:count] == 0
$game_party.gain_item($data_armors[211], 1)
check "  ...1 of 3 after picking up the hood", CollectionTracker.entries(:sets).find { |e| e[:name] == "Witch set" }[:count] == 1
gr = CollectionTracker.entries(:spells).find { |e| e[:name] == $data_skills[506].name }
check "Offer Gratitude listed as a spell, learned", gr && gr[:owned]
check "no developer-chest sources", CollectionTracker::WEAPONS.none? { |_, _, src| src.include?("Balcony of Whispers") && src.include?("Chest") }
s = screen(Scene_CollectionTracker)
ok = true
s.tabs.size.times do |t|
  s.instance_variable_set(:@tab, t); s.reload
  l = s.instance_variable_get(:@list)
  ok &&= l.item_max > 0
  l.item_max.times { |i| l.select(i); s.update_detail }
end
check "every tab has entries and every entry's page builds", ok

puts "Map Secrets"
$game_map.setup(159); $game_player.moveto(30, 28)
found = MapSecrets.scan
st = found.find { |e| e.kind == :hidden && e.x == 35 && e.y == 28 }
check "Flowers Bloom Here: the dark stairs to the Hidden Room", st && st.title == "To Hidden Room"
ch = found.find { |e| e.kind == :chest && e.lines.include?("- Witch Hood") }
check "  ...and the Witch set chest", ch && ch.lines.include?("- Witch Robe")
check "nearest first", found.each_cons(2).all? { |a, b| (a.x - 30).abs + (a.y - 28).abs <= (b.x - 30).abs + (b.y - 28).abs }
$game_self_switches[[159, ch.event_id, "A"]] = true; $game_map.need_refresh = true; $game_map.refresh
check "opened chest drops off the list", MapSecrets.scan.none? { |e| e.event_id == ch.event_id }
$game_map.setup(136)
hs = MapSecrets.scan.select { |e| e.kind == :hidden }
check "a row of identical spots shows once", hs.map(&:title).uniq.size == hs.size
check "direction text", MapSecrets.direction($game_player.x + 3, $game_player.y - 2) == "3 right, 2 up of you"
$game_map.setup(8)
ex = MapSecrets.scan
check "Hallway: the room doors are plain exits, not hidden ways", ex.any? { |e| e.kind == :exit && e.title == "To Room No. 1" } && ex.none? { |e| e.kind == :hidden }
$game_map.setup(99)
hw = MapSecrets.scan.select { |e| e.kind == :hidden }.map(&:title)
check "Big Public Bathroom: stall doors aren't hidden ways, the way to the Sewer is (#{hw.inspect})", hw == ["To Sewer"]
$game_map.setup(7)
check "untranslated map names shown in English (Empty Street)", screen(Scene_MapSecrets).title == "Secrets: Empty Street"
$game_map.setup(159); $game_player.moveto(30, 28)
s = screen(Scene_MapSecrets)
l = s.instance_variable_get(:@list)
l.select(l.instance_variable_get(:@rows).index { |r| r[3] && r[3].x == 35 && r[3].y == 28 })
s.send(:on_list_ok)
check "Enter marks the spot and goes back to the map", MapSecrets.target == [159, 35, 28]
$game_player.moveto(34, 28)
sm = Spriteset_Map.allocate
sm.instance_variable_set(:@mapsecrets_arrow, Sprite.new)
sm.mapsecrets_update_arrow
check "arrow clears when you reach the spot", MapSecrets.target.nil?
finish
