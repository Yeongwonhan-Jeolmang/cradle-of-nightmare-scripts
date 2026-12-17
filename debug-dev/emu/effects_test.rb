# Item Effects (exact numbers in the help box) and Turn Order (who acts
# next, turns left on statuses).
require_relative 'harness'
[:F5, :F6, :ALT].each { |k| Input.const_set(k, k) unless Input.const_defined?(k) }   # keys the stub lacks
$game_map.setup(15)

def text_of(line)
  line.map { |x| x.is_a?(Array) ? x[1] : "" }.join
end

def all_text(item)
  ItemEffects.lines_for(item).map { |l| text_of(l) }.join("\n")
end

# Shift, pressed once (the stub never reports keys otherwise)
class << Input
  alias effects_test_trigger? trigger?
  def trigger?(k)
    $press == k ? ($press = nil; true) : effects_test_trigger?(k)
  end
end

if has('ItemEffects')
  me = ItemEffects.user
  bandage = $data_items[13]
  want = ((100 + me.mhp * 0.2) * me.rec).round
  t = all_text(bandage)
  check "healing worked out for you: Box of Bandages restores #{want} HP", t.include?("Restores #{ItemEffects.num(want)} HP") && t.include?("100 + 20% of max HP")
  check "...and names the statuses it cures in English", t.include?("Cures Bleed") && t.include?("Cures Hemorrhage")
  t = all_text($data_items[73])
  check "healing from your own stats is explained (Human Chunk: 60% of max HP)", t.include?("100 + 60% of max HP")
  t = all_text($data_items[38])
  check "thrown items: the damage formula with the target's part in words", t =~ /HP damage \(Fire\): \d+ \+ 0\.1% of target's max HP − 0\.5× target's DEF ±20%/
  check "...and their effects happen to the target", t.include?("Inflicts Burn: 3–4 turns") && t.include?("Target HP −50") && !t.include?("Costs 50 HP")
  t = all_text($data_items[31])
  check "a status it applies, with how long it lasts and what it does", t.include?("Applies Blue Leadwort Fragrance: 10 turns") && t.include?("TP Charge rate")
  t = all_text($data_armors.compact.find { |a| a.name == "Beasthide Cloak" })
  check "gear: stats, multipliers and weaknesses", t.include?("Max HP −25") && t.include?("ATK ×108%") && t.include?("Weak to: Fire, Water, Cold, Wind, Lightning +15%")
  t = all_text($data_armors.compact.find { |a| a.name == "Steelspike Ring" })
  check "gear: the passive status it gives while worn (from its notes)", t.include?("While worn: Bleed")
  t = all_text($data_weapons.compact.find { |w| w.name == "Black Recitation" })
  check "gear: extra element damage and the skills it gives", t.include?("Damage dealt: Bloodstain +15%") && t.include?("Skills: Offensive Stance")
  check "no Chinese-only names leak into the text", ([bandage, $data_items[38]] + $data_weapons.compact.first(60) + $data_armors.compact.first(60)).none? { |i| all_text(i) =~ /\p{Han}/ }

  # Every item, weapon and armour in the game builds without errors, and
  # every page leaves room for its "1/2 · Shift" note.
  w = Window_Help.new
  room = w.contents_width - ItemEffects.hint_width(w)
  errors = []
  crowded = 0
  ($data_items + $data_weapons + $data_armors).compact.each do |it|
    begin
      ItemEffects.pages(it, w).each { |pg| crowded += 1 if pg.size > w.ie_lines_per_page }
    rescue => e
      errors << "#{it.name}: #{e.message}"
    end
  end
  check "all #{($data_items + $data_weapons + $data_armors).compact.size} items and gear build their pages#{errors.empty? ? '' : " (#{errors.first})"}", errors.empty?
  check "no page holds more lines than the help box shows", crowded == 0

  # The help box: Shift flips description -> effects -> description
  ItemEffects.page = 0
  w.set_item(bandage)
  desc = w.instance_variable_get(:@text)
  $press = :A; w.update
  eff = w.instance_variable_get(:@text)
  check "Shift switches the help box to the effects", ItemEffects.page == 1 && eff != desc && eff.include?("Restores")
  w.set_item($data_items[21])
  check "moving to another item keeps showing effects", w.instance_variable_get(:@text).include?("Restores")
  $press = :A; w.update
  check "Shift again goes back to the description", ItemEffects.page == 0 && w.instance_variable_get(:@text) == $data_items[21].description
  n = 0
  w.define_singleton_method(:refresh) { n += 1; super() }
  3.times { w.set_item($data_items[21]) }
  check "the same item set again doesn't redraw the box", n == 0
  w.set_text("Something else")
  $press = :A; w.update
  check "after other text is shown, Shift leaves it alone", w.instance_variable_get(:@text) == "Something else"
  w.dispose
end

if has('TurnOrder')
  $game_troop.setup(1)
  $game_troop.members.each(&:appear)
  $game_party.instance_variable_set(:@in_battle, true)
  all = $game_party.battle_members + $game_troop.members
  all.each { |b| b.on_battle_start rescue nil; b.make_start_ap(0) }
  # Many random starts: step the game's own gauges until someone is ready
  wrong = 0
  50.times do |seed|
    srand(seed)
    all.each { |b| b.make_start_ap(0) }
    pred = TurnOrder.order(1)[0]
    frames = 0
    until all.any? { |b| b.ap >= ATB::MAX_AP }
      all.each(&:frame_update)
      frames += 1
    end
    ready = all.select { |b| b.ap >= ATB::MAX_AP }
    wrong += 1 unless ready.any? { |b| b.equal?(pred[1]) } && pred[0].ceil == frames
  end
  check "predicts who acts first and in how many frames (50 random battle starts, #{wrong} wrong)", wrong == 0
  all.each { |b| b.ap = 0 }
  list = TurnOrder.order(6)
  check "the order is sorted and lists #{list.size} actions", list.size == 6 && list.map(&:first) == list.map(&:first).sort
  fast = all.max_by { |b| TurnOrder.normal_rate(b) }
  slow = all.min_by { |b| TurnOrder.normal_rate(b) }
  check "faster fighters show up more often", list.count { |t, b, c| b.equal?(fast) } >= list.count { |t, b, c| b.equal?(slow) }
  e = $game_troop.members[0]
  e.instance_variable_set(:@chant_type, 1); e.instance_variable_set(:@chant_count, 0); e.instance_variable_set(:@max_chant_count, 100)
  check "an enemy casting a spell is marked as casting", TurnOrder.order(6).any? { |t, b, c| b.equal?(e) && c }
  e.clear_chant
  names = TurnOrder.names.values
  check "enemies sharing a name get letters (#{names.grep(/ [AB]\z/).first})", names.uniq.size == names.size
  a = $game_party.battle_members[0]
  a.add_buff(2, 3)
  e.add_state(8)
  check "buffs show their size and turns left", TurnOrder.effects(a).include?("ATK +15% 3t")
  check "statuses show the game's English name and turns left", TurnOrder.effects(e).any? { |s| s =~ /\AStun \d+t\z/ }
  win = Window_TurnOrder.new
  draws = 0
  win.contents.define_singleton_method(:draw_text) { |*args| draws += 1; super(*args) }
  win.instance_variable_set(:@rows, nil); win.refresh
  first_draws = draws
  draws = 0
  5.times { win.refresh }
  check "the panel only redraws when its text changes (#{first_draws} draws, then #{draws})", first_draws > 0 && draws == 0
  $game_message.visible = true
  win.update
  check "the panel hides while a message box is open", !win.visible
  $game_message.visible = false
  win.dispose
end

finish
