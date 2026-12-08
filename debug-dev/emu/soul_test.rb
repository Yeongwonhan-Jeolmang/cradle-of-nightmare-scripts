require_relative 'harness'
class Scene_SoulEditor; alias t_on_command on_command; def on_command; t_on_command; @amount.openness = 255; end; end
def type(w, *vks); vks.each { |vk| $KEYS_DOWN = [vk]; w.update; $KEYS_DOWN = []; w.update }; end
$game_party.gain_gold(-$game_party.gold); $game_party.gain_gold(1000)
press_vk(0x10, 0x7A)
check "Shift+F11 opens Soul Editor", opened_by(:souleditor_check_open) == Scene_SoulEditor
press_vk(0x7A)
check "plain F11 doesn't open it", opened_by(:souleditor_check_open) == Scene_Map
if defined?(BasketTeleport)
  BasketTeleport.clear_request; press_vk(0x10, 0x7A); SoulEditor.clear_request
  check "Shift+F11 doesn't trigger Teleport", !BasketTeleport.requested?
end
sc = Scene_SoulEditor.new; SceneManager.instance_variable_set(:@scene, sc); sc.start
cmd = sc.instance_variable_get(:@command); amt = sc.instance_variable_get(:@amount); st = sc.instance_variable_get(:@status)
cmd.select(0); sc.on_command
check "amount box opens active", amt.active
type(amt, 0x32, 0x35, 0x30)                       # 2 5 0
check "typing 2,5,0 gives 250", amt.number == 250
type(amt, 0x08); check "backspace -> 25", amt.number == 25
type(amt, 0x65); check "numpad 5 -> 255", amt.number == 255
sc.on_amount_ok; check "add 255 -> 1255", $game_party.gold == 1255
check "back on the command list", cmd.active && !amt.active
cmd.select(1); sc.on_command
check "remove remembers its own last amount (0)", amt.number == 0
type(amt, 0x39, 0x39, 0x39, 0x39, 0x39)
st.refresh
sc.on_amount_ok; check "remove more than you have -> 0", $game_party.gold == 0
cmd.select(1); sc.on_command; type(amt, 0x2E); sc.on_amount_ok
check "removing 0 buzzes and stays open", amt.active && $game_party.gold == 0
sc.on_amount_cancel
cmd.select(2); sc.on_command
type(amt, 0x2E, 0x34, 0x32); sc.on_amount_ok
check "set to 42", $game_party.gold == 42
cmd.select(0); sc.on_command; type(amt, 0x2E)
amt.instance_variable_set(:@digit, 0); $KEYS_DOWN = []; Input.push(:UP) rescue nil
amt.change_digit(9)   # top digit 0 -> 9
check "arrow digit edit -> 9,000,000 (#{amt.number})", amt.number == 9_000_000
type(amt, 0x31); check "typing past the cap is refused", amt.number == 9_000_000
sc.on_amount_ok; check "add 9,000,000 -> 9,000,042", $game_party.gold == 9_000_042
cmd.select(0); sc.on_command; type(amt, 0x2E, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39); sc.on_amount_ok
check "add stops at the game cap 9,999,999 (#{$game_party.max_gold})", $game_party.gold == 9_999_999 && $game_party.max_gold == 9_999_999
check "format", SoulEditor.format(1234567) == "1,234,567" && SoulEditor.format(0) == "0"
if defined?(ModMenu)
  e = ModMenu.entries.find { |x| x.label == "Soul Editor" }
  check "Mod Menu lists Soul Editor (available)", e && e.available?
  map_scene; SceneManager.instance_variable_set(:@stack, [Scene_Map.allocate])
  e.action.call; check "menu button opens it", SceneManager.scene.class == Scene_SoulEditor
  ModMenu.hotkeys = false; SoulEditor.clear_request
  press_vk(0x10, 0x7A)
  r = opened_by(:souleditor_check_open); check "F-key switch OFF blocks Shift+F11 (#{r}, hk=#{ModMenu.hotkeys?})", r == Scene_Map
  ModMenu.hotkeys = true
end
finish
