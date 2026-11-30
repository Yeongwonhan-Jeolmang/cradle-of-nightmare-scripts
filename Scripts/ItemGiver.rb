#==============================================================================
# ** Item Giver for Cradle of Nightmare (RPG Maker VX Ace / RGSS3)
#------------------------------------------------------------------------------
#  Press F3 on the map to open a menu where you can give yourself items,
#  weapons and armor, sorted into categories, in any amount.
#
#  Controls:
#    Categories / list ... arrows to move, Enter/Z to pick, Esc/X to go back
#    Amount .............. Left/Right ±1, Up/Down ±10, Q/W (page keys) ±100
#
#  Blocked from the list (to avoid breaking the game):
#   - Key / "Special" items: keys, keycards, quest items, story items,
#     boss souls, memories, dolls, photos... (anything the game files as a
#     key item)
#   - Unused / cut / test content: untranslated names, "(DNT)", "【X】",
#     "【？】", "？？？", "▲占位" placeholders, "====" dividers, test gear
#   - Two lore books that make story events appear while you carry them
#     (Inspector's Log, Of Fire and Torture)
#
#  Only opens on the map when no event/cutscene or message is running.
#  Works on its own; it doesn't need the other scripts.
#
#  Install: insert a new slot directly ABOVE "Main" (the very last script).
#==============================================================================

module ItemGiver
  # Key that opens the menu (Windows virtual-key code).
  # 0x72 = F3. F5, F6, F7, F8 and F9 are used by the game / other mods.
  # Examples: 0x71 = F2 (taken by RPG Maker's FPS display), 0x73 = F4,
  #           0x7A = F11, 0xC0 = ` (backtick)
  OPEN_KEY = 0x72

  # Show key items (quest items, keys, boss souls...). Risky: can skip or
  # break story events. Leave false unless you know what you're doing.
  ALLOW_KEY_ITEMS = false

  # Extra IDs to hide.
  BLOCK_ITEM_IDS   = [161, 259]  # lore books that trigger story events
  BLOCK_WEAPON_IDS = []
  BLOCK_ARMOR_IDS  = []

  # Ammo items (shown in their own tab).
  AMMO_IDS = [99, 100, 101, 102, 103]

  # Weapon types counted as catalysts (2 Occult Rings, 3 Wands, 4 Spirit Stones)
  CATALYST_WTYPES = [2, 3, 4]

  # Tabs: [label, symbol]
  CATEGORIES = [
    ["Items",       :items],
    ["Ammo",        :ammo],
    ["Food",        :food],
    ["Books",       :books],
    ["Materials",   :materials],
    ["Weapons",     :weapons],
    ["Catalysts",   :catalysts],
    ["Off-hand",    :offhand],
    ["Head",        :head],
    ["Body",        :body],
    ["Outerwear",   :outerwear],
    ["Gloves",      :gloves],
    ["Accessories", :accessories],
    ["Wedges",      :wedges],
  ]

  # Names that mark placeholder / unused / test entries.
  BAD_NAME = /\p{Han}|DNT|={3,}|占位|？|\?\?\?|【X】|【？】|\AXX\z|测试/

  #--------------------------------------------------------------------------
  # * What's allowed
  #--------------------------------------------------------------------------
  def self.allowed?(obj)
    return false unless obj
    name = obj.name.to_s.dup.force_encoding('UTF-8')
    return false if name.strip.empty? || name =~ BAD_NAME
    case obj
    when RPG::Item
      return false if BLOCK_ITEM_IDS.include?(obj.id)
      return false if obj.itype_id == 2 && !ALLOW_KEY_ITEMS
    when RPG::Weapon
      return false if BLOCK_WEAPON_IDS.include?(obj.id)
    when RPG::Armor
      return false if BLOCK_ARMOR_IDS.include?(obj.id)
    end
    true
  end

  def self.tagged?(obj, tag)
    obj.note.to_s.include?("<#{tag}>")
  end

  def self.list(category)
    @cache ||= {}
    @cache[category] ||= build_list(category)
  end

  def self.build_list(category)
    items   = $data_items.compact.select   { |i| allowed?(i) }
    weapons = $data_weapons.compact.select { |w| allowed?(w) }
    armors  = $data_armors.compact.select  { |a| allowed?(a) }
    case category
    when :items
      items.select do |i|
        !AMMO_IDS.include?(i.id) && i.itype_id == 1 &&
          !%w(food book sm).any? { |t| tagged?(i, t) }
      end + (ALLOW_KEY_ITEMS ? items.select { |i| i.itype_id == 2 } : [])
    when :ammo      then items.select { |i| AMMO_IDS.include?(i.id) }
    when :food      then items.select { |i| tagged?(i, "food") }
    when :books     then items.select { |i| tagged?(i, "book") }
    when :materials then items.select { |i| tagged?(i, "sm") && !AMMO_IDS.include?(i.id) }
    when :weapons   then weapons.reject { |w| CATALYST_WTYPES.include?(w.wtype_id) }
    when :catalysts then weapons.select { |w| CATALYST_WTYPES.include?(w.wtype_id) }
    else armors.select { |a| armor_slot(a) == category }
    end
  end

  # The game uses custom equip types (see "Equipment Dictionary" script):
  # 4-7, 9 = accessory slots, 8 = gloves, 10 = outerwear.
  # Armor type 2 = memory wedges (忆人楔).
  def self.armor_slot(a)
    types = a.note.to_s.scan(/<equip[-_ ]type:\s*(\d+)/i).flatten.map(&:to_i)
    return :wedges      if a.atype_id == 2
    return :outerwear   if types.include?(10)
    return :gloves      if types.include?(8)
    return :accessories if (types & [4, 5, 6, 7, 9]).any?
    { 1 => :offhand, 2 => :head, 3 => :body }[a.etype_id] || :accessories
  end

  #--------------------------------------------------------------------------
  # * Hotkey (only while the game window is focused)
  #--------------------------------------------------------------------------
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

  def self.poll_key
    down = (GetAsyncKeyState.call(OPEN_KEY) & 0x8000) != 0
    down &&= (GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND)
    @requested = true if down && !@was_down
    @was_down = down
  end

  def self.requested?;     @requested;         end
  def self.clear_request;  @requested = false; end
end

#==============================================================================
# ** Window_ItemGiverCategory - tab list on the left
#==============================================================================
class Window_ItemGiverCategory < Window_Command
  attr_reader :list_window

  def initialize(x, y, width, height)
    @win_width, @win_height = width, height
    super(x, y)
  end

  def window_width;  @win_width;  end
  def window_height; @win_height; end

  def make_command_list
    ItemGiver::CATEGORIES.each { |label, sym| add_command(label, sym) }
  end

  def update
    super
    @list_window.category = current_symbol if @list_window
  end

  def list_window=(w)
    @list_window = w
    update
  end
end

#==============================================================================
# ** Window_ItemGiverList - items in the chosen tab
#==============================================================================
class Window_ItemGiverList < Window_Selectable
  def initialize(x, y, width, height)
    super
    @category = :none
    @data = []
  end

  def category=(category)
    return if @category == category
    @category = category
    refresh
    self.oy = 0
  end

  def col_max;  1;                 end
  def item_max; @data ? @data.size : 1; end
  def item;     @data && index >= 0 ? @data[index] : nil; end

  def free_space(obj)
    $game_party.max_item_number(obj) - $game_party.item_number(obj)
  end

  def enable?(obj)
    obj && free_space(obj) > 0
  end

  def current_item_enabled?
    enable?(item)
  end

  def make_item_list
    @data = ItemGiver.list(@category)
  end

  def draw_item(index)
    obj = @data[index]
    return unless obj
    rect = item_rect(index)
    rect.width -= 4
    draw_item_name(obj, rect.x, rect.y, enable?(obj), rect.width - 80)
    change_color(normal_color, enable?(obj))
    draw_text(rect, sprintf("Own %3d", $game_party.item_number(obj)), 2)
  end

  def update_help
    @help_window.set_item(item)
  end

  def refresh
    make_item_list
    create_contents
    draw_all_items
  end
end

#==============================================================================
# ** Window_ItemGiverNumber - pick the amount
#==============================================================================
class Window_ItemGiverNumber < Window_Selectable
  attr_reader :number

  def initialize(x, y, width)
    super(x, y, width, fitting_height(3))
    @item, @max, @number = nil, 1, 1
    self.openness = 0
    deactivate
  end

  def setup(item, max)
    @item, @max, @number = item, max, 1
    refresh
  end

  def refresh
    contents.clear
    return unless @item
    draw_item_name(@item, 0, 0, true, contents_width - 100)
    change_color(normal_color)
    draw_text(0, 0, contents_width, line_height, sprintf("× %3d", @number), 2)
    change_color(system_color)
    draw_text(0, line_height, contents_width, line_height,
              "←→ ±1   ↑↓ ±10   Q/W ±100")
    draw_text(0, line_height * 2, contents_width, line_height,
              "Max: #{@max}     Enter: give   Esc: cancel")
    change_color(normal_color)
  end

  def update
    super
    return unless active && open?
    change_number(1)    if Input.repeat?(:RIGHT)
    change_number(-1)   if Input.repeat?(:LEFT)
    change_number(10)   if Input.repeat?(:UP)
    change_number(-10)  if Input.repeat?(:DOWN)
    change_number(100)  if Input.repeat?(:R)
    change_number(-100) if Input.repeat?(:L)
  end

  def change_number(amount)
    last = @number
    @number = [[@number + amount, 1].max, @max].min
    if @number != last
      Sound.play_cursor
      refresh
    end
  end
end

#==============================================================================
# ** Scene_ItemGiver
#==============================================================================
class Scene_ItemGiver < Scene_MenuBase
  CATEGORY_WIDTH = 170

  def start
    super
    create_help_window
    create_category_window
    create_list_window
    create_number_window
  end

  def create_help_window
    @help_window = Window_Help.new
    @help_window.viewport = @viewport
    @help_window.set_text("Give yourself items. Pick a category.")
  end

  def create_category_window
    y = @help_window.height
    @category_window = Window_ItemGiverCategory.new(0, y, CATEGORY_WIDTH,
                                                    Graphics.height - y)
    @category_window.viewport = @viewport
    @category_window.set_handler(:ok,     method(:on_category_ok))
    @category_window.set_handler(:cancel, method(:return_scene))
  end

  def create_list_window
    y = @help_window.height
    @list_window = Window_ItemGiverList.new(CATEGORY_WIDTH, y,
                                            Graphics.width - CATEGORY_WIDTH,
                                            Graphics.height - y)
    @list_window.viewport = @viewport
    @list_window.help_window = @help_window
    @list_window.set_handler(:ok,     method(:on_item_ok))
    @list_window.set_handler(:cancel, method(:on_item_cancel))
    @category_window.list_window = @list_window
  end

  def create_number_window
    w = [Graphics.width - CATEGORY_WIDTH - 40, 420].min
    @number_window = Window_ItemGiverNumber.new(0, 0, w)
    @number_window.x = CATEGORY_WIDTH + (Graphics.width - CATEGORY_WIDTH - w) / 2
    @number_window.y = (Graphics.height - @number_window.height) / 2
    @number_window.viewport = @viewport
    @number_window.z = 200
    @number_window.set_handler(:ok,     method(:on_number_ok))
    @number_window.set_handler(:cancel, method(:on_number_cancel))
  end

  def on_category_ok
    if @list_window.item_max == 0
      Sound.play_buzzer
      @category_window.activate
      return
    end
    @list_window.activate
    @list_window.select(0)
  end

  def on_item_cancel
    @list_window.unselect
    @help_window.set_text("Give yourself items. Pick a category.")
    @category_window.activate
  end

  def on_item_ok
    item = @list_window.item
    @number_window.setup(item, @list_window.free_space(item))
    @number_window.open
    @number_window.activate
  end

  def on_number_ok
    item = @list_window.item
    $game_party.gain_item(item, @number_window.number)
    Sound.play_shop
    close_number
  end

  def on_number_cancel
    close_number
  end

  def close_number
    @number_window.close
    @number_window.deactivate
    @list_window.refresh
    @list_window.activate
  end
end

#==============================================================================
# ** Hooks
#==============================================================================
class << Input
  alias itemgiver_input_update update
  def update
    itemgiver_input_update
    ItemGiver.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias itemgiver_update update
  def update
    itemgiver_update
    itemgiver_check_open
  end

  def itemgiver_check_open
    return unless ItemGiver.requested?
    return if scene_changing?
    if $game_map.interpreter.running? || $game_message.busy?
      ItemGiver.clear_request       # not during cutscenes / events
      return
    end
    return if $game_player.moving?  # wait until the step finishes
    ItemGiver.clear_request
    Sound.play_ok
    SceneManager.call(Scene_ItemGiver)
  end
end