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

# Game data shortcuts: db('Enemies') loads <game>/Data/Enemies.rvdata2 once.
require_relative '../config'
def db(name); (@db ||= {})[name] ||= rload(File.join(Cfg::DATA, name + '.rvdata2')); end
def u(s); s.to_s.dup.force_encoding('UTF-8'); end
def element_name(i); u(db('System').iv(:elements)[i]); end
def state_name(i); i == 0 ? 'normal attack states' : (db('States')[i] ? u(db('States')[i].iv(:name)) : "state #{i}"); end
# The text dump from dumpall.rb, which several tools read.
def events_txt
  f = File.join(Cfg::OUT, 'events.txt')
  abort "#{f} not found: run  ruby tools/dumpall.rb  first" unless File.exist?(f)
  f
end
def world_rooms; require 'json'; @world ||= JSON.parse(File.read(Cfg::WORLD))['rooms']; end
def room_name(id); r = world_rooms.find { |x| x['id'] == id }; r ? r['name'] : "Map #{id}"; end
