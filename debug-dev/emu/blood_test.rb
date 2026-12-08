require_relative 'harness'
m91 = load_data("Data/Map091.rvdata2")
puddle = m91.events[1].pages[0].list
step_on = lambda do
  $game_player.animation_id = 0
  it = Game_Interpreter.new; it.setup(puddle, 1)
  frames = 0; anim = 0
  while it.running? && frames < 120
    it.update; frames += 1
    anim = $game_player.animation_id if $game_player.animation_id > 0
    $game_player.animation_id = 0   # no screen: let the animation end
  end
  anim
end
leader = $game_party.leader
StealthMode.set(true); StealthMode.maintain
check "Stealth Mode puts you in stealth", leader.state?(189)
f = step_on.call
check "puddle with Stealth Mode: stealth kept", leader.state?(189)
check "puddle with Stealth Mode: no stagger animation (#{f})", f == 0
if defined?(ModSettings)
  ModSettings.set(:mm_StealthMode_IGNORE_BLOOD, false)
  f = step_on.call
  check "setting off in the Mod Menu: normal behaviour (stealth lost, stagger anim #{f})", !leader.state?(189) && f == 42
  ModSettings.set(:mm_StealthMode_IGNORE_BLOOD, true)
end
StealthMode.set(false); StealthMode.remove_sneak
leader.result.clear; leader.add_state(189); puts "    before: state189=#{leader.state?(189)} enabled=#{StealthMode.enabled?} ignore=#{StealthMode.ignore_blood?}"
f = step_on.call
check "Stealth Mode off: the game's stealth breaks as normal (stagger anim #{f})", !leader.state?(189) && f == 42
finish
