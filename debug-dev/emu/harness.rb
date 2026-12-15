# Shared setup for every test in this folder.
#
#   ruby some_test.rb                  -> loads the game, then every mod found in the mods folder (see config.rb)
#   ruby some_test.rb A.rb B.rb ...    -> loads the game, then only those mods
#
# Gives each test: check(name, cond), finish, press_vk, press_sym, map_scene,
# opened_by, has(mod_name) and $MODS.
require_relative '../config'
Cfg.prepare_work
require_relative 'full_stub'
require 'zlib'
$KEYS_DOWN = []
class Win32API
  def initialize(dll, fn, *a); @fn = fn; end
  def call(*a)
    return (($KEYS_DOWN.include?(a[0])) ? 0x8000 : 0) if @fn == 'GetAsyncKeyState'
    0
  end
end
MOD_DIR = Cfg::MODS
MOD_FILES = (ARGV.empty? ? Cfg::SLOTS.map { |_, f| Cfg.mod(f) }.select { |f| File.exist?(f) } : ARGV).map { |f| File.expand_path(f) }   # before chdir
Dir.chdir(Cfg::WORK)
File.delete('ModToggles.dat') if File.exist?('ModToggles.dat')
MOD_SLOTS = Cfg::SLOT_NAMES
errors = []
Marshal.load(File.binread(Cfg::ORIG)).each_with_index do |(id, name, code), i|
  name = name.force_encoding('UTF-8')
  next if name == 'Main' || MOD_SLOTS.include?(name)
  begin
    eval(Zlib::Inflate.inflate(code).force_encoding('UTF-8'), TOPLEVEL_BINDING, "#{i}:#{name}")
  rescue Exception => e
    errors << i
  end
end
$MODS = MOD_FILES.map { |f| File.basename(f, '.rb') }
mod_errors = []
MOD_FILES.each do |f|
  begin
    eval(File.read(f, encoding: 'UTF-8'), TOPLEVEL_BINDING, File.basename(f))
  rescue Exception => e
    mod_errors << "#{File.basename(f)}: #{e.class}: #{e.message[0, 120]}"
  end
end
DataManager.load_database
module Cache; def self.light(k); Bitmap.new(32, 32); end; end
Light_Bitcore.initialize
DataManager.create_game_objects
$game_party.setup_starting_members
$game_map.setup(20); $game_player.moveto(10, 10)
FakeSprite = Struct.new(:x) do; def disposed?; false; end; def method_missing(*a); nil; end; end
$fake_set = Object.new; def $fake_set.add_sprite(ev); ev.instance_variable_set(:@sprite, FakeSprite.new(0)); end

$fail = 0
# Run a block in a separate process where the OS allows it (a real death
# leaves the game mid-respawn, which would spill into the next case). On
# Windows there's no fork, so it runs in place: tests put such cases last.
def can_fork?; !ENV['CON_NO_FORK'] && !Gem.win_platform? && Process.respond_to?(:fork); end
def isolated
  return yield unless can_fork?
  rd, wr = IO.pipe
  pid = fork { rd.close; wr.write(Marshal.dump(yield)); wr.close; $stdout.flush; exit!(0) }
  wr.close; r = Marshal.load(rd.read); Process.wait(pid); r
end

def check(name, cond); puts "  #{cond ? 'PASS' : 'FAIL'}  #{name}"; $fail += 1 unless cond; end
# A key press on the map (the screen hotkeys only count while the map is up).
def press_vk(*vks); map_scene unless SceneManager.scene.is_a?(Scene_Map); press_here(*vks); end
# A key press in whatever screen is current.
def press_here(*vks); $KEYS_DOWN = vks; Input.update; $KEYS_DOWN = []; Input.update; end
def press_sym(sym); Input.push(sym); Input.update; end
def map_scene
  sc = Scene_Map.allocate
  sc.instance_variable_set(:@spriteset, $fake_set)
  def sc.spriteset; @spriteset; end
  SceneManager.instance_variable_set(:@scene, sc)
  SceneManager.instance_variable_set(:@stack, [])
  sc
end
def opened_by(check_method)
  sc = map_scene
  sc.send(check_method)
  SceneManager.scene.class
end
def has(mod); $MODS.include?(mod); end
def finish
  puts($fail == 0 ? "  => ALL PASSED" : "  => #{$fail} FAILED")
  exit($fail == 0 ? 0 : 1) unless $NO_EXIT   # ui_*.rb load standalone.rb and carry on
end
check "mods load without errors#{mod_errors.empty? ? '' : ': ' + mod_errors.join('; ')}", mod_errors.empty?
