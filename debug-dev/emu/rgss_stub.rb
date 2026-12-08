# Minimal RGSS3 stand-in: records every drawing call so it can be rendered later.
require 'json'
WIDTHS = JSON.parse(File.read(File.join(__dir__, 'widths.json')))
require_relative '../config'
GFX = Cfg::GFX

class Color
  attr_accessor :red, :green, :blue, :alpha
  def initialize(r = 0, g = 0, b = 0, a = 255); @red, @green, @blue, @alpha = r, g, b, a; end
  def to_a; [@red, @green, @blue, @alpha]; end
  def set(*a); a = a[0].to_a if a[0].is_a?(Color); initialize(*a); end
end
class Rect
  attr_accessor :x, :y, :width, :height
  def initialize(x = 0, y = 0, w = 0, h = 0); @x, @y, @width, @height = x, y, w, h; end
  def to_a; [@x, @y, @width, @height]; end
end
class Tone; def initialize(*a); end; end
class Font
  class << self; attr_accessor :default_name, :default_size, :default_bold, :default_italic,
                               :default_shadow, :default_outline, :default_color, :default_out_color; end
  self.default_name = ['KTXP-GlowRound']; self.default_size = 19; self.default_bold = false
  self.default_italic = false; self.default_shadow = false; self.default_outline = true
  self.default_color = Color.new(255, 255, 255); self.default_out_color = Color.new(0, 0, 0, 128)
  attr_accessor :name, :size, :bold, :italic, :shadow, :outline, :color, :out_color
  def initialize
    @name = Font.default_name; @size = Font.default_size; @bold = false; @italic = false
    @shadow = Font.default_shadow; @outline = Font.default_outline
    @color = Font.default_color.dup; @out_color = Font.default_out_color.dup
  end
end

$BITMAPS = []
class Bitmap
  attr_reader :width, :height, :font, :ops, :file, :id
  def initialize(a, b = nil)
    if a.is_a?(String)
      @file = a
      d = File.binread(a, 24)[16, 8].unpack('NN')     # PNG header size
      @width, @height = d
    else
      @width, @height = a, b
    end
    @font = Font.new; @ops = []; @id = $BITMAPS.size; $BITMAPS << self
  end
  def rect; Rect.new(0, 0, @width, @height); end
  def clear; @ops = []; end
  def dispose; @disposed = true; end
  def disposed?; @disposed; end
  def fill_rect(*a)
    a = a[0].to_a + [a[1]] if a[0].is_a?(Rect)
    @ops << ['fill', a[0], a[1], a[2], a[3], a[4].to_a]
  end
  def gradient_fill_rect(*a)
    a = a[0].to_a + a[1..-1] if a[0].is_a?(Rect)
    @ops << ['grad', a[0], a[1], a[2], a[3], a[4].to_a, a[5].to_a]
  end
  def blt(x, y, src, r, opa = 255)
    @ops << ['blt', x, y, src.id, r.to_a, opa]
  end
  def stretch_blt(dr, src, sr, opa = 255)
    @ops << ['sblt', dr.to_a, src.id, sr.to_a, opa]
  end
  def text_size(t)
    tab = WIDTHS[[[@font.size, 6].max, 32].min.to_s]
    Rect.new(0, 0, t.to_s.each_char.inject(0) { |s, c| s + (tab[c] || @font.size * 0.6) }.ceil, @font.size)
  end
  def draw_text(*a)
    if a[0].is_a?(Rect)
      r = a[0]; t = a[1]; al = a[2] || 0
      a = [r.x, r.y, r.width, r.height, t, al]
    end
    x, y, w, h, t, al = a
    @ops << ['text', x, y, w, h, t.to_s, al || 0, @font.size, @font.color.to_a,
             @font.outline, @font.out_color.to_a, text_size(t).width]
  end
end

module Cache
  @c = {}
  def self.system(n)
    @c[n] ||= begin
      f = Dir[File.join(GFX, 'System', n + '.png')].first
      f ? Bitmap.new(f) : Bitmap.new(32, 32)
    end
  end
end

class Viewport
  attr_accessor :z, :ox, :oy, :rect, :visible
  def initialize(*a); @z = 0; end
  def dispose; end
end
$SPRITES = []
class Sprite
  attr_accessor :bitmap, :x, :y, :z, :ox, :oy, :visible, :opacity, :viewport, :src_rect,
                :zoom_x, :zoom_y, :blend_type, :tone, :color
  def initialize(vp = nil)
    @viewport = vp; @x = @y = @z = @ox = @oy = 0; @visible = true; @opacity = 255
    $SPRITES << self
  end
  def update; end
  def dispose; @disposed = true; end
  def disposed?; @disposed; end
  def width; @bitmap ? @bitmap.width : 0; end
  def height; @bitmap ? @bitmap.height : 0; end
end
class Sprite_Base < Sprite; end
module Graphics; def self.width; 667; end; def self.height; 487; end; end
module RPG
  class BaseItem; attr_accessor :note, :name, :params, :id; end
  class Enemy < BaseItem; end
  class State < BaseItem; end
end

unless $FULL_STUB
# ---- just enough game classes for the two bar scripts to load ----
class Game_Temp; def initialize; end; attr_accessor :battle_end; end
class Window_BattleLog; def display_critical(t, i); end; end
class Spriteset_Battle
  def create_timer; end; def dispose_timer; end; def create_viewports; end
  def dispose_viewports; end; def update_viewports; end
  def initialize; end; def dispose; end; def update; end
end
class Game_System; def initialize; end; end
class Game_BattlerBase; end
class Game_Battler < Game_BattlerBase; def item_apply(u, i); end; def regenerate_hp; end; end
class Game_Enemy < Game_Battler
  attr_accessor :hp, :mhp, :mp, :mmp, :enemy, :states, :buff_icons, :name, :enemy_id
  def initialize(index, enemy_id); end
  def exist?; true; end
  def dead?; @hp <= 0; end
  def hidden?; false; end
  def state_turns; []; end
  def buff_turns; []; end
end
class Game_Interpreter; def command_331; end; def command_334; end; end
module BattleManager
  def self.init_members; end; def self.process_victory; end
  def self.process_abort; end; def self.process_defeat; end
end
end

def load_script(path)
  src = File.read(path, encoding: 'UTF-8')
  eval(src, TOPLEVEL_BINDING, path)
end
