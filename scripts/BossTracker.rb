#==============================================================================
# ** Boss Tracker                              Cradle of Nightmare mod (VX Ace)
#==============================================================================
#
#  WHAT IT DOES
#    An in-game checklist of every boss: which ones you've beaten and
#    which are left, grouped by the stages of the progression guide, with
#    where to find each one (room, and the flower basket to start from).
#    Each boss also shows the soul it drops, if it has one.
#
#    Bosses that only appear once the madness spreads (after you beat the
#    Fly Hospitaller at The End) stay hidden until then, so the list only
#    shows fights that are actually there. Turn this off in the settings.
#
#  HOW IT KNOWS
#    It reads the game's own records (the "boss defeated" switches and the
#    boss events' self-switches, including the state they end up in after
#    the boss fades away), so bosses you beat before installing this are
#    already ticked.
#
#    A few bosses respawn like normal enemies (Father of Absolution, most
#    Mobile Execution Devices), and the game keeps no record of beating
#    them. This script remembers those wins itself from now on (saved with
#    your game). Wins from before you installed it can't be known.
#
#  CONTROLS
#    Open it with Shift+F3 on the map, or from the Mod Menu.
#
#      Up/Down  scroll          Q/W    page
#      Enter    see the boss's other drops (reward + battle drops)
#      Shift    hide/show beaten bosses
#      Esc/X    close
#
#  INSTALL
#    Insert a new slot directly ABOVE "Main" (the very last script), and
#    above "Mod Menu" if you use it. Works on its own; the Mod Menu is
#    optional.
#
#==============================================================================

module BossTracker
  #============================================================================
  # SETTINGS
  #============================================================================

  OPEN_KEY = 0x72  # opens with Shift + this key; 0x72 = F3, nil = no hotkey

  # Look
  DONE_MARK  = "●"                       # beaten
  TODO_MARK  = "○"                       # not beaten yet
  DONE_COLOR = Color.new(140, 220, 140)  # beaten bosses
  SOUL_COLOR = Color.new(190, 165, 255)  # soul names

  # Hide the bosses that only appear after the madness spreads until it has
  # spread (true), or always list them (false).
  HIDE_UNTIL_MADNESS = true

  #============================================================================
  # End of settings. Nothing below needs editing.
  #============================================================================

  # The game's "madness has spread" switch, set when you beat the Fly
  # Hospitaller at The End (and cleared again for a new game).
  MADNESS_SWITCH = 471

  # Bosses whose fights only exist once the madness has spread.
  MADNESS_BOSSES = [
    "Polluted Water Pupa", "Lovecalling Beast", "Purity and Addiction",
    "Neverending Warfare", "Drowned in a Moonlit Dream",
    "The Eternal Ermerlius", "Perfect Absorption",
  ]

  # [section, boss, room, nearest flower basket, records]
  # A record is [:sw, switch_id] or [:ss, map_id, event_id, "A".."D"];
  # a boss counts as beaten when any of its records is on.
  BOSSES = [
    # Stage 1 ---------------------------------------------------------------
    ["Stage 1", "Stained Echo of the Void", "Ashen Ballroom", "Ashen Ballroom", [[:ss, 20, 1, "A"], [:ss, 20, 1, "B"], [:ss, 133, 1, "A"], [:ss, 133, 1, "B"]]],
    ["Stage 1", "Neck Lover", "Big Public Bathroom", "Tainted Street", [[:ss, 99, 21, "B"], [:ss, 99, 21, "C"]]],
    ["Stage 1", "Drowned Infant", "Room No. 1", "Tainted Street", [[:ss, 64, 23, "B"], [:ss, 64, 23, "C"]]],
    ["Stage 1", "Night Owl", "Staircase", "Lower District", [[:ss, 158, 51, "B"], [:ss, 158, 51, "C"]]],
    ["Stage 1", "Wrapped Agony", "Your Treasured Seaside", "Ashen Ballroom", [[:ss, 198, 45, "B"], [:ss, 198, 45, "C"]]],
    ["Stage 1", "Centipedal Cyst", "Tainted Street", "Tainted Street", [[:sw, 64], [:ss, 143, 301, "A"], [:ss, 435, 29, "A"]]],
    ["Stage 1", "Polluted Asteroid", "Side Room", "Tainted Street", [[:ss, 100, 34, "B"], [:ss, 100, 34, "D"], [:ss, 100, 29, "B"], [:ss, 100, 29, "D"]]],
    ["Stage 1", "Suspicious Woman", "Small Hideout", "Research Lab", [[:ss, 97, 115, "B"], [:ss, 97, 115, "D"], [:ss, 299, 26, "B"], [:ss, 299, 26, "D"]]],
    ["Stage 1", "Unfaithful Hound", "Upper Hallway", "Tainted Street", [[:sw, 32]]],
    ["Stage 1", "Clone Number 17", "Cold Room B2", "Incubation Grounds", [[:ss, 247, 43, "B"], [:ss, 247, 43, "C"]]],
    ["Stage 1", "Union Marksman", "Run-Down Apartment", "Tainted Street", [[:ss, 9, 114, "B"], [:ss, 9, 114, "C"], [:ss, 107, 81, "B"], [:ss, 107, 81, "C"], [:ss, 212, 23, "B"], [:ss, 212, 23, "C"]]],

    # Stage 2 ---------------------------------------------------------------
    ["Stage 2", "Bloodcursed One", "Grand Cemetery of Coffins", "Cemetery of Coffins", [[:ss, 34, 85, "B"], [:ss, 34, 85, "C"], [:ss, 303, 45, "B"], [:ss, 303, 45, "C"]]],
    ["Stage 2", "Obsessed Doctor", "Foot of the Mountain", "Village Outskirts", [[:ss, 89, 281, "B"], [:ss, 350, 93, "B"]]],
    ["Stage 2", "Descended Nightdew Angel", "Terrace of the Fallen Moon", "Lunar Base", [[:sw, 65]]],
    ["Stage 2", "Corpse Collector", "Antechamber of the Abyss", "Suburban Cemetery", [[:sw, 119]]],
    ["Stage 2", "Fog-Crazed Demon", "Shallow Pond", "Far Street", [[:sw, 91]]],

    # Stage 3 ---------------------------------------------------------------
    ["Stage 3", "Father of Absolution", "Corridor", "Execution Grounds", [[:ss, 196, 30, "B"], [:ss, 199, 124, "B"]]],
    ["Stage 3", "Ranchmaster", "Dim-Light Pasture", "Research Lab", [[:sw, 201]]],
    ["Stage 3", "Screwhead", "Town Center", "Eerie Street", [[:ss, 313, 254, "B"], [:ss, 313, 254, "C"]]],
    ["Stage 3", "Escapee", "Interior Walkway F1", "Incubation Grounds", [[:ss, 19, 35, "B"], [:ss, 19, 35, "C"]]],
    ["Stage 3", "Clone Number 11", "Interchange", "Research Lab", [[:ss, 53, 11, "B"], [:ss, 53, 11, "C"]]],
    ["Stage 3", "Red-Clad Giant", "Premier's Chamber", "Execution Grounds", [[:sw, 350]]],
    ["Stage 3", "False Dragon of the Depths", "Den of the Rats", "Riverside of the Lost", [[:sw, 341]]],

    # Stage 4 ---------------------------------------------------------------
    ["Stage 4", "Young Sculptor", "Warehouse", "Nightglow Mines", [[:ss, 10, 21, "B"]]],
    ["Stage 4", "Nameless One of the Vessel", "Vessel of an Old God", "Lingering Phantoms", [[:ss, 266, 14, "B"], [:ss, 266, 14, "C"], [:ss, 376, 114, "B"], [:ss, 376, 114, "C"]]],
    ["Stage 4", "Sludgeface", "Sulfur Pool of Corpses", "Sulfur Pool of Corpses", [[:ss, 71, 4, "A"]]],
    ["Stage 4", "Expedition Team Member", "Delicate Arboress", "Deep Sea", [[:ss, 98, 169, "B"], [:ss, 98, 169, "C"], [:ss, 374, 21, "B"], [:ss, 374, 21, "C"]]],
    ["Stage 4", "The Great Alchemist", "Transit Corridor", "Old City's Park", [[:sw, 226]]],
    ["Stage 4", "Naive Tree of the Forest", "Garden of Wondrous Herbs", "Mountainside Village", [[:sw, 343]]],

    # Stage 5 ---------------------------------------------------------------
    ["Stage 5", "Polluted Water Pupa", "Coastal Vista", "Seaside Fortress", [[:ss, 211, 294, "B"], [:ss, 211, 294, "D"]]],
    ["Stage 5", "Orchid Blood", "Swarm of Flies", "Painted World", [[:ss, 219, 92, "B"], [:ss, 219, 92, "C"]]],
    ["Stage 5", "Humanoid Collective", "Mainframe", "Research Lab", [[:sw, 342]]],
    ["Stage 5", "Lovecalling Beast", "Dyeworks", "Town Square", [[:ss, 433, 9, "B"], [:ss, 433, 9, "D"]]],
    ["Stage 5", "Electric Lily | Voltaic Security Officer", "Underground Train Station", "Train Station", [[:sw, 240], [:ss, 56, 16, "A"], [:ss, 56, 33, "A"]]],
    ["Stage 5", "Great Disaster of the Sea", "Roaring Seaside", "Roaring Seaside", [[:sw, 109]]],
    ["Stage 5", "Purity and Addiction", "Sands of Buried Souls", "Mountainside Village", [[:ss, 72, 117, "B"], [:ss, 72, 117, "D"]]],
    ["Stage 5", "Sway Misa", "Painted World", "Silent Graveyard", [[:ss, 216, 66, "B"], [:ss, 216, 66, "C"]]],
    ["Stage 5", "Mistress of the Painting", "Lake of Dyes", "Town Square", [[:sw, 202]]],
    ["Stage 5", "Sulfur King", "Coastal Vista", "Seaside Fortress", [[:sw, 120]]],
    ["Stage 5", "Shadow of the Stars' Mana", "Terrace of the Fallen Moon", "Lunar Base", [[:sw, 66]]],
    ["Stage 5", "Neverending Warfare", "Dark Gate", "Research Lab", [[:ss, 225, 26, "B"], [:ss, 225, 26, "D"]]],
    ["Stage 5", "Peacock Mound", "Silent Graveyard", "Silent Graveyard", [[:sw, 203]]],

    # Stage 6 ---------------------------------------------------------------
    ["Stage 6", "Incinerator of Flowers | The Red Crow", "New Tianyan Science Museum", "Vanished Ruins", [[:ss, 256, 68, "B"], [:ss, 256, 68, "C"]]],
    ["Stage 6", "Coffin of Bitter Resentment", "Hell of Black Moths", "Hell of Black Moths", [[:sw, 262]]],
    ["Stage 6", "Lunar Keystone MS07-1103", "Central Hall", "Lunar Base", [[:ss, 248, 26, "B"], [:ss, 248, 26, "C"]]],
    ["Stage 6", "Champion's Faithful | The Black Crow", "Third Train", "Train Station", [[:ss, 362, 13, "B"], [:sw, 354]]],
    ["Stage 6", "Dream of Filthy Cicadas | The Assassin", "Control Room", "Hell of Black Moths", [[:sw, 442]]],
    ["Stage 6", "Dead Man's Avarice", "Vanishing Ruins", "Old City's Park", [[:ss, 229, 66, "B"], [:ss, 229, 66, "C"]]],
    ["Stage 6", "Drowned in a Moonlit Dream", "Lunar Observatory", "Train Station", [[:ss, 148, 49, "B"], [:ss, 148, 49, "C"]]],
    ["Stage 6", "Narora | Lord of Thorns", "Edge of The End", "Old City's Park", [[:sw, 495]]],
    ["Stage 6", "Raven of the Blade", "Damp Ruins", "The Abyss", [[:ss, 324, 14, "B"], [:ss, 324, 14, "C"]]],
    ["Stage 6", "Gunsmoke Swallowtail", "Gunpowder-Covered Street", "Hell of Black Moths", [[:sw, 349]]],
    ["Stage 6", "Black Moth and Poison Wasp", "Artificial Human Testing Grounds", "Point of Miracles", [[:sw, 222]]],
    ["Stage 6", "Narora | Merry, the Moonbathed One", "Control Room", "Sea of Stars", [[:sw, 352]]],
    ["Stage 6", "Phantom of the Great Ocean", "Silent Ground of Faint Light", "Lingering Phantoms", [[:sw, 228]]],
    ["Stage 6", "Corpse Collector of the Abyss", "Ancient Dark Gate Ruins", "The Abyss", [[:sw, 227]]],

    # Stage 7 ---------------------------------------------------------------
    ["Stage 7", "Fortress Colossus", "Security Station", "Seaside Fortress", [[:sw, 264], [:ss, 339, 27, "A"], [:sw, 265], [:ss, 342, 2, "A"]]],
    ["Stage 7", "Devourer of Flowerbeds | Ave Maria", "Realm of Dark Thoughts", "Seaside Fortress", [[:ss, 364, 51, "B"], [:ss, 364, 51, "D"]]],
    ["Stage 7", "Sorceress of the Winter Sea | Qian", "Sunken Floor", "Seaside Fortress", [[:ss, 338, 54, "B"], [:ss, 338, 54, "C"]]],
    ["Stage 7", "Guardian of the Meridian", "Distant Device", "Gray Passage", [[:sw, 266], [:ss, 369, 28, "B"]]],
    ["Stage 7", "The Eternal Ermerlius", "Blood-Soaked Extrusion Furnace", "Seaside Fortress", [[:ss, 379, 1, "B"], [:ss, 379, 1, "D"]]],

    # Finale ----------------------------------------------------------------
    ["Finale", "Union Gunblade | Ji-Chang", "Sunken Layer", "Further Down", [[:ss, 278, 184, "B"], [:ss, 278, 184, "C"]]],
    ["Finale", "Eternal Descender", "Dream of Eternal Descent", "Further Down", [[:ss, 371, 25, "B"], [:ss, 371, 25, "C"]]],
    ["Finale", "Huntress of Seeds | Cinnabar Red", "Ruins of The End", "Further Down", [[:ss, 276, 79, "B"], [:ss, 276, 79, "C"]]],
    ["Finale", "Perfect Absorption", "Flowing Corpses", "Further Down", [[:ss, 382, 65, "B"], [:ss, 382, 65, "D"]]],
    ["Finale", "Smoldering Petal | Fang Yu", "Further Down, ■■", "Further Down", [[:ss, 290, 18, "B"], [:sw, 287]]],
    ["Finale", "Fly Hospitaller", "The End", "The End", [[:ss, 235, 2, "B"], [:ss, 235, 2, "D"]]],
    ["Finale", "Dream of Nightly Butterflies | Dolores", "Sea of Stars", "Sea of Stars", [[:ss, 133, 2, "B"], [:sw, 261]]],
    ["Finale", "The Champion", "Underground Eternal Night", "Last Lament", [[:sw, 357]]],
    ["Finale", "Narora | The White Crow", "Flowing Corpses", "Further Down", [[:sw, 356]]],
    ["Finale", "Beacon of The End", "Beneath the Spiral of The End", "Last Lament", [[:sw, 360]]],

    # Optional --------------------------------------------------------------
    ["Optional", "Mobile Execution Device", "Roams several areas", "", [[:ss, 115, 28, "B"], [:ss, 211, 257, "B"], [:ss, 243, 37, "B"], [:ss, 313, 95, "B"], [:ss, 327, 19, "B"], [:ss, 327, 19, "D"]]],
    ["Optional", "Dream of Gluttony | Victorique", "Locked Room", "", [[:sw, 440]]],
    ["Optional", "■■■■ from August 31", "Your Past, Your Comfort", "", [[:sw, 205]]],
  ]

  # What each boss drops: [kind, id, count, chance]. kind 1 = item,
  # 2 = weapon, 3 = armour. chance nil = always (its reward when it fades
  # away); a number N = battle drop with a 1-in-N chance.
  DROPS = {
    "Stained Echo of the Void"  => [[1, 32, 1, nil], [2, 247, 1, nil], [1, 8, 1, 1]],
    "Neck Lover"                => [[1, 32, 1, nil], [3, 32, 1, nil], [1, 5, 1, 1], [1, 75, 1, 1]],
    "Drowned Infant"            => [[1, 32, 1, nil], [3, 45, 1, nil], [1, 184, 1, nil], [1, 3, 1, 1]],
    "Night Owl"                 => [[1, 32, 1, nil], [3, 63, 1, nil], [1, 6, 1, 1]],
    "Wrapped Agony"             => [[1, 32, 1, nil], [3, 157, 1, nil], [1, 6, 1, 1]],
    "Centipedal Cyst"           => [[1, 32, 1, nil], [1, 316, 1, nil], [1, 8, 1, 1], [1, 6, 1, 1]],
    "Polluted Asteroid"         => [[1, 312, 1, nil], [1, 7, 1, 1]],
    "Suspicious Woman"          => [[1, 32, 1, nil], [1, 339, 1, nil], [3, 56, 1, nil]],
    "Unfaithful Hound"          => [[1, 32, 1, nil], [1, 315, 1, nil], [1, 125, 1, 1], [1, 6, 1, 1]],
    "Clone Number 17"           => [[1, 32, 1, nil], [3, 339, 1, nil]],
    "Union Marksman"            => [[1, 32, 1, nil], [3, 52, 1, nil]],
    "Bloodcursed One"           => [[1, 32, 1, nil], [3, 42, 1, nil], [1, 3, 1, 1], [1, 125, 1, 1], [1, 8, 1, 1]],
    "Obsessed Doctor"           => [[1, 32, 1, nil], [3, 172, 1, nil], [1, 6, 1, 1], [1, 20, 1, 1]],
    "Descended Nightdew Angel"  => [[1, 32, 1, nil], [1, 321, 1, nil], [1, 125, 1, 1]],
    "Corpse Collector"          => [[1, 32, 1, nil], [1, 317, 1, nil], [1, 247, 1, nil]],
    "Fog-Crazed Demon"          => [[1, 32, 1, nil], [1, 314, 1, nil], [1, 125, 1, 1], [1, 8, 1, 1], [1, 7, 1, 1]],
    "Father of Absolution"      => [[1, 6, 1, 10], [1, 107, 1, 2]],
    "Ranchmaster"               => [[1, 32, 1, nil], [1, 327, 1, nil], [1, 6, 1, 1]],
    "Screwhead"                 => [[1, 32, 1, nil], [2, 157, 1, nil], [1, 6, 1, 1], [1, 20, 1, 1]],
    "Escapee"                   => [[1, 32, 1, nil], [3, 180, 1, nil], [1, 6, 1, 1], [1, 20, 1, 1]],
    "Clone Number 11"           => [[1, 32, 1, nil], [3, 171, 1, nil]],
    "Red-Clad Giant"            => [[1, 32, 1, nil], [1, 326, 1, nil], [1, 125, 1, 1], [1, 5, 1, 1]],
    "False Dragon of the Depths" => [[1, 32, 1, nil], [1, 322, 1, nil], [1, 7, 1, 1]],
    "Young Sculptor"            => [[1, 32, 1, nil], [3, 174, 1, nil], [1, 6, 1, 1], [1, 5, 1, 1]],
    "Nameless One of the Vessel" => [[1, 32, 1, nil], [1, 328, 1, nil], [1, 368, 1, nil], [1, 4, 1, 1]],
    "Sludgeface"                => [[1, 32, 1, nil], [3, 22, 1, nil], [1, 6, 1, 1], [1, 74, 1, 1]],
    "Expedition Team Member"    => [[1, 32, 1, nil], [3, 2, 1, nil], [1, 6, 1, 1]],
    "The Great Alchemist"       => [[1, 32, 1, nil], [1, 334, 1, nil], [1, 7, 1, 1], [1, 72, 1, 1], [1, 32, 1, 1]],
    "Naive Tree of the Forest"  => [[1, 32, 1, nil], [1, 318, 1, nil], [1, 6, 1, 1]],
    "Polluted Water Pupa"       => [[1, 32, 1, nil], [3, 384, 1, nil], [1, 21, 1, 5], [1, 6, 1, 1], [1, 18, 1, 1]],
    "Orchid Blood"              => [[1, 32, 1, nil], [3, 346, 1, nil]],
    "Humanoid Collective"       => [[1, 32, 1, nil], [1, 330, 1, nil]],
    "Lovecalling Beast"         => [[1, 32, 1, nil], [3, 391, 1, nil]],
    "Electric Lily | Voltaic Security Officer" => [[1, 32, 1, nil], [3, 394, 1, nil], [1, 3, 1, 1]],
    "Great Disaster of the Sea" => [[1, 32, 1, nil], [1, 336, 1, nil], [1, 7, 1, 1]],
    "Purity and Addiction"      => [[1, 32, 1, nil], [3, 388, 1, nil], [1, 6, 1, 1]],
    "Sway Misa"                 => [[1, 32, 1, nil], [3, 135, 1, nil], [1, 319, 1, nil], [1, 6, 1, 1], [1, 5, 1, 5], [1, 49, 1, 3]],
    "Mistress of the Painting"  => [[1, 32, 1, nil], [1, 333, 1, nil]],
    "Sulfur King"               => [[1, 32, 1, nil], [1, 331, 1, nil]],
    "Shadow of the Stars' Mana" => [[1, 32, 1, nil], [1, 332, 1, nil], [1, 7, 1, 1]],
    "Neverending Warfare"       => [[1, 32, 1, nil], [3, 393, 1, nil]],
    "Peacock Mound"             => [[1, 32, 1, nil], [1, 344, 1, nil]],
    "Incinerator of Flowers | The Red Crow" => [[1, 32, 1, nil], [1, 44, 2, nil], [1, 43, 2, nil], [3, 350, 1, nil], [1, 6, 1, 1]],
    "Coffin of Bitter Resentment" => [[1, 32, 1, nil], [1, 303, 1, nil], [1, 7, 1, 1], [1, 308, 1, 1]],
    "Lunar Keystone MS07-1103"  => [[1, 32, 1, nil], [3, 67, 1, nil], [1, 6, 1, 1]],
    "Champion's Faithful | The Black Crow" => [[1, 32, 1, nil], [3, 395, 1, nil], [1, 6, 1, 1]],
    "Dream of Filthy Cicadas | The Assassin" => [[1, 32, 1, nil], [1, 43, 1, nil]],
    "Dead Man's Avarice"        => [[1, 32, 1, nil], [3, 173, 1, nil], [1, 6, 1, 1]],
    "Drowned in a Moonlit Dream" => [[1, 32, 1, nil], [2, 162, 1, nil], [1, 21, 1, 5], [1, 6, 1, 1], [1, 18, 1, 1]],
    "Narora | Lord of Thorns"   => [[1, 32, 1, nil], [1, 275, 1, nil], [1, 368, 1, nil], [1, 6, 1, 1]],
    "Raven of the Blade"        => [[1, 32, 1, nil], [1, 541, 1, nil], [3, 344, 1, nil], [1, 6, 1, 1], [1, 8, 1, 20]],
    "Gunsmoke Swallowtail"      => [[1, 32, 1, nil], [1, 338, 1, nil], [1, 7, 1, 1]],
    "Black Moth and Poison Wasp" => [[1, 32, 1, nil], [1, 346, 1, nil], [1, 347, 1, nil], [1, 7, 1, 1]],
    "Narora | Merry, the Moonbathed One" => [[1, 32, 1, nil], [1, 341, 1, nil], [1, 368, 1, nil], [1, 7, 1, 1], [1, 425, 1, 2]],
    "Phantom of the Great Ocean" => [[1, 32, 1, nil], [1, 342, 1, nil], [1, 7, 1, 1]],
    "Corpse Collector of the Abyss" => [[1, 32, 1, nil], [1, 335, 1, nil], [1, 320, 1, nil], [1, 476, 1, 1]],
    "Fortress Colossus"         => [[2, 443, 1, nil], [3, 374, 1, nil], [1, 7, 1, 15]],
    "Devourer of Flowerbeds | Ave Maria" => [[1, 32, 1, nil], [3, 345, 1, nil], [1, 6, 1, 1]],
    "Sorceress of the Winter Sea | Qian" => [[1, 32, 1, nil], [3, 340, 1, nil], [1, 6, 1, 1]],
    "Guardian of the Meridian"  => [[1, 32, 1, nil], [1, 352, 1, nil], [1, 3, 1, 1]],
    "The Eternal Ermerlius"     => [[1, 32, 1, nil], [1, 85, 1, nil]],
    "Union Gunblade | Ji-Chang" => [[1, 32, 1, nil], [1, 510, 1, nil], [1, 3, 1, 3]],
    "Eternal Descender"         => [[1, 32, 1, nil], [3, 386, 1, nil], [1, 3, 1, 3]],
    "Huntress of Seeds | Cinnabar Red" => [[1, 32, 1, nil], [3, 343, 1, nil], [1, 6, 1, 1]],
    "Perfect Absorption"        => [[1, 32, 1, nil], [3, 398, 1, nil]],
    "Smoldering Petal | Fang Yu" => [[1, 32, 1, nil], [3, 338, 1, nil], [2, 456, 1, nil]],
    "Fly Hospitaller"           => [[1, 32, 1, nil], [3, 341, 1, nil], [1, 6, 1, 1]],
    "Dream of Nightly Butterflies | Dolores" => [[1, 32, 1, nil]],
    "The Champion"              => [[1, 32, 1, nil], [1, 343, 1, nil], [1, 368, 9, nil], [1, 7, 1, 1]],
    "Narora | The White Crow"   => [[1, 32, 1, nil], [1, 351, 1, nil], [1, 232, 1, nil], [1, 8, 1, 10]],
    "Beacon of The End"         => [],
    "Mobile Execution Device"   => [[1, 45, 3, nil], [3, 185, 1, nil], [1, 476, 1, 1], [1, 46, 1, 1]],
    "Dream of Gluttony | Victorique" => [[1, 32, 1, nil], [3, 377, 1, nil]],
    "■■■■ from August 31"       => [[1, 32, 1, nil], [3, 130, 1, nil], [1, 6, 1, 1]],
  }

  def self.drop_object(d)
    case d[0]
    when 1 then $data_items[d[1]]
    when 2 then $data_weapons[d[1]]
    else        $data_armors[d[1]]
    end
  end

  # A boss soul: a key item named "... Soul" / "... Soul Remnant" (the
  # generic souls from normal fights are ordinary items, not counted here).
  def self.soul?(d)
    o = drop_object(d)
    d[0] == 1 && o && o.itype_id == 2 && o.name =~ /Soul/
  end

  def self.souls(name)
    (DROPS[name] || []).select { |d| soul?(d) }.map { |d| drop_object(d) }.compact
  end

  def self.other_drops(name)
    (DROPS[name] || []).reject { |d| soul?(d) }.select { |d| drop_object(d) }
  end

  def self.beaten?(records)
    records.any? do |r|
      if r[0] == :sw
        $game_switches[r[1]]
      else
        $game_self_switches[[r[1], r[2], r[3]]] || wins.include?([r[1], r[2]])
      end
    end
  end

  #--------------------------------------------------------------------------
  # * Wins this script saw itself: [map ID, event ID] of boss events you
  #   beat. Kept in the save file. Needed for bosses that respawn, whose
  #   events reset after the fight.
  #--------------------------------------------------------------------------
  def self.wins
    $game_system && $game_system.respond_to?(:bosstracker_wins) ? $game_system.bosstracker_wins : []
  end

  # Every boss event the list knows about.
  def self.boss_events
    @boss_events ||= BOSSES.flat_map { |b| b[4].select { |r| r[0] == :ss }.map { |r| [r[1], r[2]] } }.uniq
  end

  def self.battle_source=(v); @battle_source = v; end

  def self.on_victory
    src = @battle_source
    @battle_source = nil
    wins << src if src && boss_events.include?(src) && !wins.include?(src)
  end

  def self.madness_spread?
    $game_switches[MADNESS_SWITCH]
  end

  # Not listed yet: a madness-only boss before the madness has spread
  # (still listed if it somehow counts as beaten already).
  def self.hidden?(b)
    HIDE_UNTIL_MADNESS && MADNESS_BOSSES.include?(b[1]) &&
      !madness_spread? && !beaten?(b[4])
  end

  # The bosses the list shows right now.
  def self.listed
    BOSSES.reject { |b| hidden?(b) }
  end

  def self.hidden_count
    BOSSES.count { |b| hidden?(b) }
  end

  def self.sections
    listed.map { |b| b[0] }.uniq
  end

  def self.open
    SceneManager.call(Scene_BossTracker)
  end

  #--------------------------------------------------------------------------
  # * Hotkey: Shift + OPEN_KEY (only while the game window is focused)
  #--------------------------------------------------------------------------
  GetAsyncKeyState    = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  GetForegroundWindow = Win32API.new('user32', 'GetForegroundWindow', '', 'i')
  GAME_HWND = Win32API.new('user32', 'FindWindowA', 'pp', 'i').call('RGSS Player', 0)

  def self.poll_key
    return unless OPEN_KEY
    down = (GetAsyncKeyState.call(OPEN_KEY) & 0x8000) != 0 &&
           (GetAsyncKeyState.call(0x10) & 0x8000) != 0          # Shift held
    down &&= (GAME_HWND == 0 || GetForegroundWindow.call == GAME_HWND)
    @requested = true if down && !@was_down && SceneManager.scene.is_a?(Scene_Map)   # only on the map, so a press elsewhere isn't saved up for later
    @was_down = down
  end

  def self.requested?;    @requested;         end
  def self.clear_request; @requested = false; end
end

class << Input
  alias bosstracker_input_update update
  def update
    bosstracker_input_update
    BossTracker.poll_key rescue nil
  end
end

class Scene_Map < Scene_Base
  alias bosstracker_update update
  def update
    bosstracker_update
    bosstracker_check_open
  end

  def bosstracker_check_open
    return unless BossTracker.requested?
    return if scene_changing?
    if $game_map.interpreter.running? || $game_message.busy?
      BossTracker.clear_request      # not during cutscenes / events
      return
    end
    return if $game_player.moving?
    BossTracker.clear_request
    Sound.play_ok
    BossTracker.open
  end
end

#==============================================================================
# ** Window_BossTrackerHeader
#==============================================================================
class Window_BossTrackerHeader < Window_Base
  def initialize
    super(0, 0, Graphics.width, fitting_height(1))
  end

  def set(main_done, main_total, opt_done, opt_total, hiding)
    contents.clear
    change_color(system_color)
    draw_text(0, 0, 160, line_height, "Boss Tracker")
    change_color(normal_color)
    draw_text(130, 0, 260, line_height,
              "#{main_done} / #{main_total} beaten  (optional #{opt_done}/#{opt_total})")
    change_color(normal_color, false)
    contents.font.size = 16
    draw_text(0, 0, contents.width, line_height,
              hiding ? "Enter: drops   Shift: show all" : "Enter: drops   Shift: hide beaten", 2)
    contents.font.size = Font.default_size
    change_color(normal_color)
  end
end

#==============================================================================
# ** Window_BossTrackerList
#==============================================================================
class Window_BossTrackerList < Window_Selectable
  def initialize(y)
    rows = (Graphics.height - y - 24) / 48                # whole two-line rows only
    super(0, y, Graphics.width, rows * 48 + 24)
    @hide_done = false
    refresh
    select(0)
    activate
  end

  attr_reader :hide_done

  def toggle_hide
    @hide_done = !@hide_done
    refresh
    select(0)
  end

  def item_max
    @rows ? @rows.size : 0
  end

  def item_height
    line_height * 2
  end

  def current_boss
    row = @rows && @rows[index]
    row && row[0] == :boss ? row[1] : nil
  end

  def make_rows
    @rows = []
    listed = BossTracker.listed
    listed.map { |b| b[0] }.uniq.each do |sec|
      list = listed.select { |b| b[0] == sec }
      done = list.count { |b| BossTracker.beaten?(b[4]) }
      shown = @hide_done ? list.reject { |b| BossTracker.beaten?(b[4]) } : list
      next if shown.empty? && @hide_done
      @rows << [:head, sec, done, list.size]
      shown.each { |b| @rows << [:boss, b] }
    end
    n = BossTracker.hidden_count
    @rows << [:note, n] if n > 0
  end

  def refresh
    make_rows
    @vtop = 0
    create_contents
    draw_all_items
  end

  # Only the rows on screen are drawn (77 bosses at once made opening the
  # list and hiding beaten bosses slow); scrolling draws the new page.
  def contents_height; height - standard_padding * 2; end
  def top_row; @vtop || 0; end

  def top_row=(row)
    row = [[row, row_max - 1].min, 0].max
    return if row == top_row
    @vtop = row
    contents.clear
    draw_all_items
  end

  def item_rect(index)
    r = super
    r.y -= top_row * item_height
    r
  end

  def draw_all_items
    first = top_row
    last = [first + page_row_max, item_max].min - 1
    (first..last).each { |i| draw_item(i) }
  end

  def draw_item(index)
    row = @rows[index]
    rect = item_rect(index)
    x = rect.x + 4
    w = rect.width - 8
    contents.font.size = 18
    if row[0] == :note
      y = rect.y + line_height / 2
      contents.font.size = 16
      change_color(normal_color, false)
      draw_text(x, y, w, line_height,
                "+#{row[1]} more #{row[1] == 1 ? 'boss appears' : 'bosses appear'} once the madness spreads (beat the Fly Hospitaller)")
    elsif row[0] == :head
      y = rect.y + line_height / 2
      change_color(system_color)
      draw_text(x, y, w, line_height, row[1])
      change_color(normal_color, false)
      draw_text(x, y, w, line_height, "#{row[2]} / #{row[3]}", 2)
    else
      b = row[1]
      y = rect.y
      done = BossTracker.beaten?(b[4])
      change_color(done ? BossTracker::DONE_COLOR : normal_color)
      draw_text(x + 4, y, 24, line_height,
                done ? BossTracker::DONE_MARK : BossTracker::TODO_MARK)
      draw_text(x + 28, y, 300, line_height, b[1])
      souls = BossTracker.souls(b[1])
      unless souls.empty?
        contents.font.size = 16
        change_color(BossTracker::SOUL_COLOR)
        draw_text(x + 330, y, w - 330, line_height, souls.map(&:name).join(" / "), 2)
      end
      contents.font.size = 15
      change_color(normal_color, false)
      where = b[3].empty? ? b[2] : "#{b[2]}  (#{b[3]})"
      draw_text(x + 28, y + line_height - 2, w - 120, line_height, where)
      n = BossTracker.other_drops(b[1]).size
      draw_text(x, y + line_height - 2, w, line_height, "Enter: drops (#{n})", 2) if n > 0
    end
    change_color(normal_color)
    contents.font.size = Font.default_size
  end

  def process_handling
    super
    return unless open? && active
    if Input.trigger?(:A)
      Sound.play_cursor
      toggle_hide
      call_handler(:hide)
    end
  end
end

#==============================================================================
# ** Window_BossDrops - what a boss drops besides its soul
#==============================================================================
class Window_BossDrops < Window_Base
  WIDTH = 440

  def initialize
    super((Graphics.width - WIDTH) / 2, 60, WIDTH, fitting_height(4))
    self.openness = 0
    self.z = 200
    self.back_opacity = 255
  end

  def show_boss(name)
    list = BossTracker.other_drops(name)
    souls = BossTracker.souls(name)
    rows = 1 + (souls.empty? ? 0 : 1) + list.size + 1
    self.height = fitting_height(rows)
    self.y = [(Graphics.height - height) / 2, 0].max
    create_contents
    contents.font.size = 18
    change_color(system_color)
    draw_text(0, 0, contents_width, line_height, name)
    y = line_height
    unless souls.empty?
      contents.font.size = 16
      change_color(BossTracker::SOUL_COLOR)
      draw_text(0, y, contents_width, line_height, "Soul: " + souls.map(&:name).join(" / "))
      y += line_height
    end
    list.each do |d|
      o = BossTracker.drop_object(d)
      contents.font.size = 18
      draw_icon(o.icon_index, 0, y)
      change_color(normal_color)
      draw_text(26, y, contents_width - 150, line_height, o.name)
      contents.font.size = 15
      change_color(normal_color, false)
      info = if d[3].nil? then (d[2] > 1 ? "x#{d[2]}" : "reward")
             elsif d[3] <= 1 then "battle drop"
             else "battle drop, 1 in #{d[3]}"
             end
      draw_text(0, y, contents_width, line_height, info, 2)
      y += line_height
    end
    contents.font.size = 15
    change_color(normal_color, false)
    draw_text(0, y, contents_width, line_height, "Enter / Esc: close", 1)
    change_color(normal_color)
    contents.font.size = Font.default_size
  end
end

#==============================================================================
# ** Scene_BossTracker
#==============================================================================
class Scene_BossTracker < Scene_MenuBase
  def start
    super
    @header = Window_BossTrackerHeader.new
    @list = Window_BossTrackerList.new(@header.height)
    @list.set_handler(:cancel, method(:return_scene))
    @list.set_handler(:ok,     method(:on_ok))
    @list.set_handler(:hide,   method(:refresh_header))
    @drops = Window_BossDrops.new
    @drops.viewport = @viewport
    refresh_header
  end

  def update
    super
    if @drops.open? && @drops.openness == 255 && !@list.active
      if Input.trigger?(:C) || Input.trigger?(:B)
        Sound.play_cancel
        @drops.close
        @list.contents_opacity = 255
        @list.activate
      end
    end
  end

  def on_ok
    boss = @list.current_boss
    if boss && !BossTracker.other_drops(boss[1]).empty?
      @drops.show_boss(boss[1])
      @drops.open
      @list.contents_opacity = 60       # dim the list behind it
    else
      Sound.play_buzzer
      @list.activate
    end
  end

  def refresh_header
    main = BossTracker.listed.reject { |b| b[0] == "Optional" }
    opt  = BossTracker.listed.select { |b| b[0] == "Optional" }
    @header.set(main.count { |b| BossTracker.beaten?(b[4]) }, main.size,
                opt.count { |b| BossTracker.beaten?(b[4]) }, opt.size,
                @list.hide_done)
  end
end

class Game_System
  def bosstracker_wins
    @bosstracker_wins ||= []
  end
end

class Game_Interpreter
  alias bosstracker_command_301 command_301
  def command_301
    BossTracker.battle_source = [@map_id, @event_id] unless $game_party.in_battle
    bosstracker_command_301
  end
end

module BattleManager
  class << self
    alias bosstracker_process_victory process_victory
    def process_victory
      BossTracker.on_victory rescue nil
      bosstracker_process_victory
    end
    alias bosstracker_process_abort process_abort
    def process_abort
      BossTracker.battle_source = nil
      bosstracker_process_abort
    end
    alias bosstracker_process_defeat process_defeat
    def process_defeat
      BossTracker.battle_source = nil
      bosstracker_process_defeat
    end
  end
end
