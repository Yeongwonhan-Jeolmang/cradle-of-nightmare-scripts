require 'zlib'
# Auto-create stub classes for anything Marshal needs
class Table;  def self._load(s); t=new; t.instance_variable_set(:@raw,s); t; end; def _dump(l); @raw; end; end
class Color;  def self._load(s); t=new; t.instance_variable_set(:@raw,s); t; end; def _dump(l); @raw; end; end
class Tone;   def self._load(s); t=new; t.instance_variable_set(:@raw,s); t; end; def _dump(l); @raw; end; end
module RPG; end
def ensure_const(path)
  mod = Object
  path.split('::').each do |n|
    mod = mod.const_defined?(n, false) ? mod.const_get(n) : mod.const_set(n, Class.new { def self.inherited(*); end })
  end
end
def rload(file)
  data = File.binread(file)
  begin
    Marshal.load(data)
  rescue ArgumentError => e
    if e.message =~ /undefined class\/module (\S+)/
      ensure_const($1.sub(/::$/,'')); retry
    end
    raise
  end
end
class Object; def iv(n); instance_variable_get("@#{n}"); end; end
