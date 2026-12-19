#==============================================================================
# ** Developer Menu - Ruby console             Cradle of Nightmare dev tools (VX Ace)
#==============================================================================
#  Needs DevCore.rb (above or below it; without it this file does nothing). DEVELOPER TOOL: read DevCore.rb's warning.
#  The console runs any Ruby you type inside the live game: it can change
#  or break anything, including your save.
#
#  Ruby console
#    Type a line of Ruby, Enter runs it and shows the result (or the
#    error). Up/Down: earlier lines. Esc: back. Variables you make stay
#    for the rest of the session, e.g.
#       a = $game_party.members[0]
#       a.hp = 1
#       $game_switches[376] = true
#==============================================================================

# Waits for DevCore.rb, wherever it is installed (it runs this once it has loaded).
($dev_addons ||= []) << lambda do

module DevConsole
  HISTORY = 50
  @lines = [["Ruby console. Enter runs the line, Up/Down: history, Esc: back.", Color.new(170, 170, 170)],
            ["This runs inside your game: it can break your save.", DevMenu::WARN_COLOR]]
  @history = []
  class << self; attr_reader :lines, :history; end

  # One binding for the whole session, so variables stay between lines.
  def self.context
    @context ||= TOPLEVEL_BINDING.eval("binding")
  end

  def self.run(code)
    @history.delete(code)
    @history.push(code)
    @history.shift while @history.size > HISTORY
    @lines << ["> #{code}", Color.new(150, 200, 255)]
    begin
      r = eval(code, context, "console")
      @lines << ["=> #{r.inspect[0, 400]}", nil]
    rescue Exception => e
      @lines << ["!! #{e.class}: #{e.message[0, 300]}", DevMenu::WARN_COLOR]
    end
    @lines.shift while @lines.size > 300
  end
end

class Scene_DevConsole < Scene_DevBase
  def title_text; "Ruby console"; end

  def start
    super
    @out = Window_DevText.new(0, body_y, Graphics.width, body_h - 48)
    @in = Window_Base.new(0, body_y + body_h - 48, Graphics.width, 48)
    @text = ""
    @hist = nil
    DevKeys.typing = true
    help("Type Ruby. Enter runs it, Up/Down: earlier lines, PgUp/PgDn: scroll, Esc: back.")
    show_out
    draw_in
  end

  def show_out
    @out.lines = DevConsole.lines.dup
    @out.to_bottom
  end

  def draw_in
    c = @in.contents
    c.clear
    c.font.size = 18
    shown = @text
    shown = "…" + shown[-70..-1] if shown.size > 71
    @in.change_color(@in.system_color)
    @in.draw_text(0, 0, 20, 24, ">")
    @in.change_color(@in.normal_color)
    @in.draw_text(20, 0, c.width - 20, 24, shown + "_")
  end

  def update
    super
    return return_scene if DevKeys.trigger?(DevKeys::ESC)
    if DevKeys.trigger?(DevKeys::ENTER)
      unless @text.strip.empty?
        DevConsole.run(@text)
        @text = ""
        @hist = nil
        show_out
        draw_in
      end
      return
    end
    h = DevConsole.history
    if DevKeys.repeat?(DevKeys::UP) && !h.empty?
      @hist = @hist ? [@hist - 1, 0].max : h.size - 1
      @text = h[@hist].dup
      return draw_in
    end
    if DevKeys.repeat?(DevKeys::DOWN) && @hist
      @hist += 1
      @text = @hist < h.size ? h[@hist].dup : ""
      @hist = nil if @hist >= h.size
      return draw_in
    end
    @out.scroll(-@out.visible_lines) if DevKeys.repeat?(DevKeys::PGUP)
    @out.scroll(@out.visible_lines) if DevKeys.repeat?(DevKeys::PGDN)
    changed = false
    typed = DevKeys.typed
    unless typed.empty?
      @text += typed.join
      changed = true
    end
    if DevKeys.repeat?(DevKeys::BACK) && !@text.empty?
      @text = @text[0...-1]
      changed = true
    end
    draw_in if changed
  end

  def terminate
    DevKeys.typing = false
    super
  end
end

DevMenu.add("Errors & code", "Ruby console", "Type and run Ruby inside the live game. Can break anything: careful.") { SceneManager.call(Scene_DevConsole) }

end
DevMenu.load_addons if defined?(DevMenu) && DevMenu.respond_to?(:load_addons)
