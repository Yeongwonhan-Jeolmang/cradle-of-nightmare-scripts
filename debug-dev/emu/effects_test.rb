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

  # Opening frame and switched off: nothing shows, nothing is drawn
  win = Window_TurnOrder.new
  check "the panel starts hidden (no flash on the battle's opening frame)", !win.visible
  set_to = lambda { |v| defined?(ModSettings) ? ModSettings.set_opt(TurnOrder, :ENABLED, v) : (TurnOrder.send(:remove_const, :ENABLED); TurnOrder.const_set(:ENABLED, v)) }
  set_to.(false)
  draws = 0
  win.contents.define_singleton_method(:draw_text) { |*args| draws += 1; super(*args) }
  10.times { win.update }
  check "switched off: never shown and never drawn", !win.visible && draws == 0
  set_to.(true)
  win.update
  check "switched on: shown, already drawn", win.visible && draws > 0
  win.dispose

  # Out of the way of the battle menus
  menu = Window_Base.new(0, 140, 120, 180)     # where the game puts Attack/Skill/Item
  list = Window_Base.new(0, 120, Graphics.width, 247); list.visible = false
  win = Window_TurnOrder.new(367, [menu], [list])
  menu.openness = 0; win.update
  check "battle menu closed: the panel is at the left edge", win.visible && win.x == TurnOrder::PANEL_X
  menu.openness = 255; win.update
  check "battle menu open: the panel moves right of it (x #{win.x})", win.visible && win.x == 120
  menu.openness = 0; win.update
  check "...and goes back when it closes", win.x == TurnOrder::PANEL_X
  list.visible = true; win.update
  check "skill/item list open: the panel hides", !win.visible
  list.visible = false; win.update
  check "...and comes back after", win.visible
  check "the panel ends above the status bar", win.y + win.height <= 367
  # A long effects list is cut to fit instead of running under the status bar
  bottom = 0
  win.contents.define_singleton_method(:fill_rect) { |*args| bottom = [bottom, args[1] + args[3]].max; super(*args) }
  ($game_party.battle_members + $game_troop.members).each { |b| [2, 3, 4, 5, 6].each { |i| b.add_buff(i, 3) } }
  win.instance_variable_set(:@rows, nil); win.refresh
  check "a long list is cut to fit the panel (drawn to #{bottom} of #{win.contents.height})", bottom > 0 && bottom <= win.contents.height
  [win, menu, list].each(&:dispose)

  # In a real battle scene: the game's own menus and status bar
  sc = Scene_Battle.new
  sc.send(:create_all_windows) rescue nil
  tw = sc.instance_variable_get(:@turnorder_window)
  if tw
    dodge = tw.instance_variable_get(:@dodge); cover = tw.instance_variable_get(:@cover)
    check "in battle: dodges the battle menus, hides for skill/item lists, ends at the status bar",
          dodge.include?(sc.instance_variable_get(:@actor_command_window)) && cover.include?(sc.instance_variable_get(:@skill_window)) &&
          cover.include?(sc.instance_variable_get(:@item_window)) && tw.y + tw.height == sc.instance_variable_get(:@info_viewport).rect.y
  end

  # Enemies (bosses and normal ones): never covered. A stand-in enemy sprite: a picture with clear
  # padding around the visible part, placed like the game's battlers
  # (bottom-centre on its spot).
  boss_id = $data_enemies.index { |en| en && en.note =~ /<Boss HP Meter>/ }
  pixel_reads = 0
  make_boss = lambda do |vis_left, vis_right, foot = 316, pic_w = 700, pic_h = 300, id = boss_id|
    bm = Bitmap.new(pic_w, pic_h)
    cx = (vis_left + vis_right) / 2                   # the battler stands at the middle of what's visible
    l, r = vis_left - (cx - pic_w / 2), vis_right - (cx - pic_w / 2)
    bm.define_singleton_method(:get_pixel) { |x, y| pixel_reads += 1; Color.new(0, 0, 0, x >= l && x < r && y >= 40 ? 255 : 0) }
    sp = Sprite.new
    sp.bitmap = bm
    sp.src_rect = Rect.new(0, 0, pic_w, pic_h)
    sp.ox = pic_w / 2; sp.oy = pic_h; sp.x = cx; sp.y = foot
    sp.zoom_x = sp.zoom_y = 1.0; sp.mirror = false   # the real defaults (the stub has none)
    sp.define_singleton_method(:mirror=) { |v| @mirror = v }; sp.define_singleton_method(:mirror) { @mirror }
    en = Game_Enemy.new(0, id)
    sp.define_singleton_method(:battler) { en }
    [sp, en]
  end
  clear_of = lambda { |w, l, t, r, b| w.x + w.width <= l || w.x >= r || w.y + w.height <= t || w.y >= b }
  $game_system.boss_hp_meter[0, 3] = [165, 310, true]
  menu = Window_Base.new(0, 140, 120, 180); menu.openness = 0     # the battle menu, closed
  sprites = []
  win = Window_TurnOrder.new(367, [menu], [], lambda { sprites })

  boss, en = make_boss.(232, 456); sprites = [boss]     # a typical boss: 224 px visible, in the middle
  win.update
  check "a boss in the middle: the panel goes beside it (x #{win.x}..#{win.x + win.width})", win.visible && clear_of.(win, 232, 0, 456, 316)
  check "...on the side with room, right next to the screen edge", win.x + win.width == Graphics.width
  check "...and not over the battle menu's spot either", clear_of.(win, 0, 140, 120, 320)
  menu.openness = 255; x0 = win.x; win.update
  check "opening the battle menu doesn't move it in a boss fight", win.x == x0
  menu.openness = 0

  boss, en = make_boss.(300, 520); sprites = [boss]      # boss on the right: room on the left
  win.update
  check "a boss to the right: the panel is on its left, past the menu's spot (x #{win.x}, #{win.width} wide)", win.visible && win.x >= 120 && clear_of.(win, 296, 0, 520, 316)
  check "...and ends above the boss HP bar and name (bottom #{win.y + win.height})", win.y + win.height <= 310 - TurnOrder::BOSS_BAR[1]
  rows = 0
  win.contents.define_singleton_method(:fill_rect) { |*args| rows = [rows, args[1] + args[3]].max; super(*args) }
  win.instance_variable_set(:@rows, nil); win.refresh
  check "...with the list cut to the shorter panel", rows <= win.contents.height

  boss, en = make_boss.(240, 650); sprites = [boss]      # very wide: only the menu's spot is free
  win.update
  check "a very wide boss: the panel uses the battle menu's spot (x #{win.x}, #{win.width} wide)", win.visible && win.x == 0 && clear_of.(win, 240, 0, 650, 316)
  menu.openness = 255; win.update
  check "...and hides while the menu is open", !win.visible
  menu.openness = 0; win.update
  check "...and comes back when it closes", win.visible

  boss, en = make_boss.(24, 650); sprites = [boss]       # fills the screen (the few biggest bosses)
  win.update
  check "a boss filling the screen: the panel hides rather than cover it", !win.visible

  boss, en = make_boss.(232, 456); sprites = [boss]
  win.update
  creates = 0
  win.define_singleton_method(:create_contents) { creates += 1; super() }
  40.times { |i| boss.zoom_y = 1.0 + 0.03 * Math.sin(i / 3.0); win.update }
  check "a breathing boss doesn't make the panel resize (#{creates} resizes in 40 frames)", creates == 0
  reads = pixel_reads; 20.times { win.update }
  check "a boss's picture is measured once, not every frame", pixel_reads == reads
  boss.mirror = true; win.update
  check "a flipped boss is measured the right way round", clear_of.(win, 232, 0, 456, 316)
  boss.mirror = false

  en.hp = 0; en.add_state(en.death_state_id) rescue nil; win.update
  check "boss defeated: the panel goes back to the left edge, full width", win.visible && win.x == TurnOrder::PANEL_X && win.width == TurnOrder::PANEL_WIDTH
  $game_system.boss_hp_meter[2] = false

  # Normal enemies count the same
  normal_id = $data_enemies.index { |en| en && en.id > 0 && !en.battler_name.empty? && en.note !~ /<Boss HP Meter>/ }
  a1, e1 = make_boss.(300, 380, 300, 300, 260, normal_id)     # a group of three in the middle
  a2, e2 = make_boss.(400, 470, 300, 300, 260, normal_id)
  a3, e3 = make_boss.(490, 560, 300, 300, 260, normal_id)
  sprites = [a1, a2, a3]
  win.update
  check "normal enemies: never under the panel (x #{win.x}, #{win.width} wide)", win.visible && [[300, 380], [400, 470], [490, 560]].all? { |l, r| clear_of.(win, l, 0, r, 300) }
  check "...and the full height again without a boss bar", win.y + win.height == 367
  e1.hp = 0; e1.add_state(e1.death_state_id) rescue nil
  e3.hp = 0; e3.add_state(e3.death_state_id) rescue nil
  win.update
  check "when enemies die, the panel takes the room they leave (#{win.width} wide)", win.visible && win.width == TurnOrder::PANEL_WIDTH && clear_of.(win, 400, 0, 470, 300)
  a4, e4 = make_boss.(130, 250, 300, 300, 260, normal_id); e4.hide
  sprites << a4; x0 = win.x; win.update
  check "a hidden enemy doesn't count until it appears", win.x == x0
  e4.appear; win.update
  check "...and is avoided once it does (x #{win.x}, #{win.width} wide)", win.visible && clear_of.(win, 130, 0, 250, 300) && clear_of.(win, 400, 0, 470, 300)
  e2.hp = 0; e2.add_state(e2.death_state_id) rescue nil
  e4.hp = 0; e4.add_state(e4.death_state_id) rescue nil
  win.update
  check "all enemies gone: back to the left edge", win.x == TurnOrder::PANEL_X
  [win, menu].each(&:dispose)
end

finish
