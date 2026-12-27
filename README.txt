PLAYER JOURNAL 0.6.0, for World of Warcraft: Forever

COMMANDS
  /pj           open or close the journal (also in the minimap's addon menu)
  /pj Name      open that person
  /pj meter     turn on the game's damage meter (see PVP)
  /pj status    counts, and whether the game is hiding chat right now

WHO GETS A PROFILE
  Anyone who talks near you, whispers you, joins your group, shares your
  battleground, trades, duels or exchanges mail with you, or whom you target.
  Both factions. Seeing someone in General chat does not create a profile.
  "Options" in the window changes this.

LOOT
  Items your group members and you pick up in a dungeon, raid or group are saved,
  uncommon (green) and better. "Options" can add grey and white items.

PVP
  You killed      killing blows by you or your pet.
  Group killed    killing blows by a group member, with their name, and honorable
                  kills where the game does not say who landed the blow. In
                  battlegrounds your own kills can end up here too.
  Killed by       the player who landed the killing blow on you.
  Attacked by     players who damaged you, read after the fight. If you survive
                  this needs the game's own damage meter to be on.
  Not possible: attacks that never hurt you, and kills by your group that the
  game does not report to you, such as far away ones.

FRIENDS, AVOID, KILL ON SIGHT AND FAVORITES
  The star next to a name makes that person a favorite. The Friend, Avoid
  and Kill on Sight buttons on a profile set a tag, one at a time. The four small
  buttons above the People list show only the people with that mark. Avoid is for
  people you do not want to group with again. Only you set it.
  Tags also come by themselves: Friend from your friends lists, Kill on Sight
  from the Spy addon's list for this character while Spy is running. A tag you set
  or remove yourself wins. The journal never changes those lists.
  Battle.net friends count once you have been online with that character.
  "Options" can turn the automatic tags off.

HOVERING AND GROUPS
  Hover over a player who is in your journal, and the game's tooltip also shows
  their tag, the start of your note, your history together and where you last saw
  them.
  When someone tagged Avoid or Kill on Sight is in your group, a box, a chat line
  and a sound tell you, once per group. Click the name in chat to open the profile.
  "Options" turns the hover info, the warning and the sound off separately.

NOTES
  Click the note to write; it opens to its full size. Enter starts a new line.
  It is saved when you leave the box, up to 4,000 characters.

WHAT IS NEVER SAVED
  Trade, Services and group-finder channels.

SAVED DATA (for a later backup, sync or website tool)
  File: WTF\Account\<account>\SavedVariables\PlayerJournal.lua
  The game writes it when you log out or /reload. Copy it to back it up.

  PlayerJournalDB
    players[id]   name, guid, class, race, faction, guild, level, note,
                  fav, tag (friend, avoid, kos, or none = no automatic tag),
                  first, last (unix time), firstPlace, lastPlace (place ids),
                  prev, prevPlace = last seen before the latest visit,
                  levels = { time, level, time, level, ... }, met = times seen,
                  messages, meetings (other entries), shared (dungeons, raids,
                  battlegrounds, arenas), groups, kills, groupKills, deaths,
                  attacks = totals used for sorting
    places[id]    zone, sub, map
    runs[id]      kind (dungeon raid bg arena scenario group), name, diff, start,
                  stop, players, foes (player ids), bosses, result, char
    chars[id]     your own characters
    bnet[id]      the Battle.net friend a player belongs to
    chunks[n]     up to 500 log entries, one per line
    tail[n]       the newest entries, not yet joined into a chunk

  Log entry:  time;p<player>;kind;level;z<place>;r<run>;c<char>;x:y;text
    Player 0 is you. x:y is in tenths of a percent. Line breaks are \n.
    Entries are roughly, not strictly, in time order.
    kind: s say, y yell, e emote, E your emote at them, w whisper from,
          W whisper to, p party, r raid, i instance, g guild, c/Name channel,
          m mail from, M mail to, t trade, d duel, l loot, x crossed paths,
          k you killed them, K your group killed them, v they killed you,
          a they attacked you, h messages the game hid and that could not be recovered
