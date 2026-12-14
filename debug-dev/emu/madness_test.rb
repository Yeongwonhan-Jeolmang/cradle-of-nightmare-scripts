require_relative 'harness'
names = -> { BossTracker.listed.map { |b| b[1] } }
mad = BossTracker::MADNESS_BOSSES
$game_switches[471] = false
check "before the madness: madness bosses hidden", (names.() & mad).empty?
check "before the madness: everything else still listed", names.().size == BossTracker::BOSSES.size - mad.size
check "hidden count = 7", BossTracker.hidden_count == 7
w = Window_BossTrackerList.new(48)
rows = w.instance_variable_get(:@rows)
check "list ends with the note row", rows.last == [:note, 7]
check "no madness boss rows in the window", rows.none? { |r| r[0] == :boss && mad.include?(r[1][1]) }
st5 = rows.find { |r| r[0] == :head && r[1] == "Stage 5" }
check "Stage 5 count leaves out hidden ones (9 listed)", st5[3] == 9
$game_self_switches[[211, 294, "B"]] = true
check "a madness boss already beaten is still listed", names.().include?("Polluted Water Pupa")
$game_self_switches[[211, 294, "B"]] = false
$game_switches[471] = true
check "after the madness: all bosses listed", names.().size == BossTracker::BOSSES.size
check "after the madness: nothing hidden", BossTracker.hidden_count == 0
w.refresh
check "after the madness: no note row", w.instance_variable_get(:@rows).none? { |r| r[0] == :note }
$game_switches[471] = false
BossTracker.send(:remove_const, :HIDE_UNTIL_MADNESS); BossTracker.const_set(:HIDE_UNTIL_MADNESS, false)
check "setting off: always listed", names.().size == BossTracker::BOSSES.size
finish
