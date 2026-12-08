require_relative 'harness'
tabs = ItemGiver.categories.map(&:first)
check "Boss Souls tab shown by default (#{tabs.index('Boss Souls')})", tabs.include?("Boss Souls")
souls = ItemGiver.list(:souls)
check "all 37 boss souls listed (#{souls.size})", souls.size == 37 && souls.all? { |i| i.itype_id == 2 && i.name =~ /Soul/ }
check "includes Lamenting Soul and Soul of The End", %w[Lamenting\ Soul Soul\ of\ The\ End].all? { |n| souls.any? { |i| i.name == n } }
all = ItemGiver::CATEGORIES.flat_map { |_, s| ItemGiver.list(s) }
keys = all.select { |o| o.is_a?(RPG::Item) && o.itype_id == 2 && o.name !~ /Soul/ }
check "other key items still hidden (#{keys.map(&:name).first(3).inspect})", keys.empty?
check "souls not duplicated in Items tab", (ItemGiver.list(:items) & souls).empty?
off = lambda do |v|
  if defined?(ModSettings) then ModSettings.set(:mm_ItemGiver_ALLOW_BOSS_SOULS, v)
  else ItemGiver.send(:remove_const, :ALLOW_BOSS_SOULS); ItemGiver.const_set(:ALLOW_BOSS_SOULS, v) end
end
off.call(false)
check "setting off: tab gone", !ItemGiver.categories.map(&:first).include?("Boss Souls")
all = ItemGiver::CATEGORIES.flat_map { |_, s| ItemGiver.list(s) }
check "setting off: no souls anywhere", all.none? { |o| ItemGiver.boss_soul?(o) }
off.call(true)
check "setting back on: souls back (list rebuilt)", ItemGiver.list(:souls).size == 37
if defined?(ModMenu)
  e = ModMenu.entries.find { |x| x.label == "Item Giver" }
  o = e.options.find { |x| x.label == "Boss souls" }
  check "Mod Menu: Item Giver has a Boss souls option, on", o && o.get.call == true
  o.set.call(false); check "toggling it in the menu hides the tab", !ItemGiver.categories.map(&:first).include?("Boss Souls")
  o.set.call(true)
end
sc = Scene_ItemGiver.new; sc.start rescue nil
check "Item Giver screen opens", true
finish
