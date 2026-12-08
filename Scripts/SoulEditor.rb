#==============================================================================
# ** Soul Editor                               Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    Press Shift+F11 on the map to open a small menu where you can add,
#    remove or set your souls by any amount you type in.
#
#    Souls are the game's money, so this changes the same number the
#    shops, the soul-drop on death and the menu use. The game caps it at
#    9,999,999. Soul Sludge is a separate thing and isn't touched.
#
#  CONTROLS
#      Menu     Add souls / Remove souls / Set souls to / Close
#      Amount   type it with the number keys (top row or numpad),
#               Backspace deletes a digit, Delete clears it,
#               or ←→ to pick a digit and ↑↓ to change it.
#               Enter applies, Esc goes back.
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Only opens on the map when no event,
#    cutscene or message is running. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module SoulEditor
  #============================================================================
  # SETTINGS
  #============================================================================

  OPEN_KEY = 0x7A  # opens with Shift + this key; 0x7A = F11 (plain F11 is Teleport)

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # The game's own soul cap (9,999,999 in this game).
  def self.max_amount
    $game_party ? $game_party.max_gold : 9_999_999
  end

  # How many digits the amount box has (enough for the cap).
  def self.digits
    max_amount.to_s.size
  end

  def self.souls
    $game_party.gold
  end

  # What the souls would become. mode is :add, :remove or :set.
  def self.result(mode, amount)
    v = case mode
        when :add    then souls + amount
        when :remove then souls - amount
        else              amount
        end
    [[v, 0].max, max_amount].min
  end

  def self.apply(mode, amount)
    $game_party.gain_gold(result(mode, amount) - souls)
  end

  def self.format(n)
    n.to_i.to_s.reverse.scan(/\d{1,3}/).join(",").reverse
  end

  #--------------------------------------------------------------------------
  # * Keyboard (only while the game window is focused)
  #--------------------------------------------------------------------------
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

  def self.focused?
    GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND
  end

  def self.down?(vk)
    (GetAsyncKeyState.call(vk) & 0x8000) != 0
  end

  # The Mod Menu's "F-key shortcuts" switch (checked here too, so it works
  # even if this script is installed below the menu).
  def self.hotkeys_allowed?
    !(defined?(ModMenu) && ModMenu.respond_to?(:hotkeys?)) || ModMenu.hotkeys?
  end

  def self.poll_key
    down = down?(OPEN_KEY) && down?(0x10) && focused? && hotkeys_allowed?   # Shift+F11
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end

  def self.requested?;     @requested;         end
  def self.clear_request;  @requested = false; end

  # Number keys for typing the amount: top row 0-9 and numpad 0-9.
  DIGIT_KEYS = {}
  10.times { |d| DIGIT_KEYS[0x30 + d] = d; DIGIT_KEYS[0x60 + d] = d }
  BACKSPACE = 0x08
  DELETE    = 0x2E
  TYPING_KEYS = DIGIT_KEYS.keys + [BACKSPACE, DELETE]

  # Keys pressed since the last call (each press counted once).
  def self.typed
    @typing_prev ||= {}
    hits = []
    focus = focused?
    TYPING_KEYS.each do |vk|
      d = focus && down?(vk)
      hits << vk if d && !@typing_prev[vk]
      @typing_prev[vk] = d
    end
    hits
  end

  # Forget keys already held when the amount box opens (e.g. a digit held
  # down from before), so they don't type straight away.
  def self.reset_typing
    @typing_prev = {}
    TYPING_KEYS.each { |vk| @typing_prev[vk] = focused? && down?(vk) }
  end
end

#==============================================================================
# ** Window_SoulStatus - current souls and the preview
#==============================================================================
class Window_SoulStatus < Window_Base
  def initialize(x, y, width)
    super(x, y, width, fitting_height(2))
    @mode, @amount = nil, 0
    refresh
  end

  def preview(mode, amount)
    @mode, @amount = mode, amount
    refresh
  end

  def refresh
    contents.clear
    change_color(system_color)
    draw_text(0, 0, contents_width, line_height, "Souls")
    draw_text(0, line_height, contents_width, line_height, "After")
    change_color(normal_color)
    draw_text(0, 0, contents_width, line_height, SoulEditor.format(SoulEditor.souls), 2)
    return unless @mode
    after = SoulEditor.result(@mode, @amount)
    now   = SoulEditor.souls
    change_color(after > now ? power_up_color : after < now ? power_down_color : normal_color)
    text = SoulEditor.format(after)
    text += "  (cap)" if @mode == :add && now + @amount > SoulEditor.max_amount
    text += "  (all)" if @mode == :remove && @amount > now
    draw_text(0, line_height, contents_width, line_height, text, 2)
    change_color(normal_color)
  end
end

#==============================================================================
# ** Window_SoulCommand - what to do
#==============================================================================
class Window_SoulCommand < Window_Command
  def initialize(x, y, width)
    @win_width = width
    super(x, y)
  end

  def window_width; @win_width; end

  def make_command_list
    add_command("Add souls",    :add)
    add_command("Remove souls", :remove)
    add_command("Set souls to", :set)
    add_command("Close",        :cancel)
  end
end

#==============================================================================
# ** Window_SoulAmount - type in the amount
#==============================================================================
class Window_SoulAmount < Window_Selectable
  DIGIT_W = 16
  GAP     = 8    # room for the thousands comma
  attr_reader   :number
  attr_accessor :on_change

  def initialize(x, y, width)
    super(x, y, width, fitting_height(2))
    @digits = SoulEditor.digits
    @number, @digit, @mode = 0, @digits - 1, :add
    self.openness = 0
    deactivate
  end

  def setup(mode, number)
    @mode = mode
    @number = [[number, 0].max, SoulEditor.max_amount].min
    @digit = @digits - 1
    SoulEditor.reset_typing
    refresh
  end

  def item_max; 1; end

  def digits_width
    @digits * DIGIT_W + ((@digits - 1) / 3) * GAP
  end

  def digit_x(i)
    left = (contents_width - digits_width) / 2
    from_right = @digits - 1 - i
    gaps = ((@digits - 1) / 3) - (from_right / 3)
    left + i * DIGIT_W + gaps * GAP
  end

  def refresh
    contents.clear
    n = @digits
    lead = true
    n.times do |i|
      d = (@number / 10 ** (n - 1 - i)) % 10
      lead = false if d != 0 || i == n - 1
      change_color(normal_color, !lead)      # leading zeros dimmed
      draw_text(digit_x(i), 0, DIGIT_W, line_height, d.to_s, 1)
      from_right = n - 1 - i
      if from_right > 0 && from_right % 3 == 0
        draw_text(digit_x(i) + DIGIT_W, 0, GAP, line_height, ",", 1)
      end
    end
    change_color(system_color)
    verb = { :add => "add", :remove => "remove", :set => "set" }[@mode]
    draw_text(0, line_height, contents_width, line_height,
              "Type a number   ↑↓ ←→ edit   Enter: #{verb}", 1)
    change_color(normal_color)
    update_cursor
  end

  def update_cursor
    if active
      cursor_rect.set(digit_x(@digit) - 2, 0, DIGIT_W + 4, line_height)
    else
      cursor_rect.empty
    end
  end

  def update
    super
    return unless active && open?
    typed = SoulEditor.typed
    if !typed.empty?
      typed.each { |vk| type_key(vk) }
    elsif Input.repeat?(:UP)    then change_digit(1)
    elsif Input.repeat?(:DOWN)  then change_digit(-1)
    elsif Input.repeat?(:RIGHT) then move_digit(1)
    elsif Input.repeat?(:LEFT)  then move_digit(-1)
    end
  end

  def type_key(vk)
    if vk == SoulEditor::BACKSPACE
      set_number(@number / 10)
    elsif vk == SoulEditor::DELETE
      set_number(0)
    else
      v = @number * 10 + SoulEditor::DIGIT_KEYS[vk]
      return Sound.play_buzzer if v > SoulEditor.max_amount
      set_number(v)
      @digit = @digits - 1
    end
  end

  # Like the game's number input: each digit goes 0-9 and wraps around.
  def change_digit(step)
    place = 10 ** (@digits - 1 - @digit)
    d = (@number / place) % 10
    nd = (d + step) % 10
    v = @number + (nd - d) * place
    v = SoulEditor.max_amount if v > SoulEditor.max_amount
    set_number(v)
  end

  def move_digit(step)
    nd = [[@digit + step, 0].max, @digits - 1].min
    return if nd == @digit
    Sound.play_cursor
    @digit = nd
    update_cursor
  end

  def set_number(v)
    return if v == @number
    Sound.play_cursor
    @number = v
    refresh
    @on_change.call(@number) if @on_change
  end

  def activate;   super; update_cursor; self; end
  def deactivate; super; update_cursor; self; end
end

#==============================================================================
# ** Scene_SoulEditor
#==============================================================================
class Scene_SoulEditor < Scene_MenuBase
  WIDTH = 360

  def start
    super
    @last = { :add => 0, :remove => 0, :set => 0 }
    @help_window = Window_Help.new(1)
    @help_window.height = @help_window.fitting_height(1)   # other scripts enlarge it
    @help_window.create_contents
    @help_window.viewport = @viewport
    x = (Graphics.width - WIDTH) / 2
    @status = Window_SoulStatus.new(x, 0, WIDTH)
    @status.viewport = @viewport
    @command = Window_SoulCommand.new(x, 0, WIDTH)
    @command.viewport = @viewport
    @amount = Window_SoulAmount.new(x, 0, WIDTH)
    @amount.viewport = @viewport
    @amount.on_change = lambda { |n| @status.preview(@mode, n) }
    total = @status.height + @command.height + @amount.height
    top = @help_window.height + [(Graphics.height - @help_window.height - total) / 2, 0].max
    @status.y  = top
    @command.y = @status.y + @status.height
    @amount.y  = @command.y + @command.height
    [:add, :remove, :set].each { |s| @command.set_handler(s, method(:on_command)) }
    @command.set_handler(:cancel, method(:return_scene))
    @amount.set_handler(:ok,      method(:on_amount_ok))
    @amount.set_handler(:cancel,  method(:on_amount_cancel))
    show_help
  end

  def show_help
    @help_window.set_text("Add, remove or set your souls.   Esc: close")
  end

  def on_command
    @mode = @command.current_symbol
    @amount.setup(@mode, @mode == :set ? (@last[:set] > 0 ? @last[:set] : SoulEditor.souls) : @last[@mode])
    @status.preview(@mode, @amount.number)
    @help_window.set_text({ :add => "How many souls to add?",
                            :remove => "How many souls to remove?",
                            :set => "Set your souls to how many?" }[@mode])
    @amount.open
    @amount.activate
  end

  def on_amount_ok
    n = @amount.number
    if SoulEditor.result(@mode, n) == SoulEditor.souls
      Sound.play_buzzer                 # nothing would change
      return @amount.activate
    end
    SoulEditor.apply(@mode, n)
    @last[@mode] = n
    Sound.play_shop
    close_amount
  end

  def on_amount_cancel
    close_amount
  end

  def close_amount
    @amount.close
    @amount.deactivate
    @mode = nil
    @status.preview(nil, 0)
    show_help
    @command.activate
  end
end

#==============================================================================
# ** Hooks
#==============================================================================
class << Input
  alias souleditor_input_update update
  def update
    souleditor_input_update
    SoulEditor.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias souleditor_update update
  def update
    souleditor_update
    souleditor_check_open
  end

  def souleditor_check_open
    return unless SoulEditor.requested?
    return if scene_changing?
    if $game_map.interpreter.running? || $game_message.busy?
      SoulEditor.clear_request       # not during cutscenes / events
      return
    end
    return if $game_player.moving?   # wait until the step finishes
    SoulEditor.clear_request
    Sound.play_ok
    SceneManager.call(Scene_SoulEditor)
  end
end
