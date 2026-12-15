# How much each mod screen draws when it opens, changes tab and moves the
# cursor. draw_text and text_size are the slow calls in the real game, so
# their counts matter more than the times (which are for modern Ruby).
#
#   ruby emu/bench_screens.rb
#
# A screen that draws hundreds of lines on open or on every cursor move is
# the kind that stutters in the game.
require_relative 'harness'
[:F5, :F6, :ALT].each { |k| Input.const_set(k, k) unless Input.const_defined?(k) }   # keys the stub lacks
class Bitmap
  alias bench_draw_text draw_text
  def draw_text(*a); $DT += 1; bench_draw_text(*a); end
  alias bench_text_size text_size
  def text_size(*a); $TS += 1; bench_text_size(*a); end
end
$DT = $TS = 0
def m(label)
  $DT = $TS = 0
  t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  yield
  ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t) * 1000
  puts "  %-28s draw_text %5d   text_size %5d   %6.1f ms" % [label, $DT, $TS, ms]
end

$game_map.setup(15)
Bestiary::ENEMIES.each { |e| Bestiary.see(e[4][0][0]) } if defined?(Bestiary)   # so the Bestiary has every page

%w[Scene_RouteFinder Scene_Bestiary Scene_BossTracker Scene_QuestlineTracker Scene_CollectionTracker Scene_AllyFinder Scene_MapSecrets Scene_EndingTracker Scene_FangYuTracker Scene_ItemGiver Scene_ModMenu Scene_SoulEditor Scene_BasketTeleport Scene_MessageBacklog].each do |name|
  next unless Object.const_defined?(name)
  puts name
  map_scene; SceneManager.call(Object.const_get(name)); s = SceneManager.scene
  begin
    m("open") { s.start }
  rescue => e
    puts "  (could not open here: #{e.class})"; next
  end
  l = s.instance_variable_get(:@list)
  next unless l.respond_to?(:item_max)
  puts "  #{l.item_max} rows, list picture #{l.contents.height} px tall (window #{l.height})"
  if s.respond_to?(:reload)
    m("next tab") { s.instance_variable_set(:@tab, 1); l.select(0); s.reload }
  end
  if s.respond_to?(:update_detail)
    m("cursor down") { l.select([l.index + 1, l.item_max - 1].min); s.update_detail }
    m("cursor down again") { l.select([l.index + 1, l.item_max - 1].min); s.update_detail }
    m("jump far down") { l.select([l.item_max - 1, 0].max); s.update_detail }
  else
    m("jump far down") { l.select([l.item_max - 1, 0].max) }
  end
end
