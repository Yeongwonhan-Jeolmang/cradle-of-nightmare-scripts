#==============================================================================
# ** Kuroha, the Raven Katana                 Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Adds an endgame katana with six Sekiro-style arts:
#      Ichimonji .......... heavy overhead strike; very likely to Stagger,
#                           and steadies you (clears your own Stagger and
#                           Stun, immune to both until your next action)
#      Ichimonji: Double .. an even harder overhead strike, followed by a
#                           second strike that is a full Ichimonji
#      Ashina Cross ....... from the sheath, a cross-shaped cut: always
#                           hits, always critical
#      Dragon Flash ....... a draw-cut and its shockwaves: 4 hits on one
#                           enemy, through guard
#      Mikiri Counter ..... a stance: physical hits do half damage, and the
#                           first one is answered with a devastating cut
#                           that inflicts Bleed (3 turns) and Stagger+
#      One Mind ........... a cut, the click of the sheath, then a storm of
#                           slashes on every enemy, through guard
#      Floating Passage ... flowing slashes on every enemy (two, two, then a
#                           heavier last cut); cheap, and gives some TP back
#      Shadowrush ......... a long lunging thrust into one enemy: Light Bleed,
#                           more damage to a bleeding enemy, and you vault off
#                           it (much harder to hit until your next action)
#      Shadowfall ......... only while airborne from Shadowrush: a spinning
#                           drop onto every enemy, twice
#      Sakura Dance ....... three wide slashes on every enemy, each stronger
#                           than the last; Stagger, then Lacerated (2 turns)
#      Whirlwind Slash .... a spinning two-hit attack on every enemy, through
#                           guard; more damage to Guard Broken enemies, and it
#                           interrupts most spells being charged
#      Mortal Draw ........ pay 30% of your HP and MP and draw the cursed red
#                           blade: one devastating cut that always hits
#      Spiral Passage ..... Floating Passage's shockwave form: 4, 3, then 4
#                           hits on every enemy, through guard
#    Its normal attack is a quick katana cut that can Stagger and Bleed.
#
#  GETTING IT
#    Raven of the Blade (the invasion boss in the Damp Ruins, Nightglow
#    Mines) always drops it. Already beaten it on this save? It's added to
#    your bag the next time you load.
#
#  INSTALL
#    1. Copy the Graphics folder next to this file into the game folder
#       (it adds Graphics\System\Katana_Icons.png; nothing is replaced).
#       The arts' animations use the game's own pictures and sounds.
#    2. Insert this script in a new slot directly ABOVE "Main".
#    Works on its own; it doesn't need the script pack or the Mod Menu.
#
#  UNINSTALL
#    Just remove the script. Saves still load: without the mod the katana is
#    simply gone (its slot reads as empty, the bag hides it). The one in the
#    bag comes back if you reinstall; an equipped one doesn't, so unequip it
#    first if you might reinstall.
#
#==============================================================================

module Katana
  #============================================================================
  # SETTINGS
  #============================================================================

  DROP_ENEMY = 276                 # Raven of the Blade
  # Self switches that mean that boss is already beaten (map, event, switch)
  BEATEN     = [[324, 14, "B"], [324, 14, "C"]]
  GIVE_IF_ALREADY_BEATEN = true    # give it on load to saves past that boss

  # Database slots the mod uses. They sit past the game's own entries; only
  # change them if a game update fills those slots.
  WEAPON_ID  = 600
  SKILL_BASE = 2100                # 24 skills: 2100-2123
  STATE_BASE = 1100                # 6 states: 1100-1105
  ANIM_BASE  = 2100                # 21 animations: 2100-2120
  ICON_ROW   = 132                 # icons added to the icon sheet at this row

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  ICON         = ICON_ROW * 16     # the katana
  ICON_SHEATH  = ICON + 1          # sheathed (arts drawn from the sheath)

  # skills
  ATTACK       = SKILL_BASE        # normal attack while equipped
  ICHIMONJI    = SKILL_BASE + 1
  ICHI_DOUBLE  = SKILL_BASE + 2
  ICHI_FOLLOW  = SKILL_BASE + 3    # Double's second strike (hidden)
  ASHINA_CROSS = SKILL_BASE + 4
  DRAGON_FLASH = SKILL_BASE + 5
  MIKIRI       = SKILL_BASE + 6
  MIKIRI_CUT   = SKILL_BASE + 7    # the counter (hidden)
  ONE_MIND     = SKILL_BASE + 8
  STEADY_SELF  = SKILL_BASE + 9    # Ichimonji's effect on you (hidden)
  FLOATING     = SKILL_BASE + 10
  FLOAT_FINAL  = SKILL_BASE + 11   # Floating Passage's last cut (hidden)
  SHADOWRUSH   = SKILL_BASE + 12
  VAULT_SELF   = SKILL_BASE + 13   # Shadowrush's vault (hidden)
  SAKURA       = SKILL_BASE + 14
  SAKURA_2     = SKILL_BASE + 15   # its second and third slashes (hidden)
  SAKURA_3     = SKILL_BASE + 16
  WHIRLWIND    = SKILL_BASE + 17
  MORTAL_DRAW  = SKILL_BASE + 18
  SPIRAL       = SKILL_BASE + 19
  SPIRAL_2     = SKILL_BASE + 20   # its second and third bursts (hidden)
  SPIRAL_3     = SKILL_BASE + 21
  SHADOWFALL   = SKILL_BASE + 22
  LAND_SELF    = SKILL_BASE + 23   # Shadowfall's landing (hidden)
  ARTS = [ICHIMONJI, ICHI_DOUBLE, ASHINA_CROSS, DRAGON_FLASH, MIKIRI, ONE_MIND, FLOATING, SHADOWRUSH,
          SHADOWFALL, SAKURA, WHIRLWIND, MORTAL_DRAW, SPIRAL]

  # states
  ST_MIKIRI    = STATE_BASE        # Mikiri stance
  ST_STEADY    = STATE_BASE + 1    # steadied by Ichimonji
  LIGHT_BLEED  = STATE_BASE + 2    # Shadowrush's bleed (resisted like Bleed)
  ST_VAULT     = STATE_BASE + 3    # vaulted off the enemy (Shadowrush)
  LACERATED_2  = STATE_BASE + 4    # Sakura Dance's Lacerated (2 turns; resisted like Lacerated)
  INTERRUPTED  = STATE_BASE + 5    # Whirlwind Slash: cancels a spell being charged (resisted like Stun)

  # the game's states used
  STUN, BLEED, STAGGER, STAGGER_PLUS, HEMORRHAGE, GUARD_BREAK, LACERATED = 8, 28, 37, 42, 27, 88, 202
  # new states resisted exactly like one of the game's
  RESISTED_AS = { LIGHT_BLEED => BLEED, LACERATED_2 => LACERATED, INTERRUPTED => STUN }

  # animations
  A_SLASH, A_ICHI, A_ICHI_DOUBLE, A_ICHI_FOLLOW, A_CROSS, A_DRAGON,
    A_MIKIRI_STANCE, A_MIKIRI_CUT, A_ONE_MIND, A_FLOATING, A_FLOAT_FINAL,
    A_SHADOWRUSH, A_SAKURA_1, A_SAKURA_2, A_SAKURA_3, A_WHIRLWIND, A_MORTAL,
    A_SPIRAL_1, A_SPIRAL_2, A_SPIRAL_3, A_SHADOWFALL = (ANIM_BASE..ANIM_BASE + 20).to_a
  ANIMS = (ANIM_BASE..ANIM_BASE + 20).to_a

  # The same resistances every weapon of the game has (other weapons'
  # stance buffs that mustn't carry over).
  WEAPON_RESISTS = [279, 261, 262, 787, 789, 802, 785, 788, 791, 793]

  #--------------------------------------------------------------------------
  # * Database objects
  #--------------------------------------------------------------------------
  def self.feature(code, data_id, value)
    f = RPG::BaseItem::Feature.new
    f.code = code; f.data_id = data_id; f.value = value
    f
  end

  def self.effect(code, data_id, value1, value2 = 0.0)
    e = RPG::UsableItem::Effect.new
    e.code = code; e.data_id = data_id; e.value1 = value1; e.value2 = value2
    e
  end
  def self.add_state(id, chance); effect(21, id, chance); end
  def self.remove_state(id);      effect(22, id, 1.0); end
  def self.flat_damage(amount);   effect(11, 1, 0.0, -amount); end  # extra HP damage, like the game's weapons
  # Several tries at a state, the way the game's own weapon skills push
  # Stagger through a boss's resistance (each try: chance x the target's rate).
  def self.tries(id, chance, n); Array.new(n) { add_state(id, chance) }; end

  # A blank entry (fills the gap between the game's last entry and ours).
  def self.blank(klass, id)
    o = klass.new
    o.id = id if o.respond_to?(:id=)
    o.name = "" if o.respond_to?(:name=)
    o
  end

  # Puts obj at id, padding with blank entries. Refuses to overwrite a slot
  # the game itself uses (see the settings).
  def self.place(list, id, obj, klass)
    old = list[id]
    if old && old.respond_to?(:name) && !old.name.to_s.empty? && !(old.respond_to?(:note) && old.note.to_s.include?("<katana mod>"))
      msgbox("Kuroha (katana mod): #{klass.name.split('::').last} slot #{id} is already used by the game (#{old.name}).\nChange the slot numbers at the top of the Katana script.") rescue nil
      return
    end
    (list.size...id).each { |i| list[i] = blank(klass, i) }
    obj.id = id
    list[id] = obj
  end

  # The game's help windows don't wrap text, so break the descriptions into
  # lines that fit (measured with the game's font, colour codes left out).
  HELP_WIDTH = 600   # a full-width help window holds 616 pixels of text; a little to spare
  def self.wrap(text, width = HELP_WIDTH)
    return text if text.to_s.empty?
    bmp = Bitmap.new(1, 1) rescue nil
    measure = lambda do |t|
      plain = t.gsub(/\\[A-Za-z]+\[\d+\]/, "")
      bmp ? bmp.text_size(plain).width : plain.size * 9
    end
    lines = []
    text.split(/\r?\n/).each do |para|
      line = ""
      para.split(" ").each do |word|
        try = line.empty? ? word : "#{line} #{word}"
        if !line.empty? && measure.call(try) > width
          lines << line
          line = word
        else
          line = try
        end
      end
      lines << line
    end
    bmp.dispose if bmp
    lines.join("\r\n")
  end

  def self.skill(id, name, desc, opts)
    s = RPG::Skill.new
    s.name = name
    s.icon_index = opts[:icon] || ICON
    s.description = wrap(desc)
    s.features = []
    s.note = "<katana mod>\n<无需装备>\n" + (opts[:note] || "")
    s.stype_id = opts.key?(:stype) ? opts[:stype] : 1
    s.mp_cost = opts[:mp] || 0
    s.tp_cost = opts[:tp] || 0
    s.message1 = opts[:msg] || " uses #{name}!"
    s.message2 = ""
    s.required_wtype_id1 = 0
    s.required_wtype_id2 = 0
    s.scope = opts[:scope] || 1
    s.occasion = opts[:occasion] || 1
    s.speed = opts[:speed] || 0
    s.success_rate = 100
    s.repeats = opts[:repeats] || 1
    s.tp_gain = opts[:tp_gain] || 0
    s.hit_type = opts.key?(:hit) ? opts[:hit] : 1
    s.animation_id = opts[:anim] || 0
    d = RPG::UsableItem::Damage.new
    d.type = opts[:formula] ? 1 : 0
    d.element_id = opts[:element] || -1
    d.formula = opts[:formula] || "0"
    d.variance = opts[:variance] || 8
    d.critical = opts[:formula] ? true : false
    s.damage = d
    s.effects = opts[:effects] || []
    place($data_skills, id, s, RPG::Skill)
  end

  def self.state(id, name, opts)
    st = RPG::State.new
    st.name = name
    st.icon_index = opts[:icon] || ICON
    st.description = "" if st.respond_to?(:description=)
    st.features = opts[:features] || []
    st.note = "<katana mod>\n<state_face = 0>\n" + (opts[:note] || "")
    st.restriction = 0
    st.priority = 60
    st.remove_at_battle_end = true
    st.remove_by_restriction = false
    st.auto_removal_timing = 1           # at the end of the bearer's action
    st.min_turns = st.max_turns = opts[:turns] || 1
    st.remove_by_damage = false
    st.chance_by_damage = 100
    st.remove_by_walking = false
    st.steps_to_remove = 100
    st.message1 = opts[:msg] || ""
    st.message2 = opts[:msg] || ""
    st.message3 = ""
    st.message4 = opts[:end_msg] || ""
    place($data_states, id, st, RPG::State)
    st
  end

  #--------------------------------------------------------------------------
  # * The katana
  #--------------------------------------------------------------------------
  def self.add_weapon
    w = RPG::Weapon.new
    w.name = "Kuroha"
    w.icon_index = ICON
    w.description = "A katana that belonged to the Raven of the Blade. Light, " \
      "perfectly balanced, and sharp enough to part falling feathers. " \
      "Its arts ask that you stop hesitating. Normal attack can inflict " \
      "\\C[21]Stagger\\C[0] and \\C[10]Bleed\\C[0]. High critical chance."
    w.description = wrap(w.description)
    w.note = "<katana mod>\n<普通攻击技能: #{ATTACK}>"
    w.price = 0
    w.etype_id = 0
    w.wtype_id = 1
    w.animation_id = A_SLASH
    w.params = [0, 0, 110, 10, 0, 0, 12, 5]
    f = []
    f << feature(31, 1, 0)                     # physical
    f << feature(21, 2, 1.25)                  # ATK x125%
    f << feature(22, 0, 0.08)                  # hit +8%
    f << feature(22, 2, 0.12)                  # critical +12%
    f << feature(32, BLEED, 0.15)              # attacks: 15% Bleed
    ARTS.each { |id| f << feature(43, id, 0) } # the six arts
    WEAPON_RESISTS.each { |id| f << feature(14, id, 0) }
    w.features = f
    place($data_weapons, WEAPON_ID, w, RPG::Weapon)
  end

  #--------------------------------------------------------------------------
  # * Skills
  #--------------------------------------------------------------------------
  def self.add_skills
    skill(ATTACK, "Katana Slash", "Deals damage to one enemy.",
      :stype => 0, :anim => A_SLASH, :tp_gain => 4, :msg => " attacks!",
      :formula => "15 + a.atk * 5.5 - b.def * 2 + b.mhp * 0.003",
      :note => "<critical damage: +20%>\n<ce_before_damage: 228>",
      :effects => [add_state(0, 1.0), add_state(STAGGER, 1.75), flat_damage(100), add_state(HEMORRHAGE, 0.0)])

    skill(ICHIMONJI, "Ichimonji",
      "A heavy overhead strike on one enemy. High chance to inflict \\C[21]Stagger\\C[0], small chance to \\C[21]Stun\\C[0]. " \
      "Steadies you: removes your own Stagger and Stun, and you resist both until your next action.",
      :tp => 20, :anim => A_ICHI, :tp_gain => 2,
      :formula => "30 + a.atk * 8 - b.def * 2 + b.mhp * 0.004",
      :note => "<冷却时间 2>\n<critical damage: +15%>\n<使用者効果 #{STEADY_SELF}>",
      :effects => tries(STAGGER, 10.0, 3) + [add_state(STUN, 0.3), flat_damage(150)])

    skill(ICHI_DOUBLE, "Ichimonji: Double",
      "Ichimonji perfected with a follow-up strike. The first strike is even heavier; " \
      "the second is a full Ichimonji. Both have a high chance to inflict \\C[21]Stagger\\C[0]. " \
      "Steadies you like Ichimonji.",
      :tp => 30, :anim => A_ICHI_DOUBLE, :tp_gain => 2,
      :formula => "40 + a.atk * 10 - b.def * 2 + b.mhp * 0.005",
      :note => "<冷却时间 3>\n<critical damage: +15%>\n<katana follow-up: #{ICHI_FOLLOW}>\n<使用者効果 #{STEADY_SELF}>",
      :effects => tries(STAGGER, 10.0, 3) + [add_state(STUN, 0.4), flat_damage(180)])

    skill(ICHI_FOLLOW, "Ichimonji", "", :stype => 0, :anim => A_ICHI_FOLLOW, :msg => "",
      :formula => "30 + a.atk * 8 - b.def * 2 + b.mhp * 0.004",
      :note => "<critical damage: +15%>",
      :effects => tries(STAGGER, 10.0, 3) + [add_state(STUN, 0.3), flat_damage(150)])

    skill(ASHINA_CROSS, "Ashina Cross",
      "From the sheath, draw the blade at high speed and cut a cross into one enemy. " \
      "\\C[17]Always hits\\C[0] and is \\C[17]always critical\\C[0] (critical damage +60%). " \
      "Chance to inflict \\C[21]Stagger\\C[0].",
      :tp => 35, :anim => A_CROSS, :icon => ICON_SHEATH,
      :formula => "40 + a.atk * 12 - b.def * 2 + b.mhp * 0.005",
      :note => "<冷却时间 4>\n<絶対命中>\n<critical rate: +100%>\n<critical damage: +60%>",
      :effects => [add_state(STAGGER, 10.0), flat_damage(200)])

    skill(DRAGON_FLASH, "Dragon Flash",
      "Draw from the sheath in a single flash and send its shockwaves into one enemy: " \
      "\\C[17]4 hits\\C[0] that ignore Guard. Each hit can inflict \\C[21]Stagger\\C[0].",
      :tp => 40, :anim => A_DRAGON, :icon => ICON_SHEATH, :repeats => 4, :element => 8,
      :formula => "20 + a.atk * 4.2 - b.def * 1.5 + b.mhp * 0.002",
      :note => "<冷却时间 4>\n<防御状态无视率:100>\n<critical damage: +10%>",
      :effects => [add_state(STAGGER, 10.0), flat_damage(60)])

    skill(MIKIRI, "Mikiri Counter",
      "See the attack coming. Until your next action, physical attacks deal \\C[17]half damage\\C[0] " \
      "to you, and the first one is answered with a devastating cut that inflicts " \
      "\\C[10]Bleed\\C[0] (3 turns) and \\C[21]Stagger+\\C[0].",
      :tp => 15, :anim => A_MIKIRI_STANCE, :scope => 11, :hit => 0,
      :note => "<冷却时间 3>",
      :effects => [add_state(ST_MIKIRI, 1.0)])

    skill(MIKIRI_CUT, "Mikiri Counter", "", :stype => 0, :anim => A_MIKIRI_CUT, :msg => "",
      :formula => "40 + a.atk * 10 - b.def * 2 + b.mhp * 0.005",
      :note => "<絶対命中>\n<critical damage: +30%>",
      :effects => tries(BLEED, 10.0, 3) + [add_state(STAGGER_PLUS, 10.0), flat_damage(200)])

    skill(ONE_MIND, "One Mind",
      "One cut, then the blade returns to its sheath, and a storm of slashes falls on " \
      "\\C[17]every enemy\\C[0] at a god-like speed: \\C[17]5 hits\\C[0] each, ignoring Guard. " \
      "Each hit can inflict \\C[21]Stagger\\C[0].",
      :tp => 60, :anim => A_ONE_MIND, :icon => ICON_SHEATH, :scope => 2, :repeats => 5,
      :formula => "15 + a.atk * 3 - b.def * 1.5 + b.mhp * 0.0015",
      :note => "<冷却时间 6>\n<消耗mp: 15%>\n<防御状态无视率:100>",
      :effects => [add_state(STAGGER, 3.0), flat_damage(40)])

    skill(STEADY_SELF, "Steady", "", :stype => 0, :scope => 11, :hit => 0, :msg => "",
      :effects => [remove_state(STAGGER), remove_state(STUN), add_state(ST_STEADY, 1.0)])

    skill(FLOATING, "Floating Passage",
      "Flowing slashes across \\C[17]every enemy\\C[0]: two, two more, then a heavier last cut. " \
      "Cheaper and a little weaker than One Mind; restores some TP. Can inflict \\C[21]Stagger\\C[0].",
      :tp => 30, :anim => A_FLOATING, :scope => 2, :repeats => 4, :tp_gain => 12,
      :formula => "10 + a.atk * 2.4 - b.def * 1.5 + b.mhp * 0.001",
      :note => "<冷却时间 3>\n<katana follow-up: #{FLOAT_FINAL}>",
      :effects => [add_state(STAGGER, 2.0), flat_damage(25)])

    skill(FLOAT_FINAL, "Floating Passage", "", :stype => 0, :scope => 2, :anim => A_FLOAT_FINAL, :msg => "",
      :formula => "20 + a.atk * 4.5 - b.def * 1.5 + b.mhp * 0.002",
      :note => "<critical damage: +15%>",
      :effects => [add_state(STAGGER, 6.0), flat_damage(60)])

    skill(SHADOWRUSH, "Shadowrush",
      "A lunging thrust into one enemy, then vault off it. Inflicts \\C[10]Light Bleed\\C[0] (3 turns); " \
      "\\C[17]50% more damage\\C[0] to a bleeding enemy. Leaves you \\C[17]Airborne\\C[0]: much harder to hit until your next action.",
      :tp => 25, :anim => A_SHADOWRUSH, :icon => ICON,
      :formula => "(b.state?(#{BLEED}) || b.state?(#{HEMORRHAGE}) || b.state?(#{LIGHT_BLEED}) ? 1.5 : 1.0) * (25 + a.atk * 7 - b.def * 2 + b.mhp * 0.004)",
      :note => "<冷却时间 3>\n<critical damage: +20%>\n<使用者効果 #{VAULT_SELF}>",
      :effects => tries(LIGHT_BLEED, 10.0, 2) + [add_state(STAGGER, 3.0), flat_damage(120)])

    skill(VAULT_SELF, "Vault", "", :stype => 0, :scope => 11, :hit => 0, :msg => "",
      :effects => [add_state(ST_VAULT, 1.0)])

    bleeding = "(b.state?(#{BLEED}) || b.state?(#{HEMORRHAGE}) || b.state?(#{LIGHT_BLEED}) ? 1.5 : 1.0)"
    skill(SHADOWFALL, "Shadowfall",
      "Only while \\C[17]Airborne\\C[0] (after Shadowrush): drop out of the air in a spinning slash onto " \
      "\\C[17]every enemy\\C[0], twice. \\C[17]50% more damage\\C[0] to bleeding enemies. " \
      "Can inflict \\C[21]Stagger\\C[0]. Lands you (ends Airborne).",
      :tp => 25, :anim => A_SHADOWFALL, :scope => 2, :repeats => 2, :icon => ICON,
      :formula => "#{bleeding} * (15 + a.atk * 4.5 - b.def * 1.5 + b.mhp * 0.002)",
      :note => "<冷却时间 3>\n<katana needs state: #{ST_VAULT}>\n<使用者効果 #{LAND_SELF}>\n<critical damage: +15%>",
      :effects => [add_state(STAGGER, 3.0), flat_damage(60)])

    skill(LAND_SELF, "Land", "", :stype => 0, :scope => 11, :hit => 0, :msg => "",
      :effects => [remove_state(ST_VAULT)])

    # Sakura Dance: three slashes that build momentum (each a separate strike)
    sakura = lambda do |id, mult, last, anim|
      skill(id, "Sakura Dance", id == SAKURA ?
        "Tomoe's dance: three wide, leaping slashes across \\C[17]every enemy\\C[0], each stronger than the last. " \
        "Every slash has a high chance to inflict \\C[21]Stagger\\C[0]; the last inflicts \\C[21]Lacerated\\C[0] (2 turns). " \
        "Very expensive." : "",
        :stype => (id == SAKURA ? 1 : 0), :tp => (id == SAKURA ? 70 : 0), :scope => 2, :anim => anim, :icon => ICON,
        :msg => (id == SAKURA ? nil : ""),
        :formula => "#{mult} * (18 + a.atk * 3.4 - b.def * 1.5 + b.mhp * 0.0015)",
        :note => (id == SAKURA ? "<冷却时间 6>\n<消耗mp: 20%>\n" : "") +
                 { SAKURA => "<katana follow-up: #{SAKURA_2}>", SAKURA_2 => "<katana follow-up: #{SAKURA_3}>" }[id].to_s,
        :effects => tries(STAGGER, 10.0, 3) + (last ? tries(LACERATED_2, 10.0, 2) : []) + [flat_damage(60)])
    end
    sakura.call(SAKURA, 1.0, false, A_SAKURA_1)
    sakura.call(SAKURA_2, 1.2, false, A_SAKURA_2)
    sakura.call(SAKURA_3, 1.5, true, A_SAKURA_3)

    skill(WHIRLWIND, "Whirlwind Slash",
      "Spin and cut twice through \\C[17]every enemy\\C[0], ignoring Guard. \\C[17]60% more damage\\C[0] to enemies " \
      "with \\C[21]Guard Break\\C[0]. \\C[17]Interrupts\\C[0] most spells being charged (as often as the enemy can be Stunned).",
      :tp => 15, :anim => A_WHIRLWIND, :scope => 2, :repeats => 2,
      :formula => "(b.state?(#{GUARD_BREAK}) ? 1.6 : 1.0) * (10 + a.atk * 2.6 - b.def * 1.5 + b.mhp * 0.001)",
      :note => "<冷却时间 1>\n<防御状态无视率:100>",
      :effects => [add_state(INTERRUPTED, 1.0), add_state(STAGGER, 1.0), flat_damage(30)])

    skill(MORTAL_DRAW, "Mortal Draw",
      "Draw the cursed blade. Costs \\C[10]30% of current HP and MP\\C[0] (never fatal) and TP. " \
      "One devastating cut that \\C[17]always hits\\C[0] and ignores Guard, adding half the HP it took. " \
      "Moderate chance to \\C[21]Stun\\C[0].",
      :tp => 40, :anim => A_MORTAL, :icon => ICON_SHEATH,
      :formula => "80 + a.atk * 20 - b.def * 2 + b.mhp * 0.008 + (a.respond_to?(:katana_sacrifice) ? a.katana_sacrifice.to_i * 0.5 : 0)",
      :note => "<冷却时间 5>\n<katana life cost: 30%>\n<katana mind cost: 30%>\n<絶対命中>\n<防御状态无视率:100>\n<critical damage: +25%>",
      :effects => [add_state(STUN, 0.8), add_state(STAGGER, 3.0), flat_damage(250)])

    # Spiral Passage: three bursts of shockwaves (4, 3, 4 hits)
    spiral = lambda do |id, hits, nxt, anim|
      skill(id, "Spiral Passage", id == SPIRAL ?
        "Floating Passage as shockwaves: \\C[17]4, 3, then 4 hits\\C[0] on \\C[17]every enemy\\C[0], ignoring Guard. " \
        "Each hit a little weaker, far more in total. " \
        "Can inflict \\C[21]Stagger\\C[0]. Very expensive." : "",
        :stype => (id == SPIRAL ? 1 : 0), :tp => (id == SPIRAL ? 80 : 0), :scope => 2, :repeats => hits, :anim => anim, :icon => ICON,
        :msg => (id == SPIRAL ? nil : ""),
        :formula => "10 + a.atk * 2.35 - b.def * 1.5 + b.mhp * 0.001",
        :note => (id == SPIRAL ? "<冷却时间 7>\n<消耗mp: 20%>\n" : "") + "<防御状态无视率:100>" + (nxt ? "\n<katana follow-up: #{nxt}>" : ""),
        :effects => [add_state(STAGGER, 1.5), flat_damage(20)])
    end
    spiral.call(SPIRAL, 4, SPIRAL_2, A_SPIRAL_1)
    spiral.call(SPIRAL_2, 3, SPIRAL_3, A_SPIRAL_2)
    spiral.call(SPIRAL_3, 4, nil, A_SPIRAL_3)
  end

  #--------------------------------------------------------------------------
  # * States
  #--------------------------------------------------------------------------
  def self.add_states
    state(ST_MIKIRI, "Mikiri", :icon => ICON_SHEATH, :turns => 2,
      :msg => " watches for the attack...",
      :note => "<被动反击技能 #{MIKIRI_CUT}>",
      :features => [feature(22, 6, 1.0),          # counter rate +100%
                    feature(23, 6, 0.5)])         # physical damage taken x50%
    state(ST_STEADY, "Steady", :icon => ICON, :turns => 2,
      :features => [feature(14, STAGGER, 0), feature(14, STUN, 0)])
    # Like the game's Bleed, half as strong: 2% HP a turn, Bloodstain/Beast x110%.
    bleed = $data_states[BLEED]
    state(LIGHT_BLEED, "Light Bleed", :icon => (bleed ? bleed.icon_index : ICON), :turns => 3,
      :msg => " is bleeding lightly!", :end_msg => "",
      :note => "<Element Damage Plus Rate: 16, 10%>",
      :features => [feature(22, 7, -0.02), feature(11, 16, 1.1), feature(11, 11, 1.1)])
    $data_states[LIGHT_BLEED].priority = 97 if $data_states[LIGHT_BLEED]
    state(ST_VAULT, "Airborne", :icon => ICON, :turns => 2,
      :features => [feature(22, 1, 0.35)])        # evasion +35%
    # The game's Lacerated, for 2 turns instead of 7.
    lac = $data_states[LACERATED]
    state(LACERATED_2, lac ? lac.name : "Lacerated", :icon => (lac ? lac.icon_index : ICON), :turns => 2,
      :msg => (lac ? lac.message1 : ""), :features => (lac ? lac.features.map { |f| feature(f.code, f.data_id, f.value) } : []))
    # Interrupted: adding it cancels a spell being charged (the battle system's own <詠唱キャンセル>).
    state(INTERRUPTED, "Interrupted", :icon => ($data_states[STUN] ? $data_states[STUN].icon_index : ICON), :turns => 1,
      :note => "<詠唱キャンセル>\n<詠唱中止文=katana>")   # message below (the tag can't hold spaces)
  end

  #--------------------------------------------------------------------------
  # * Animations
  #--------------------------------------------------------------------------
  # Built from the game's own animation sheets (Graphics\Animations) and the
  # sounds its swords use, in the game's style: 15 frames a second, like
  # every other animation. Patterns 0-99 come from the first sheet, 100 and
  # up from the second.
  def self.anim(id, name, frames, position, sheet1, hue1, sheet2 = "", hue2 = 0)
    a = RPG::Animation.new
    a.name = name
    a.animation1_name = sheet1
    a.animation1_hue = hue1
    a.animation2_name = sheet2
    a.animation2_hue = hue2
    a.position = position
    a.frame_max = frames
    @cells = Array.new(frames) { [] }
    @timings = []
    yield
    a.frames = @cells.map do |list|
      fr = RPG::Animation::Frame.new
      fr.cell_max = list.size
      t = Table.new(list.size, 8)
      list.each_with_index { |c, i| 8.times { |k| t[i, k] = c[k] } }
      fr.cell_data = t
      fr
    end
    a.timings = @timings
    place($data_animations, id, a, RPG::Animation)
  end

  # pattern on frame f (16 at most per frame); blend 1 = add, like the game's
  def self.cell(f, pattern, x = 0, y = 0, zoom = 100, angle = 0, mirror = 0, opacity = 255, blend = 1)
    return if f < 0 || f >= @cells.size || @cells[f].size >= 16
    @cells[f] << [pattern, x.round, y.round, zoom.round, angle.round, mirror, opacity.round, blend]
  end

  # one pattern per frame, starting at f
  def self.run(f, patterns, x = 0, y = 0, zoom = 100, angle = 0, mirror = 0, opacity = 255)
    patterns.each_with_index { |p, i| cell(f + i, p, x, y, zoom, angle, mirror, opacity) }
  end

  def self.se(f, name, volume = 80, pitch = 100)
    timing(f, RPG::SE.new(name, volume, pitch), 0, nil, 0)
  end

  # scope: 1 target, 2 screen
  def self.flash(f, scope, rgba, duration)
    timing(f, RPG::SE.new("", 100, 100), scope, Color.new(*rgba), duration)
  end

  def self.timing(f, sound, scope, color, duration)
    t = RPG::Animation::Timing.new
    t.frame = f; t.se = sound; t.flash_scope = scope
    t.flash_color = color || Color.new(255, 255, 255, 255); t.flash_duration = duration
    @timings << t
  end

  def self.add_animations
    # Normal attack: a white diagonal cut (Sword11) and a pale hit.
    anim(A_SLASH, "Katana: Slash", 9, 1, "Sword11", 0, "30FPS_AC2Q006_Hit", 200) do
      run(0, [15, 16, 17, 18, 19], 0, 0, 110)
      run(2, [100, 101, 102, 103, 104], 0, 0, 70)
      se(0, "Sword4", 65, 100)
      se(1, "Slash1", 50, 120)
      se(1, "Slash7", 60, 110)
      flash(2, 1, [255, 255, 255, 102], 5)
    end

    # Ichimonji: one heavy downward cleave (blue) and a burst where it lands.
    anim(A_ICHI, "Katana: Ichimonji", 15, 1, "30FPS_AC2Q004_Cleave", 180, "30FPS_AC2Q002_Blow", 320) do
      run(0, (0..12).to_a, 0, -20, 150)
      run(5, (106..112).to_a, 0, 30, 120)
      se(0, "Sword4", 60, 90)
      se(1, "風切り音（重）", 70, 100)
      se(4, "斩 (9)", 85, 90)
      se(4, "刀剑碰撞2", 55, 90)
      flash(4, 1, [255, 255, 255, 102], 6)
      flash(4, 2, [255, 255, 255, 25], 4)
    end

    # Ichimonji: Double, first strike: the same cleave, bigger and heavier.
    anim(A_ICHI_DOUBLE, "Katana: Ichimonji Double", 15, 1, "30FPS_AC2Q004_Cleave", 180, "30FPS_AC2Q002_Blow", 320) do
      run(0, (0..12).to_a, 0, -26, 175)
      run(5, (106..112).to_a, 0, 34, 145)
      se(0, "Sword4", 65, 85)
      se(1, "風切り音（重）", 80, 90)
      se(4, "斩 (9)", 95, 80)
      se(4, "刀剑碰撞2", 65, 80)
      flash(4, 1, [255, 255, 255, 120], 7)
      flash(4, 2, [255, 255, 255, 34], 5)
    end

    # Ichimonji: Double, follow-up: a quicker second cleave from the other side.
    anim(A_ICHI_FOLLOW, "Katana: Ichimonji (follow-up)", 12, 1, "30FPS_AC2Q004_Cleave", 180, "30FPS_AC2Q002_Blow", 320) do
      run(0, (2..12).to_a, 16, -20, 150, 0, 1)
      run(3, (106..112).to_a, 0, 30, 120)
      se(0, "風切り音（重）", 70, 110)
      se(2, "斩 (9)", 90, 95)
      se(2, "剣打ち合い (5)", 55, 80)
      flash(2, 1, [255, 255, 255, 102], 6)
    end

    # Ashina Cross: the sheathed stance (click), the draw, two thin cuts in a
    # cross (tktk_Sword_2), then the X itself (tktk_Sword_4).
    anim(A_CROSS, "Katana: Ashina Cross", 16, 1, "tktk_Sword_4", 0, "tktk_Sword_2", 0) do
      run(0, [0, 1, 1, 0], -70, 10, 60)
      run(4, [100, 101, 102, 103, 104], 0, 0, 220, 45)
      run(5, [100, 101, 102, 103, 104], 0, 0, 220, -45)
      run(6, [7, 8, 9, 10, 11], 0, 0, 170)
      se(0, "Equip3", 60, 90)
      se(4, "Sword4", 70, 110)
      se(5, "Slash1", 60, 120)
      se(6, "斩 (9)", 90, 100)
      se(6, "刀剑碰撞2", 60, 100)
      flash(6, 1, [255, 255, 255, 120], 6)
      flash(6, 2, [255, 255, 255, 34], 5)
    end

    # Dragon Flash: the click of the sheath, a horizontal draw-flash, and four
    # shockwaves (the flash, flying in) that burst on the target (tktk_Sword_44).
    anim(A_DRAGON, "Katana: Dragon Flash", 26, 1, "tktk_Sword_10", 0, "tktk_Sword_44", 0) do
      run(0, [1, 1, 1], -160, 0, 60)
      run(3, [1, 2, 3, 4, 5, 6], 0, 0, 220)
      [4, 8, 12, 16].each_with_index do |start, k|
        [1, 2, 2].each_with_index { |p, i| cell(start + i, p, -220 + i * 75, 0, k == 3 ? 170 : 140) }
        hit = start + 3
        run(hit, k == 3 ? (101..108).to_a : [101, 102, 103, 104, 105], 0, 0, k == 3 ? 150 : 115)
        se(hit, k == 3 ? "刀剑碰撞2" : "斩 (9)", 80, k == 3 ? 85 : 100 + k * 5)
        se(hit, "Slash1", 45, 120 + k * 5) unless k == 3
        flash(hit, 1, [255, 255, 255, 102], 4)
      end
      se(0, "Equip3", 60, 90)
      se(3, "Sword4", 75, 90)
      se(3, "Slash10", 60, 100)
      flash(19, 2, [200, 240, 255, 40], 5)
    end

    # Mikiri stance (on you; in the middle of the screen): the red eye glint
    # of the game's Focus Stance.
    anim(A_MIKIRI_STANCE, "Katana: Mikiri", 12, 3, "SD-眼", 0) do
      run(2, [0, 1, 2, 3, 4], 0, 0, 250)
      se(0, "Equip3", 60, 90)
      se(2, "Sword4", 55, 85)
      se(2, "冰冻 (4)", 50, 150)
      se(2, "Saint9", 60, 120)
      se(3, "金属 (2)", 60, 50)
      flash(2, 2, [187, 0, 17, 75], 10)
    end

    # Mikiri counter: the clash, a stomp, then a red cut through the enemy.
    anim(A_MIKIRI_CUT, "Katana: Mikiri Counter", 16, 1, "tktk_Sword_35", 0, "30FPS_AC2Q006_Hit", 0) do
      run(0, [100, 101, 102, 103, 104], 0, 30, 80)
      run(3, (1..12).to_a, 0, 0, 160)
      se(0, "剣打ち合い (5)", 75, 100)
      se(0, "VD_盾で攻撃を防ぐ_03s", 55, 85)
      se(3, "刀斩 血", 90, 100)
      se(5, "血しぶき・飛び散る01", 70, 100)
      flash(0, 1, [255, 255, 255, 102], 3)
      flash(4, 1, [255, 50, 50, 120], 6)
    end

    # One Mind: one wide cut, the click of the sheath, then the storm of
    # slashes (tktk_Sword_24) across the whole field.
    anim(A_ONE_MIND, "Katana: One Mind", 34, 3, "tktk_Sword_24", 0, "tktk_Sword_2", 0) do
      run(0, [100, 101, 102, 103, 104], 0, 0, 450, 10)
      [[-180, -30, 12], [0, 10, 9], [180, -20, 15]].each do |x, y, start|
        run(start, (0..14).to_a, x, y, 200)
      end
      rng = Random.new(42)
      (10..26).each do |f|
        run(f, [101, 102, 103], rng.rand(460) - 230, rng.rand(220) - 110, 180 + rng.rand(80), rng.rand(180)) if f.even?
        se(f, ["Slash1", "Sword4", "斩 (9)"][f % 3], 55, 90 + rng.rand(50)) if f.even?
      end
      se(0, "Sword4", 80, 90)
      se(1, "Slash10", 65, 100)
      se(6, "Equip3", 70, 110)
      se(7, "金属 (2)", 60, 50)
      se(29, "刀剑碰撞2", 85, 80)
      flash(1, 2, [255, 255, 255, 25], 4)
      flash(29, 2, [255, 255, 255, 68], 8)
    end

    # Floating Passage: flowing slashes across the field, two, then two more
    # (blue, then white, Sword11), alternating sides like a dance.
    anim(A_FLOATING, "Katana: Floating Passage", 14, 3, "Sword11", 0) do
      run(0, [0, 1, 2, 3, 4], -150, 0, 190)
      run(2, [6, 7, 8, 9, 10], 40, -10, 190, 0, 1)
      run(7, [15, 16, 17, 18, 19], 150, 10, 210, 20)
      run(9, [21, 22, 23, 24, 25], -40, 0, 210, -20, 1)
      se(0, "Sword4", 60, 110)
      se(2, "Slash1", 55, 125)
      se(7, "Sword4", 60, 100)
      se(9, "Slash1", 55, 120)
      [0, 2, 7, 9].each { |f| flash(f + 1, 1, [255, 255, 255, 85], 3) }
    end

    # Floating Passage, the last cut: one wide curved slash and its sparkle (Sword10).
    anim(A_FLOAT_FINAL, "Katana: Floating Passage (last cut)", 14, 3, "Sword10", 0) do
      run(0, [0, 1, 2, 3, 4], 0, 0, 320)
      run(4, (5..13).to_a, 0, 0, 240)
      se(0, "風切り音（重）", 65, 110)
      se(1, "斩 (9)", 85, 95)
      se(1, "Slash7", 60, 100)
      flash(1, 1, [255, 255, 255, 102], 5)
      flash(1, 2, [255, 255, 255, 34], 5)
    end

    # Shadowrush: a dash, the thrust driving in (tktk_Sword_4), a bloody burst.
    anim(A_SHADOWRUSH, "Katana: Shadowrush", 14, 1, "tktk_Sword_4", 0, "30FPS_AC2Q006_Hit", 0) do
      run(0, [0, 0], -230, 0, 100)
      [1, 2, 3, 4, 5].each_with_index { |p, i| cell(1 + i, p, -200 + i * 45, 0, 180) }
      run(6, [6], 10, 0, 170)                       # the tip driving through (no cross: that is Ashina Cross)
      run(6, [100, 101, 102, 103, 104, 105], 10, 0, 110)
      se(0, "風切り音（重）", 70, 120)
      se(5, "Sword4", 70, 120)
      se(5, "刀斩 血", 85, 110)
      se(7, "血しぶき・飛び散る01", 60, 110)
      flash(6, 1, [255, 60, 60, 120], 5)
    end

    # Shadowfall: the leap's front flip, the blade tracing a white wheel as it
    # falls ("file (8)" arcs, turned a quarter each frame, with a fading
    # trail), then one heavy downward cut and a shockwave ring spreading over
    # the ground where it lands (tktk_Sword_8).
    anim(A_SHADOWFALL, "Katana: Shadowfall", 22, 3, "file (8)", 0, "tktk_Sword_8", 0) do
      9.times do |i|
        y = -250 + i * 25
        zoom = 150 + i * 10
        cell(i, 2, 0, y, zoom, -i * 90)                          # the blade
        cell(i, 3, 0, y - 25, zoom, -(i - 1) * 90, 0, 150) if i > 0   # its trail
        cell(i, 7, 0, y, zoom * 0.8, -i * 90 + 180, 0, 110)      # the far side of the wheel
      end
      run(9, [1, 2, 3, 4], 0, -10, 300, 100)                     # the cut down onto them
      run(9, [6, 7, 8, 9], 20, 0, 240, 120, 1, 170)
      run(10, [102, 103, 104], 0, 40, 230)                       # the burst where it lands...
      run(12, (105..109).to_a, 0, 50, 420)                       # ...and the ring over the ground
      se(0, "風切り音（重）", 65, 120)
      se(3, "風切り音（重）", 65, 130)
      se(6, "風切り音（重）", 70, 140)
      se(9, "Sword4", 75, 90)
      se(9, "斩 (9)", 90, 90)
      se(10, "Earth4", 70, 120)
      se(11, "Slash1", 55, 110)
      flash(9, 1, [255, 255, 255, 140], 5)
      flash(10, 2, [200, 220, 255, 70], 8)
    end

    # Sakura Dance: three leaping crescent slashes (tktk_Sword_40, cherry pink),
    # each wider than the last, with petals scattering (tktk_Sword_6).
    sakura = [[A_SAKURA_1, 1, 240, 0, -120], [A_SAKURA_2, 2, 290, 1, 120], [A_SAKURA_3, 3, 360, 0, 0]]
    sakura.each do |id, n, zoom, mirror, x|
      anim(id, "Katana: Sakura Dance (#{n})", n == 3 ? 18 : 13, 3, "tktk_Sword_40", 30, "tktk_Sword_6", 30) do
        run(0, (0..8).to_a, x, -20, zoom, n == 3 ? 90 : 0, mirror)
        run(1, (0..8).to_a, x + (mirror == 1 ? -30 : 30), 10, zoom * 0.7, n == 3 ? 90 : 0, mirror, 160) if n >= 2
        [[-90, -40], [60, -70], [130, 30], [-30, 60]].first(n + 1).each_with_index do |(px, py), i|
          run(3 + i, (100..111).to_a, px, py, 70 + n * 15)
        end
        se(0, "風切り音（重）", 65, 120 + n * 5)
        se(1, "Sword4", 70, 110 + n * 5)
        se(2, n == 3 ? "斩 (9)" : "Slash1", n == 3 ? 85 : 60, n == 3 ? 100 : 125)
        se(3, "Saint9", 35, 150) if n == 3
        flash(2, 1, [255, 170, 210, 110], 5)
        flash(2, 2, [255, 150, 200, 50], n == 3 ? 10 : 4)
      end
    end

    # Whirlwind Slash: a full spin, twice: a white ring (tktk_Sword_14) whirling
    # around with two curved cuts through it (Sword11).
    anim(A_WHIRLWIND, "Katana: Whirlwind Slash", 18, 3, "tktk_Sword_14", 0, "Sword11", 0) do
      (0..8).each { |i| cell(i, i, 0, 0, 330, i * 40) }
      (0..8).each { |i| cell(8 + i, i, 0, 0, 360, -i * 40, 1) }
      run(2, [115, 116, 117, 118, 119], 0, 0, 260)
      run(10, [115, 116, 117, 118, 119], 0, 0, 280, 180, 1)
      se(0, "Wind7", 70, 130)
      se(2, "Sword4", 70, 115)
      se(8, "Wind7", 60, 140)
      se(10, "Slash1", 60, 125)
      flash(3, 1, [255, 255, 255, 100], 4)
      flash(11, 1, [255, 255, 255, 100], 4)
    end

    # Mortal Draw: the screen darkens red as the cursed blade comes out of its
    # sheath, then one enormous crimson crescent (tktk_Sword_1) and a red
    # burst (tktk_Sword_29) on the enemy.
    anim(A_MORTAL, "Katana: Mortal Draw", 26, 1, "tktk_Sword_1", 0, "tktk_Sword_29", 0) do
      se(0, "Darkness3", 70, 70)
      se(2, "金属 (2)", 70, 70)
      flash(0, 2, [120, 0, 0, 140], 16)
      run(8, (0..7).to_a, 0, -20, 330, 200)
      run(9, (0..7).to_a, 0, -20, 250, 200, 0, 140)
      run(11, (100..114).to_a, 0, 0, 230)
      se(8, "風切り音（重）", 80, 70)
      se(9, "斩 (9)", 100, 80)
      se(10, "刀斩 血", 90, 90)
      se(12, "血しぶき・飛び散る01", 70, 90)
      flash(9, 1, [255, 40, 40, 200], 8)
      flash(9, 2, [255, 0, 0, 90], 8)
    end

    # Spiral Passage: shockwaves. Four streaks bursting into rings
    # (tktk_Sword_16), three crossing cuts (Sword10), then four spiralling
    # bursts (tktk_Sword_28) across the field.
    anim(A_SPIRAL_1, "Katana: Spiral Passage (1)", 18, 3, "tktk_Sword_16", 0) do
      [[-150, -30], [140, -50], [-60, 40], [90, 50]].each_with_index do |(x, y), i|
        run(i * 2, (0..14).to_a.first(18 - i * 2), x, y, 170)
        se(i * 2, "Sword4", 55, 120 + i * 5)
      end
      se(7, "Wind7", 55, 120)
      [7, 9, 11, 13].each { |f| flash(f, 1, [200, 230, 255, 80], 3) }
    end
    anim(A_SPIRAL_2, "Katana: Spiral Passage (2)", 16, 3, "Sword10", 0) do
      [[-110, 0, 0, 0], [110, -20, 60, 1], [0, 10, -45, 0]].each_with_index do |(x, y, ang, m), i|
        run(i * 2, [0, 1, 2, 3, 4], x, y, 300, ang, m)
        run(i * 2 + 4, (5..12).to_a, x, y, 180)
        se(i * 2, "Slash1", 60, 115 + i * 10)
        flash(i * 2 + 2, 1, [200, 230, 255, 90], 3)
      end
      se(4, "斩 (9)", 70, 120)
    end
    anim(A_SPIRAL_3, "Katana: Spiral Passage (3)", 22, 3, "tktk_Sword_28", 0, "tktk_Sword_16", 0) do
      [[0, 0], [-160, -40], [160, -40], [0, 50]].each_with_index do |(x, y), i|
        run(i * 2, (0..17).to_a.first(22 - i * 2), x, y, i == 0 ? 320 : 220, i * 30)
        se(i * 2, i == 0 ? "風切り音（重）" : "Sword4", 70, 110 + i * 5)
      end
      run(0, (107..114).to_a, 0, 0, 400)
      se(1, "斩 (9)", 85, 110)
      se(8, "Earth4", 55, 140)
      flash(1, 2, [180, 230, 255, 70], 8)
      [1, 3, 5, 7].each { |f| flash(f, 1, [255, 255, 255, 100], 3) }
    end
  end

  #--------------------------------------------------------------------------
  # * Boss drop
  #--------------------------------------------------------------------------
  def self.add_drop
    e = $data_enemies[DROP_ENEMY]
    return unless e
    return if e.drop_items.any? { |d| d.kind == 2 && d.data_id == WEAPON_ID }
    d = e.drop_items.find { |x| x.kind == 0 }
    unless d
      d = RPG::Enemy::DropItem.new
      e.drop_items << d
    end
    d.kind = 2; d.data_id = WEAPON_ID; d.denominator = 1
  end

  #--------------------------------------------------------------------------
  # * Lookups
  #--------------------------------------------------------------------------
  def self.follow_up(item)
    return nil unless item.is_a?(RPG::Skill) && item.note.include?("<katana follow-up:")
    item.note[/<katana follow-up:\s*(\d+)>/, 1].to_i
  end

  def self.needs_state(item)
    item.is_a?(RPG::Skill) && item.note.include?("<katana needs state:") ? item.note[/<katana needs state:\s*(\d+)>/, 1].to_i : nil
  end

  def self.life_cost(item)
    item.is_a?(RPG::Skill) && item.note.include?("<katana life cost:") ? item.note[/<katana life cost:\s*(\d+)%>/, 1].to_i : 0
  end

  def self.mind_cost(item)
    item.is_a?(RPG::Skill) && item.note.include?("<katana mind cost:") ? item.note[/<katana mind cost:\s*(\d+)%>/, 1].to_i : 0
  end

  def self.beaten?
    BEATEN.any? { |k| $game_self_switches[k] }
  end

  def self.owned?
    $game_party.has_item?($data_weapons[WEAPON_ID], true)
  end

  # English status names for the game's Observe command and other help.
  def self.add_state_help
    return unless defined?(StateHelp) && StateHelp.const_defined?(:States)
    StateHelp::States[ST_MIKIRI] = "<Mikiri>\nPhysical damage taken*50% / The next physical attack is countered with " \
      "Mikiri Counter: Bleed (3 turns) and Stagger+"
    StateHelp::States[ST_STEADY] = "<Steady>\nImmune to Stagger and Stun until your next action"
    StateHelp::States[LIGHT_BLEED] = "<Light Bleed>\nLose a little HP / Bloodstain*110% / Beast*110%"
    StateHelp::States[ST_VAULT] = "<Airborne>\nEvasion +35% until your next action / Allows Shadowfall"
    StateHelp::States[LACERATED_2] = (StateHelp::States[LACERATED] || "<Lacerated>\nPhysical attacks*115% / Bleed, Hemorrhage*200%") + " (2 turns)"
    StateHelp::States[INTERRUPTED] = "<Interrupted>\nA spell being charged is cancelled"
  end
end

#==============================================================================
# The katana's data is added as each database file loads, before any other
# script reads it, so notes, cooldowns, counters etc. all see it.
#==============================================================================
alias katana_load_data load_data
def load_data(filename)
  data = katana_load_data(filename)
  case File.basename(filename.to_s)
  when /\A(BT_)?Animations\.rvdata2\z/ then $data_animations = data; Katana.add_animations
  when /\A(BT_)?Skills\.rvdata2\z/     then $data_skills = data; Katana.add_skills
  when /\A(BT_)?States\.rvdata2\z/     then $data_states = data; Katana.add_states
  when /\A(BT_)?Weapons\.rvdata2\z/    then $data_weapons = data; Katana.add_weapon
  when /\A(BT_)?Enemies\.rvdata2\z/    then $data_enemies = data; Katana.add_drop
  end
  data
end

#==============================================================================
# Icons: the katana's two icons are added to the icon sheet.
#==============================================================================
module Cache
  class << self
    alias katana_system system
    def system(filename)
      bmp = katana_system(filename)
      return bmp unless filename == "Iconset"
      return @katana_iconset if @katana_iconset && !@katana_iconset.disposed? && @katana_source.equal?(bmp)
      extra = katana_system("Katana_Icons") rescue nil
      return bmp unless extra
      rows = [bmp.height / 24 + (bmp.height % 24 > 0 ? 1 : 0), Katana::ICON_ROW + 1].max
      big = Bitmap.new(bmp.width, rows * 24)
      big.blt(0, 0, bmp, bmp.rect)
      big.blt(0, Katana::ICON_ROW * 24, extra, extra.rect)
      @katana_iconset.dispose if @katana_iconset && !@katana_iconset.disposed?
      @katana_source = bmp
      @katana_iconset = big
    end
  end
end

#==============================================================================
# Ichimonji: Double's second strike, and the end of the Mikiri stance.
#==============================================================================
class Scene_Battle < Scene_Base
  alias katana_invoke_item invoke_item
  def invoke_item(target, item)
    @katana_hit << target if @katana_hit && !@katana_following
    katana_invoke_item(target, item)
  end

  alias katana_use_item use_item
  def use_item
    action = @subject && @subject.current_action
    item = action && action.item
    @katana_hit = []
    katana_use_item
    follow = item && Katana.follow_up(item)
    katana_follow_up($data_skills[follow]) if follow
    @katana_hit = nil
  end

  # Follow-up strikes: the same enemies again, if they're still standing,
  # and on to the next stage if that one has a follow-up too (Sakura Dance,
  # Spiral Passage).
  def katana_follow_up(skill, depth = 0)
    return unless skill && @subject && @subject.alive? && depth < 5
    targets = @katana_hit.uniq.select { |t| t.alive? && t.exist? }
    return if targets.empty?
    @katana_following = true
    show_animation(targets, skill.animation_id)
    targets.each { |t| skill.repeats.times { invoke_item(t, skill) } }
    refresh_status
    @katana_following = false
    nxt = Katana.follow_up(skill)
    katana_follow_up($data_skills[nxt], depth + 1) if nxt
  ensure
    @katana_following = false
  end

  alias katana_invoke_counter_attack invoke_counter_attack
  def invoke_counter_attack(target, item)
    katana_invoke_counter_attack(target, item)
    target.remove_state(Katana::ST_MIKIRI) if target.state?(Katana::ST_MIKIRI)   # one counter per stance
  end
end

#==============================================================================
# Getting it: from the boss, or on load if that boss is already beaten.
#==============================================================================
class Game_System
  attr_accessor :katana_given
end

class Scene_Map < Scene_Base
  alias katana_post_start post_start
  def post_start
    katana_post_start
    katana_give_if_beaten
  end

  def katana_give_if_beaten
    return unless Katana::GIVE_IF_ALREADY_BEATEN
    return if $game_system.katana_given
    return unless Katana.beaten?
    $game_system.katana_given = true
    return if Katana.owned?
    $game_party.gain_item($data_weapons[Katana::WEAPON_ID], 1)
    $game_message.add("You find \\C[17]Kuroha\\C[0], the Raven of the Blade's katana.")
  end
end

class Game_Party < Game_Unit
  alias katana_gain_item gain_item
  def gain_item(item, amount, *rest)            # other scripts add arguments
    katana_gain_item(item, amount, *rest)
    $game_system.katana_given = true if item && amount > 0 && item.is_a?(RPG::Weapon) && item.id == Katana::WEAPON_ID && $game_system
  end
end

Katana.add_state_help

#==============================================================================
# The mod's own states are resisted exactly like one of the game's (Light
# Bleed like Bleed, the short Lacerated like Lacerated, Interrupted like
# Stun), so bosses shrug them off the same way.
#==============================================================================
class Game_BattlerBase
  alias katana_state_rate state_rate
  def state_rate(state_id)
    katana_state_rate(Katana::RESISTED_AS[state_id] || state_id)
  end

  alias katana_state_resist? state_resist?
  def state_resist?(state_id)
    like = Katana::RESISTED_AS[state_id]
    return katana_state_resist?(like) || katana_state_resist?(state_id) if like
    katana_state_resist?(state_id)
  end

end

class Game_Actor < Game_Battler
  # Shadowfall: only while Airborne.
  alias katana_skill_conditions_met? skill_conditions_met?
  def skill_conditions_met?(skill)
    return false unless katana_skill_conditions_met?(skill)
    need = Katana.needs_state(skill)
    !need || state?(need)
  end
end

#==============================================================================
# Mortal Draw: pays a share of the current HP and MP (never fatal) and
# remembers the HP paid, which the cut adds to its damage.
#==============================================================================
class Game_Battler < Game_BattlerBase
  attr_reader :katana_sacrifice

  alias katana_pay_skill_cost pay_skill_cost
  def pay_skill_cost(skill)
    katana_pay_skill_cost(skill)
    life, mind = Katana.life_cost(skill), Katana.mind_cost(skill)
    @katana_sacrifice = 0
    if life > 0
      paid = [(hp * life / 100.0).floor, hp - 1].min
      @katana_sacrifice = [paid, 0].max
      # the pack's God Mode lets skill HP costs through when it's set to
      @godmode_paying_cost = GodMode::ALLOW_HP_COSTS if defined?(GodMode::ALLOW_HP_COSTS)
      begin
        self.hp -= @katana_sacrifice
      ensure
        @godmode_paying_cost = false
      end
    end
    self.mp -= (mp * mind / 100.0).floor if mind > 0
  end
end

#==============================================================================
# Whirlwind Slash's interrupt message (the battle system's tag can't hold
# spaces, so the text comes from here).
#==============================================================================
class RPG::State
  if method_defined?(:chant_cancel_message)
    alias katana_chant_cancel_message chant_cancel_message
    def chant_cancel_message
      @id == Katana::INTERRUPTED ? "'s spell is interrupted!" : katana_chant_cancel_message
    end
  end
end
