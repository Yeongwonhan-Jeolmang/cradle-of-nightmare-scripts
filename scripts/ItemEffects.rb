#==============================================================================
# ** Item Effects                              Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Press Shift while looking at an item, weapon or armour (item menu,
#    equipment, shops, crafting, battle items, Item Giver) and the help box
#    at the top switches from its description to the exact numbers:
#
#        Restores 1,284 HP  (35% of max HP + 50)
#        Applies Poison: 5–8 turns, 60% chance
#        Resists: Fire 20%, Cold 20%   Immune: Blindness
#
#    Press Shift again for the next page (long ones have two or three),
#    and once more to go back to the description. It stays on the
#    effects view as you move between items until you switch back.
#
#  WHAT IT SHOWS
#    Items:   heal and damage amounts worked out for you (your stats, your
#             Recovery and Item Potency), with the target's part in words;
#             states added or cured with how long they last; buffs and
#             their size (15% a stage in this game); TP, souls, Sanity
#             and items given when that always happens.
#    Gear:    stat bonuses, resistances and weaknesses, immunities, states
#             your attacks inflict, extra element damage, skills it gives,
#             passive states while worn, and the other hidden effects
#             written in the game's notes.
#    Status names and descriptions are the game's own English ones (the
#    ones the "Observe" battle command shows).
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module ItemEffects
  #============================================================================
  # SETTINGS  (the Mod Menu can also change these in-game)
  #============================================================================

  ENABLED    = true   # false = this script does nothing
  TOGGLE_KEY = :A     # :A is Shift. Switches between description and effects
  SHOW_HINT  = true   # small "Shift: effects" note in the corner when it fits

  HINT_SIZE  = 14     # hint text size
  MAX_DETAIL_ROWS = 2 # status descriptions are cut to this many lines

  # Colours (window skin colour numbers, as in \C[n])
  LABEL_COLOR = 16    # "Restores", "Resists" ... (system blue)
  GOOD_COLOR  = 24    # bonuses
  BAD_COLOR   = 25    # penalties
  DIM_COLOR   = 8     # extra detail (status descriptions)

  #============================================================================
  # END OF SETTINGS
  #============================================================================

  # The game's elements in English (same names as Damage Log)
  ELEMENTS = {
     1 => "Physical",     2 => "Pure Magic",    3 => "Fire",
     4 => "Light",        5 => "Water",         6 => "Cold",
     7 => "Lifeflow",     8 => "Wind",          9 => "Lightning",
    10 => "Dark",        11 => "Beast-slaying", 12 => "Pest-slaying",
    13 => "Man-slaying", 14 => "Blunt",        16 => "Bloodstain",
    17 => "Ranged",      18 => "Toxin",        19 => "Phantom Flower",
    20 => "Explosive",   21 => "Opening",      22 => "Finisher",
    23 => "Death Terror",27 => "Projectile",   28 => "Severance",
    29 => "Whip",
  }
  PARAMS  = ["Max HP", "Max MP", "ATK", "DEF", "MAT", "MDF", "AGI", "LUK"]
  XPARAMS = ["Hit", "Evasion", "Critical", "Critical evasion", "Magic evasion", "Magic reflect", "Counter", "HP regen", "MP regen", "TP regen"]
  SPARAMS = ["Aggro", "Guard effect", "Recovery", "Item potency", "MP cost", "TP charge", "Physical damage taken", "Magic damage taken", "Floor damage", "EXP"]
  STATS   = { "mhp" => "max HP", "mmp" => "max MP", "hp" => "current HP", "mp" => "current MP", "tp" => "TP", "atk" => "ATK", "def" => "DEF", "mat" => "MAT", "mdf" => "MDF", "agi" => "AGI", "luk" => "LUK" }
  # Game variables worth naming when an item's common event changes them
  VARIABLES = { 23 => "Sanity", 30 => "Blight", 31 => "Horror", 33 => "Stumble" }

  # Reads a setting: from the Mod Menu if it's installed, else from above.
  def self.opt(name)
    defined?(ModSettings) ? ModSettings.opt(self, name) : const_get(name)
  end

  # 0 = description, 1.. = effects page. Kept while moving between items.
  @page = 0
  class << self; attr_accessor :page; end

  #--------------------------------------------------------------------------
  # * Names
  #--------------------------------------------------------------------------
  def self.cjk?(s)
    s.to_s =~ /\p{Han}/
  end

  def self.guide(id)
    defined?(StateHelp) && StateHelp::States[id] ? StateHelp::States[id].to_s : ""
  end

  # English status name (from the game's Observe guide), or nil for the
  # game's internal states that have none.
  def self.state_name(id)
    st = $data_states[id]
    return nil unless st
    name = guide(id)[/\A\s*<([^>]*)>/, 1].to_s.strip
    name = st.name.to_s.strip if name.empty? || name == "X"
    return nil if name.empty? || name == "X" || cjk?(name)
    name
  end

  # The guide's description of a status, on one line ("" if none).
  def self.state_desc(id)
    d = guide(id).sub(/\A\s*<[^>]*>/, "").gsub(/\r/, "").split("\n").map(&:strip).reject(&:empty?).join(" / ")
    d = d.gsub(/\s*\/\s*(\/\s*)+/, " / ").gsub(/\s*\/\s*\z/, "").gsub(/\s+\//, " /").strip
    cjk?(d) || d == "X" ? "" : d
  end

  def self.skill_name(id)
    sk = $data_skills[id]
    n = sk ? sk.name.to_s.gsub(/[【】|■]/, "").strip : ""
    n.empty? || cjk?(n) ? nil : n
  end

  def self.element(id)
    ELEMENTS[id]
  end

  # How long a status lasts, in the units it counts down in.
  def self.duration(st)
    lo, hi = st.min_turns, st.max_turns
    case st.auto_removal_timing
    when 0 then "until cured"
    when 3
      f = st.respond_to?(:turn_frame) ? st.turn_frame : 60
      a, b = (lo * f / 60.0).round, (hi * f / 60.0).round
      a == b ? "#{a}s" : "#{a}–#{b}s"
    else
      lo == hi ? "#{lo} turn#{lo == 1 ? '' : 's'}" : "#{lo}–#{hi} turns"
    end
  end

  #--------------------------------------------------------------------------
  # * Number formatting
  #--------------------------------------------------------------------------
  def self.num(n)
    n = n.round if n.is_a?(Float) && (n - n.round).abs < 0.05 && n.abs >= 10
    s = n.is_a?(Float) ? ("%.2f" % n).sub(/\.?0+\z/, "") : n.to_s
    int, dec = s.split(".")
    int = int.reverse.scan(/\d{1,3}/).join(",").reverse.sub(/\A/, n < 0 ? "-" : "")
    dec ? "#{int}.#{dec}" : int
  end

  def self.pct(rate)
    num((rate * 1000).round / 10.0) + "%"
  end

  def self.signed_pct(rate)   # 0.05 -> "+5%"
    (rate >= 0 ? "+" : "−") + pct(rate.abs)
  end

  # Who "you" are right now: the actor using the menu or acting in battle.
  def self.user
    a = (BattleManager.actor rescue nil) if $game_party.in_battle
    a || ($game_party.menu_actor rescue nil) || $game_party.members[0]
  end

  #--------------------------------------------------------------------------
  # * Lines: each is an array of [colour, text] pieces; :indent marks
  #   continuation detail.
  #--------------------------------------------------------------------------
  def self.lines_for(item)
    return [] unless item
    l = []
    if item.is_a?(RPG::UsableItem)
      usable_lines(item, l)
    elsif item.is_a?(RPG::EquipItem)
      equip_lines(item, l)
    end
    l
  end

  def self.label(t);  [LABEL_COLOR, t]; end
  def self.plain(t);  [0, t]; end
  def self.good(t);   [GOOD_COLOR, t]; end
  def self.bad(t);    [BAD_COLOR, t]; end
  def self.dim(t);    [DIM_COLOR, t]; end

  #--------------------------------------------------------------------------
  # * Items
  #--------------------------------------------------------------------------
  def self.usable_lines(item, l)
    me = user
    formula_line(item, me, l) if me
    item.effects.each { |e| effect_line(e, item, me, l) }
    common_event_lines(item, l)
    l << [dim("Not used up")] if item.is_a?(RPG::Item) && !item.consumable && !item.key_item? && l.any?
  end

  # Damage or healing from the item's formula.
  def self.formula_line(item, me, l)
    d = item.damage
    return if d.none?
    f = d.formula.to_s.gsub(/\s+/, "")
    return if f =~ /\A-?\d+(\.\d+)?\z/ && f.to_f.abs <= 1   # placeholder formulas
    el = d.element_id > 0 ? element(d.element_id) : nil
    var = d.variance > 0 ? " ±#{d.variance}%" : ""
    if d.recover?
      total = (eval_formula(f, me, me) * me.rec).round rescue nil
      return unless total
      what = d.type == 3 ? "HP" : "MP"
      words = describe(f, me, true)
      t = [label("Restores "), good("#{num(total)} #{what}")]
      t << plain("  (#{words})") if words && words != num(total)
      t << dim(var) unless var.empty?
      l << t
    else
      what = { 1 => "HP damage", 2 => "MP damage", 5 => "HP drain", 6 => "MP drain" }[d.type]
      if f.to_f >= 99999999
        l << [label(what + ": "), bad("kills outright")]
        return
      end
      words = describe(f, me, false) || humanize(f)
      t = [label("#{what}#{el ? " (#{el})" : ''}: "), plain(words)]
      t << dim(var) unless var.empty?
      l << t
    end
  end

  def self.eval_formula(f, a, b)
    v = $game_variables
    [Kernel.eval(f), 0].max.to_f
  end

  # Splits a simple sum like "50+a.atk*0.5-b.def*1.5+b.mhp*0.01" into the
  # part worked out for you and the target's part in words. self_target:
  # the target is you (healing), so everything is worked out.
  ONES = Struct.new(*STATS.keys.map(&:to_sym)).new(*STATS.keys.map { 1 })

  def self.describe(f, me, self_target)
    return nil if f =~ /[()?:<>=!&|]/
    terms = f.scan(/[+-]?[^+-]+/)
    return nil if terms.empty?
    const = 0.0
    parts = []
    v = $game_variables
    terms.each do |t|
      sign = t.start_with?("-") ? -1 : 1
      body = t.sub(/\A[+-]/, "")
      as = body.scan(/a\.(\w+)/).flatten
      bs = body.scan(/b\.(\w+)/).flatten
      stats = self_target ? as + bs : bs
      return nil if stats.size > 1 || (!self_target && as.any? && bs.any?)
      if stats.empty?
        a = me
        const += sign * Kernel.eval(body).to_f   # your stats, worked out
      else
        return nil unless STATS[stats[0]]
        a = b = ONES                                # the stat counts as 1, leaving its multiplier
        a = me if !self_target
        coef = sign * Kernel.eval(body).to_f
        parts << [coef, stats[0]] if coef.abs > 1e-9
      end
    end
    out = []
    out << num(const.round) if const.round != 0 || parts.empty?
    parts.each do |coef, stat|
      who = self_target ? "" : "target's "
      piece = %w[mhp mmp hp mp].include?(stat) ? "#{pct(coef.abs)} of #{who}#{STATS[stat]}" : (coef.abs == 1 ? "#{who}#{STATS[stat]}" : "#{num(coef.abs)}× #{who}#{STATS[stat]}")
      out << (out.empty? ? (coef < 0 ? "−" : "") + piece : (coef < 0 ? "− " : "+ ") + piece)
    end
    out.join(" ")
  rescue
    nil
  end

  # Anything else: the formula with readable names.
  def self.humanize(f)
    s = f.dup
    STATS.each { |k, w| s.gsub!(/a\.#{k}\b/, "your #{w}"); s.gsub!(/b\.#{k}\b/, "target #{w}") }
    s.gsub!(/b\.state\?\((\d+)\)/) { "target has #{state_name($1.to_i) || "state #{$1}"}" }
    s.gsub!(/\.to_i|b\.add_state\(\d+\)/, "")
    s.gsub("*", "×").gsub("?", " ? ").gsub(":", " : ")[0, 120]
  end

  def self.effect_line(e, item, me, l)
    return target_effect_line(e, l) if (1..6).include?(item.scope)   # used on enemies
    case e.code
    when 11, 12   # recover HP / MP
      return if e.value1 == 0 && e.value2 == 0
      mx = me ? (e.code == 11 ? me.mhp : me.mmp) : 0
      v = me ? (mx * e.value1 + e.value2) * me.rec : 0
      v *= me.pha if me && item.is_a?(RPG::Item)
      what = e.code == 11 ? "HP" : "MP"
      words = [e.value1 != 0 ? "#{pct(e.value1.abs)} of max #{what}" : nil, e.value2 != 0 ? num(e.value2.abs.round) : nil].compact.join(" + ")
      if v >= 0
        l << [label("Restores "), good("#{num(v.round)} #{what}"), plain("  (#{words})")]
      else
        l << [label("Costs "), bad("#{num(-v.round)} #{what}"), plain("  (#{words})")]
      end
    when 13
      l << [label("TP "), good("+#{num(e.value1.round)}")]
    when 21
      return if e.data_id == 0
      st = $data_states[e.data_id]
      name = state_name(e.data_id)
      return unless st && name
      chance = e.value1 < 1 ? ", #{pct(e.value1)} chance" : ""
      l << [label("Applies "), plain(name), dim(": #{duration(st)}#{chance}")]
      desc = state_desc(e.data_id)
      l << [:indent, dim(desc)] unless desc.empty?
    when 22
      name = state_name(e.data_id)
      return unless name
      l << [label("Cures "), plain(name), dim(e.value1 < 1 ? " (#{pct(e.value1)} chance)" : "")]
    when 31, 32
      up = e.code == 31
      t = e.value1.to_i
      l << [label(up ? "Buff " : "Debuff "), (up ? good("#{PARAMS[e.data_id]} +15%") : bad("#{PARAMS[e.data_id]} −15%")), dim(" for #{t} turn#{t == 1 ? '' : 's'} (stacks twice)")]
    when 33, 34
      l << [label("Removes "), plain("#{PARAMS[e.data_id]} #{e.code == 33 ? 'buffs' : 'debuffs'}")]
    when 41
      l << [label("Escapes "), plain("from battle")]
    when 42
      l << [label("Permanently "), good("#{PARAMS[e.data_id]} +#{num(e.value1.round)}")]
    when 43
      n = skill_name(e.data_id)
      l << [label("Teaches "), plain(n)] if n
    end
  end

  # Effects of an item used on an enemy: they happen to the target.
  def self.target_effect_line(e, l)
    case e.code
    when 11, 12
      return if e.value1 == 0 && e.value2 == 0
      what = e.code == 11 ? "HP" : "MP"
      words = [e.value1 != 0 ? "#{pct(e.value1.abs)} of its max" : nil, e.value2 != 0 ? num(e.value2.abs.round) : nil].compact.join(" + ")
      neg = e.value1 + e.value2 < 0
      l << [label("Target #{what} "), (neg ? bad("−" + words) : good("+" + words))]
    when 13
      l << [label("Target TP "), plain("#{e.value1 >= 0 ? '+' : '−'}#{num(e.value1.abs.round)}")]
    when 21
      return if e.data_id == 0
      st = $data_states[e.data_id]
      name = state_name(e.data_id)
      return unless st && name
      chance = e.value1 < 1 ? ", #{pct(e.value1)} chance" : ""
      l << [label("Inflicts "), plain(name), dim(": #{duration(st)}#{chance}")]
      desc = state_desc(e.data_id)
      l << [:indent, dim(desc)] unless desc.empty?
    when 22
      name = state_name(e.data_id)
      l << [label("Removes "), plain(name), dim(" from the target")] if name
    when 31, 32
      up = e.code == 31
      t = e.value1.to_i
      l << [label("Target "), (up ? good("#{PARAMS[e.data_id]} +15%") : bad("#{PARAMS[e.data_id]} −15%")), dim(" for #{t} turn#{t == 1 ? '' : 's'}")]
    when 33, 34
      l << [label("Removes "), plain("the target's #{PARAMS[e.data_id]} #{e.code == 33 ? 'buffs' : 'debuffs'}")]
    end
  end

  # What an item's common event always does (anything inside a branch or
  # a choice depends on the situation, so it's left to the description).
  def self.common_event_lines(item, l)
    item.effects.each do |e|
      next unless e.code == 44
      ce_effects(e.data_id, l, 0)
    end
  end

  def self.ce_effects(id, l, depth)
    ce = $data_common_events[id]
    return unless ce && depth < 3
    ce.list.each do |c|
      next unless c.indent == 0
      p = c.parameters
      case c.code
      when 117 then ce_effects(p[0], l, depth + 1)
      when 125   # souls
        next unless p[1] == 0
        n = p[0] == 0 ? p[2] : -p[2]
        l << [label("Souls "), n >= 0 ? good("+#{num(n)}") : bad(num(n))]
      when 122   # Sanity, Horror ...
        name = VARIABLES[p[0]]
        next unless name && p[0] == p[1] && p[3] == 0 && [0, 1, 2].include?(p[2])
        v = p[4]
        l << [label("#{name} "), plain(p[2] == 0 ? "set to #{v}" : (p[2] == 1 ? "+#{v}" : "−#{v}"))]
      when 126, 127, 128   # items given
        next unless p[2] == 0
        obj = [$data_items, $data_weapons, $data_armors][c.code - 126][p[0]]
        next unless obj && !obj.name.to_s.empty? && !cjk?(obj.name)
        n = p[1] == 0 ? p[3] : -p[3]
        l << [label(n >= 0 ? "Gives " : "Takes "), plain("#{obj.name} ×#{n.abs}")]
      when 311, 312   # HP / MP change
        next unless p[3] == 0
        n = p[2] == 0 ? p[4] : -p[4]
        what = c.code == 311 ? "HP" : "MP"
        l << [label(n >= 0 ? "Restores " : "Costs "), (n >= 0 ? good("#{num(n)} #{what}") : bad("#{num(-n)} #{what}"))]
      when 313   # states
        name = state_name(p[3])
        next unless name
        l << [label(p[2] == 0 ? "Applies " : "Cures "), plain(name)]
      when 314
        l << [label("Fully restores "), good("HP and MP, cures states")]
      end
    end
  end

  #--------------------------------------------------------------------------
  # * Weapons and armour
  #--------------------------------------------------------------------------
  def self.equip_lines(item, l)
    stats = []
    item.params.each_with_index do |v, i|
      next if v == 0
      stats << (v > 0 ? good("#{PARAMS[i]} +#{num(v)}") : bad("#{PARAMS[i]} −#{num(-v)}"))
    end
    join_line(l, "Stats: ", stats)

    resist = Hash.new { |h, k| h[k] = [] }
    weak   = Hash.new { |h, k| h[k] = [] }
    rates, xp, sp, immune, onhit, attack_el, skills, other, state_rate = [], [], [], [], [], [], [], [], []
    item.features.each do |f|
      case f.code
      when 11
        n = element(f.data_id)
        next unless n && f.value != 1.0
        (f.value < 1 ? resist : weak)[f.value] << n
      when 12
        other << plain("#{PARAMS[f.data_id]} debuff chance ×#{pct(f.value)}") if f.value != 1.0
      when 13
        n = state_name(f.data_id)
        state_rate << plain("#{n} ×#{pct(f.value)}") if n && f.value != 1.0
      when 14
        n = state_name(f.data_id)
        immune << n if n
      when 21
        next if f.value == 1.0
        rates << (f.value > 1 ? good("#{PARAMS[f.data_id]} ×#{pct(f.value)}") : bad("#{PARAMS[f.data_id]} ×#{pct(f.value)}"))
      when 22
        next if f.value == 0
        xp << (f.value > 0 ? good("#{XPARAMS[f.data_id]} #{signed_pct(f.value)}") : bad("#{XPARAMS[f.data_id]} #{signed_pct(f.value)}"))
      when 23
        next if f.value == 1.0
        better = [6, 7, 8, 4].include?(f.data_id) ? f.value < 1 : f.value > 1   # lower damage taken / MP cost is better
        sp << (better ? good("#{SPARAMS[f.data_id]} ×#{pct(f.value)}") : bad("#{SPARAMS[f.data_id]} ×#{pct(f.value)}"))
      when 31
        n = element(f.data_id)
        attack_el << n if n && f.data_id != 1
      when 32
        n = state_name(f.data_id)
        onhit << plain("#{n} #{pct(f.value)}") if n
      when 34
        other << good("+#{f.value.to_i} attack#{f.value.to_i == 1 ? '' : 's'}")
      when 43
        n = skill_name(f.data_id)
        skills << n if n
      when 61
        other << good("Extra action chance #{pct(f.value)}")
      when 62
        flag = ["Auto battle", "Guard", "Substitute", "Keeps TP"][f.data_id]
        other << plain(flag) if flag
      end
    end
    join_line(l, "Modifiers: ", rates + xp + sp)
    unless resist.empty?
      join_line(l, "Resists: ", resist.sort.map { |r, ns| good("#{ns.uniq.join(', ')} #{pct(1 - r)}") })
    end
    unless weak.empty?
      join_line(l, "Weak to: ", weak.sort.map { |r, ns| bad("#{ns.uniq.join(', ')} +#{pct(r - 1)}") })
    end
    join_line(l, "Immune: ", immune.uniq.map { |n| plain(n) })
    join_line(l, "Status chance: ", state_rate)
    join_line(l, "Attacks: ", attack_el.uniq.map { |n| plain(n) })
    join_line(l, "On hit: ", onhit)
    note_lines(item, l)
    join_line(l, "Skills: ", skills.uniq.map { |n| plain(n) })
    join_line(l, "Also: ", other)
  end

  # Effects written in the item's notes, read by the game's own scripts.
  def self.note_lines(item, l)
    note = item.note.to_s
    dmg = note.scan(/<Element Damage Plus Rate: *(\d+)[ ,]*(-?\d+)%?>/).map { |id, n| (n2 = element(id.to_i)) ? (n.to_i >= 0 ? good("#{n2} +#{n}%") : bad("#{n2} #{n}%")) : nil }.compact
    join_line(l, "Damage dealt: ", dmg)
    note.scan(/<eff:\s*auto_state\s+(\d+)>/i).each do |m|
      id = m[0].to_i
      n = state_name(id)
      next unless n
      l << [label("While worn: "), plain(n)]
      desc = state_desc(id)
      l << [:indent, dim(desc)] unless desc.empty?
    end
    extra = []
    { /<普通攻击技能:\s*(\d+)>/ => "Attack", /<被动反击技能\s*:?\s*(\d+)>/ => "Counter", /<物理闪避时技能:\s*(\d+)/ => "On dodge", /<魔法闪避时技能:\s*(\d+)/ => "On magic dodge", /<guardskill\s+(\d+)>/ => "Guard" }.each do |re, what|
      note.scan(re).each { |m| (n = skill_name(m[0].to_i)) && extra << plain("#{what}: #{n}") }
    end
    note.scan(/<critical state add:\s*(\d+),\s*(\d+)%>/).each { |id, ch| (n = state_name(id.to_i)) && extra << plain("On critical: #{n} #{ch}%") }
    note.scan(/<减少hp消耗比率:\s*(\d+)%>/).each { |m| extra << good("HP costs ×#{m[0]}%") }
    extra << good("Attacks hit all enemies") if note.include?("<普通攻击全体化>")
    note.scan(/<盗窃:\s*\+?(\d+)%>/).each { |m| extra << good("Steal chance +#{m[0]}%") }
    note.scan(/<フレーム速度=(\d+)>/).each { |m| extra << (m[0].to_i >= 100 ? good("Gauge speed ×#{m[0]}%") : bad("Gauge speed ×#{m[0]}%")) }
    join_line(l, "", extra)
  end

  def self.join_line(l, title, parts)
    return if parts.empty?
    line = title.empty? ? [] : [label(title)]
    parts.each_with_index do |p, i|
      line << plain(", ") if i > 0
      line << p
    end
    l << line
  end

  #--------------------------------------------------------------------------
  # * Pages: the lines wrapped to the help box, split into pages that fit.
  #--------------------------------------------------------------------------
  @cache = {}

  def self.pages(item, window)
    return [] unless item && opt(:ENABLED)
    key = [item.class, item.id, window.contents_width, user && user.id, user && [user.mhp, user.mmp, user.rec, user.pha, user.atk, user.mat, user.agi], ($game_variables[274] rescue 0)]
    @cache.clear if @cache.size > 200
    @cache[key] ||= begin
      rows = []
      lines_for(item).each do |ln|
        w = wrap(ln, window)
        if ln.first == :indent && w.size > MAX_DETAIL_ROWS
          w = w[0, MAX_DETAIL_ROWS]
          w[-1] = [w[-1][0].sub(/\\C\[0\]\z/, "…\\C[0]"), w[-1][1]]
        end
        rows.concat(w)
      end
      # Fill pages, but never put a line in a page's last slot if it would
      # cover the "1/2 · Shift" note in the corner: it starts the next page.
      per = window.ie_lines_per_page
      room = window.contents_width - hint_width(window)
      out = [[]]
      rows.each do |str, w|
        out << [] if out.last.size == per || (out.last.size == per - 1 && w > room)
        out.last << str
      end
      out.reject(&:empty?)
    end
  end

  def self.hint_width(window)
    b = window.contents
    old = b.font.size
    b.font.size = HINT_SIZE
    w = b.text_size("Shift: description").width + 8
    b.font.size = old
    w
  end

  # The help box draws letter by letter, so a word is as wide as its
  # letters added up (a little wider than measuring it whole).
  # Each letter's width is measured once per font and size.
  def self.char_width(b, word)
    f = b.font
    tab = (@widths ||= {})[[f.name.to_s, f.size, f.bold]] ||= {}
    word.each_char.inject(0) { |sum, c| sum + (tab[c] ||= b.text_size(c).width) }
  end

  # Word wrap with colours. Returns rows of "\C[n]text" strings.
  def self.wrap(line, window)
    indent = line.first == :indent
    pieces = indent ? line[1..-1] : line
    b = window.contents
    old = b.font.size
    window.reset_font_settings   # measure at the size the text is drawn in
    max = window.contents_width - (indent ? 16 : 0)
    rows = []
    cur = ""
    w = 0
    pieces.each do |color, text|
      text.to_s.split(/(?<= )/).each do |word|
        ww = char_width(b, word)
        if w + ww > max && w > 0
          rows << [indent, cur, w]
          cur = ""
          w = 0
          word = word.lstrip
          ww = char_width(b, word)
        end
        cur += "\\C[#{color}]" + word
        w += ww
      end
    end
    rows << [indent, cur, w] unless cur.empty?
    b.font.size = old
    rows.map { |ind, s, width| [(ind ? "\\PX[16]" : "") + s + "\\C[0]", width + (ind ? 16 : 0)] }
  end
end

#==============================================================================
# ** Window_Help
#    set_item remembers the item; Shift flips between its description and
#    its effects pages.
#==============================================================================
class Window_Help < Window_Base
  def ie_lines_per_page
    [contents.height / line_height, 1].max
  end

  def ie_pages
    @ie_item ? ItemEffects.pages(@ie_item, self) : []
  end

  alias itemeffects_set_item set_item
  def set_item(item)
    return if item && item.equal?(@ie_item)   # same item again: nothing to redraw
    @ie_item = nil
    itemeffects_set_item(item)
    @ie_item = item
    ItemEffects.page = 1 if ItemEffects.page > 1   # a new item starts on its first page
    ie_show if item
  end

  # Something other than an item took the window (a plain set_text).
  alias itemeffects_set_text set_text
  def set_text(text)
    @ie_item = nil unless @ie_setting
    itemeffects_set_text(text)
  end

  def ie_show
    pages = ie_pages
    return unless @ie_item
    if ItemEffects.page > 0 && !pages.empty?
      ItemEffects.page = [ItemEffects.page, pages.size].min
      @ie_setting = true
      itemeffects_set_text(pages[ItemEffects.page - 1].join("\n"))
      @ie_setting = false
    else
      @ie_setting = true
      itemeffects_set_text(@ie_item ? @ie_item.description : "")
      @ie_setting = false
    end
    @ie_drawn = nil
    ie_draw_hint
  end

  alias itemeffects_update update
  def update
    itemeffects_update
    return unless @ie_item && visible && open? && ItemEffects.opt(:ENABLED)
    return unless Input.trigger?(ItemEffects.opt(:TOGGLE_KEY))
    pages = ie_pages
    return if pages.empty?
    ItemEffects.page = ItemEffects.page >= pages.size ? 0 : ItemEffects.page + 1
    Sound.play_cursor
    ie_show
  end

  alias itemeffects_refresh refresh
  def refresh
    itemeffects_refresh
    ie_draw_hint
  end

  # "Shift: effects" / "1/2 · Shift" in the bottom-right corner, when the
  # last line shown leaves room for it.
  def ie_draw_hint
    return unless @ie_item && ItemEffects.opt(:ENABLED) && ItemEffects.opt(:SHOW_HINT)
    pages = ie_pages
    return if pages.empty?
    p = ItemEffects.page
    shown = p > 0 ? pages[p - 1] : @ie_item.description.to_s.split(/\r?\n/)
    t = p == 0 ? "Shift: effects" : (pages.size > 1 ? "#{p}/#{pages.size} · Shift" : "Shift: description")
    old = contents.font.size
    contents.font.size = ItemEffects::HINT_SIZE
    tw = contents.text_size(t).width + 8
    contents.font.size = old
    per = ie_lines_per_page
    if shown.size >= per
      last = shown[per - 1].to_s
      reset_font_settings
      w = ItemEffects.char_width(contents, last.gsub(/\\[A-Za-z]+\[\d+\]/, "")) + last.scan(/\\I\[\d+\]/).size * 24 + last.scan(/\\PX\[(\d+)\]/).flatten.map(&:to_i).inject(0, :+)
      contents.font.size = old
      return if w + tw > contents_width
    end
    contents.font.size = ItemEffects::HINT_SIZE
    change_color(system_color, false)
    contents.draw_text(0, contents.height - ItemEffects::HINT_SIZE - 4, contents.width - 2, ItemEffects::HINT_SIZE + 4, t, 2)
    contents.font.size = old
    change_color(normal_color)
  end
end

#==============================================================================
# ** Window_Base
#    \PX[n] in text moves the pen n pixels right (used to indent detail
#    lines). Added only if nothing else defines it.
#==============================================================================
class Window_Base < Window
  alias itemeffects_process_escape_character process_escape_character
  def process_escape_character(code, text, pos)
    if code.upcase == "PX"
      pos[:x] += obtain_escape_param(text)
    else
      itemeffects_process_escape_character(code, text, pos)
    end
  end
end
