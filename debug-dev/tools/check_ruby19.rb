# Does every mod still run on the game's Ruby (RGSS3 = Ruby 1.9.2)?
#
#   ruby tools/check_ruby19.rb               -> every .rb in the mods folder
#   ruby tools/check_ruby19.rb A.rb B.rb     -> only those
#
# The tests run on modern Ruby, which accepts things the game doesn't.
# This finds the usual ones: rescue/ensure directly inside a do...end block,
# keyword arguments, &., <<~ heredocs, %i[], "text": keys and 1r / 2i literals, plus calls
# to methods that only exist in newer Ruby.
require 'ripper'
require_relative '../config'
mods = File.directory?(Cfg::MODS) ? Cfg::MODS : File.expand_path('../../Scripts', __dir__)
files = ARGV.empty? ? Dir[File.join(mods, '*.rb')].sort : ARGV
NEWER = %w[sum then yield_self itself dig clamp transform_values transform_keys filter_map tally to_h match? unpack1 delete_prefix delete_suffix each_entry chunk_while slice_when byteslice prepend append union difference except]
def walk(n, &b)
  return unless n.is_a?(Array)
  b.call(n)
  n.each { |c| walk(c, &b) }
end
total = 0
files.each do |f|
  sx = Ripper.sexp(File.read(f, encoding: 'UTF-8'))
  (puts "#{File.basename(f)}: does not parse at all"; total += 1; next) unless sx
  probs = []
  walk(sx) do |n|
    case n[0]
    when :do_block, :brace_block
      body = n[2]
      probs << "rescue/ensure directly in a block (needs Ruby 2.5)" if body.is_a?(Array) && body[0] == :bodystmt && (body[2] || body[4])
    when :params
      probs << "keyword arguments (needs Ruby 2.0)" if n[5].is_a?(Array) && !n[5].empty?
    when :@op
      probs << "&. (needs Ruby 2.3)" if n[1] == "&."
    when :heredoc_dedent
      probs << "<<~ heredoc (needs Ruby 2.3)"
    when :@rational, :@imaginary
      probs << "1r / 2i literal (needs Ruby 2.1)"
    when :call, :command_call
      m = n[3]
      probs << ".#{m[1]} (newer Ruby; check it exists in 1.9.2) line #{m[2][0]}" if m.is_a?(Array) && m[0] == :@ident && NEWER.include?(m[1])
    end
  end
  Ripper.lex(File.read(f, encoding: 'UTF-8')).each do |(line, _), tok, _|
    probs << "%i[] (needs Ruby 2.0) line #{line}" if tok == :on_qsymbols_beg || tok == :on_symbols_beg
    probs << "\"text\": hash key (needs Ruby 2.2) line #{line}" if tok == :on_label_end
  end
  probs.uniq.each { |p| puts "#{File.basename(f)}: #{p}" }
  total += probs.uniq.size
end
puts total == 0 ? "#{files.size} files: nothing newer than Ruby 1.9.2 found." : "#{total} thing(s) to look at."
exit(total == 0 ? 0 : 1)
