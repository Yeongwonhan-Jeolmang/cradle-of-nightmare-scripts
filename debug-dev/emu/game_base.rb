# The game's own scripts, evaluated once per process. harness.rb requires
# this; run_all.rb requires it too before starting the tests, so on systems
# with fork every test starts from an already-loaded game (each one still
# gets its own copy, and still loads its mods and the data itself).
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
$GAME_SCRIPT_ERRORS = []
Dir.chdir(Cfg::WORK) do
  Marshal.load(File.binread(Cfg::ORIG)).each_with_index do |(id, name, code), i|
    name = name.force_encoding('UTF-8')
    next if name == 'Main' || Cfg::SLOT_NAMES.include?(name)
    begin
      eval(Zlib::Inflate.inflate(code).force_encoding('UTF-8'), TOPLEVEL_BINDING, "#{i}:#{name}")
    rescue Exception => e
      $GAME_SCRIPT_ERRORS << i
    end
  end
end
