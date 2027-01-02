PLAYER JOURNAL 0.12.3, for World of Warcraft: Forever

COMMANDS
  /pj           open or close the journal (also in the minimap's addon menu)
  /pj Name      open that person
  /pj target    open the player you target, or point at
  /pj water     ask a mage for water and food (also /pj food)
  /pj meter     turn on the game's damage meter (see PVP)
  /pj status    counts, and whether the game is hiding chat right now
  /pj help      the commands, in chat
  /pj backup    copy your journal out, or bring one back (see BACKUP)
  /pj debug     open or close the debug panel, once it is turned on (see DEBUG PANEL)

KEYS
  In the game's Key Bindings, under Player Journal: "Open your target's entry",
  "Open the journal" and "Ask a mage for water and food". None has a key until you pick
  one. The first opens the
  player you target, or else the one under your mouse, and creates their profile
  if needed. Press it again to close the journal.

MINIMAP BUTTON
  Click it to open or close the journal, right-click it for the options, and drag it to
  move it around the minimap. "Minimap button" under "Options" removes it. An addon that
  tidies up minimap buttons, such as Leatrix Plus, may put it away until you tell it to
  keep Player Journal.

OPTIONS
  The gear at the top right of the window opens the Options page. Pick a section at the
  left: Profiles, Saving, Display, Alerts, Mages or Journal. Every option has a
  line that says what it does. Click anywhere on it to turn it on or off. The button
  at the top right of the page, the gear and any tab take you back. The options are the
  same for all your characters, except what you ask mages for. Turning one off deletes
  nothing you have saved about people.
  You can also get there from the game's own Options: AddOns, Player Journal.

WHO GETS A PROFILE
  A new journal asks this when you first log in. "Options" has the same two choices,
  and switches for strangers. Changing it deletes nobody.
  People you play with: anyone in a whisper, mail, fight, duel, trade, group or
  battleground with you. Also strangers who buff or revive you, or
  whom you buff. To leave those out, turn off both "Buffs and revives" and "Offer to say
  thanks".
  Everyone you meet: those, and anyone who talks near you or whom you target.
  Until you choose, only people you play with are saved. A journal from before this
  question saves what it did before.
  Both factions. Seeing someone in General chat does not create a profile.

WHAT PEOPLE SAY
  The second question of a new journal. It is off until you turn it on, there or with
  "What people say" under "Options". A journal from before this question goes on saving.
  Off: whispers, chat, emotes and mail are not saved, neither theirs nor yours, and no
  mail subjects. Someone who whispers you or groups with you still gets a profile, with
  when you met and when you were last in touch. Notes, tags, labels, runs, loot, trades,
  duels, fights, buffs and paths work as always.
  On: what people with a profile say to you or near you is saved from then on, and what
  you say. Guild chat has a switch of its own, and so has General chat, which "Everyone
  you meet" turns on.
  Turning it off keeps what is saved already. To remove that, delete the person.
  While it is off, the Stats tab for a single character leaves out people you only talked
  or mailed with.

SEE AND DELETE WHAT IS SAVED
  A person's profile shows your history with them: messages, runs, trades, fights and your
  note. "Delete profile" there removes the person, all of that and their paths. It cannot
  be undone. If you deal with them again later, they get a new, empty profile.
  What stays: what you said yourself in say, party and similar chat, and their name where
  it is part of something else, such as your line, an entry about who killed them, or a mail
  of theirs that is still in your mailbox, so that it is not saved again. Backups you made
  still have them, and so has the copy that is kept for a week after an import.
  To delete the whole journal, close the game and delete the files PlayerJournal.lua and
  PlayerJournal.lua.bak, see SAVED DATA for the folder.

LOOT
  Items your group members and you pick up in a dungeon, raid or group are saved,
  uncommon (green) and better. "Options" can add grey and white items.

PVP
  You killed      killing blows by you or your pet.
  Group killed    killing blows by a group member, with their name, and honorable
                  kills where the game does not say who landed the blow. In
                  battlegrounds your own kills can end up here too.
  Killed you      the player who landed the killing blow on you.
  Killed your     the player who landed the killing blow on a group member. Read
  group           after the fight, and only while the damage meter is on.
  Attacked you    players who damaged you, read after the fight. If you survive
                  this needs the game's own damage meter to be on.
  Not possible: attacks that never hurt you, and kills by your group that the
  game does not report to you, such as far away ones.

FRIENDS, AVOID, KILL ON SIGHT AND FAVORITES
  The star next to a name makes that person a favorite. The Friend, Avoid
  and Kill on Sight buttons on a profile set a tag, one at a time. The five small
  buttons above the People list show only your favorites, friends, people to avoid,
  Kill on Sight or Gankers, in that order. Avoid is for people you do not want to
  group with again. Only you set it.
  Tags also come by themselves: Friend from your friends lists, Kill on Sight
  from the Spy addon's list for this character while Spy is running. A tag you set
  or remove yourself wins. The journal never changes those lists.
  Battle.net friends count once they have been online with that character while you
  were. Only their characters in World of Warcraft: Forever count.
  "Options" can turn the automatic tags off.

GANKERS
  An enemy who kills you or a group member while 6 or more levels above the one
  who died, or too high for the game to show a level, gets the Ganker label by
  itself. It stands next to the other tags. The x takes it off until they do it
  again. Duels do not count, nor do players who only hit you. When their level was
  never seen, the kill is saved without the label.

LABELS
  "+ Add label" on a profile opens your list of labels. A person can have several.
  Type a new one below the list; right-click one to rename or delete it. The list
  above People filters by label. All your characters share them.

HOVERING AND GROUPS
  Hover over a player who is in your journal, and the game's tooltip also shows
  their tag, the start of your note, your history together, when and where you last
  saw them (the clock) and when and where you first met (the green flag). After a
  whisper, guild or General chat it says "last heard from", without a place. A
  profile has both on cards; point at one for the exact date and time.
  It comes in two layouts, which you choose in "Options": Roomy, in groups with space
  between and only the zone of a place, or Compact, close together with the full place. What is from Player Journal stands between the gold lines.
  When someone tagged Avoid or Kill on Sight is in your group, a box, a chat line
  and a sound tell you, once per group. Click the name in chat to open the profile.
  With Total RP 3 the hover info is in its tooltip when that one replaces the game's.
  "Options" turns the hover info, the warning and the sound off separately.

  Someone you ran with, whispered with, tagged, labelled or wrote a note about gets
  a line in chat when they join your group or whisper you, once per visit. In a
  raid or battleground it is one line for everybody. "Options" turns this off.

NAMES IN CHAT
  Point at a player's name in chat to see the same as when you hover over them.
  Right-click the name and choose "Open in Player Journal" for the profile. The same
  entry is in the menu of a player's frame: target, focus, party, raid and enemy.
  A small journal icon stands before the names of people you ran with, whispered or
  traded with, fought, tagged, labelled or wrote a note about, from half an hour
  after you first met them. "Options" turns the icon off.
  None of this works on messages the game hides from addons, such as those sent
  during boss fights and PvP matches.

GROUP FINDER
  A journal icon stands before a listing when its leader or a member is in your
  journal, and with it a warning sign if you tagged one of them Avoid or Kill on
  Sight. Point at the listing for your history with them. The game names the members
  only of groups up to 10. "Options" turns this off.

BUFFS, REVIVES AND THANKS
  This is about people outside your group in the open world, and about buffs that
  last at least five minutes. Shields and heals do not count.
  Buffed you, Revived you: saved with the person. A small box offers to thank them.
  It also comes after a trade in which a mage gave you water or food.
  "Say thanks" makes your character use the game's /thank emote on them, or sends a
  message of your own (see YOUR THANK-YOU). The box goes
  away after 30 seconds, and comes at most once in ten minutes for the same person.
  You buffed: the journal waits two minutes for a buff, an emote or a word of thanks
  from them. A buff of theirs that you still have counts too. A pill on their
  profile and in the hover info then shows two numbers: answered, and not. Point at the
  one on the profile for the words. Several buffs in a row count as one.
  During a fight the game hides buffs, so they are read when it is over, and a buff
  you gave is not judged before that. If you go through a loading screen or into a
  dungeon while it waits, the answer is not known and the buff is not counted.
  "Options" turns the counting and the box off separately.

WATER AND FOOD FROM MAGES
  What a mage conjured and gave you in a trade is added up, on all your characters. A
  pill on their profile and in the hover info shows it: a drop with the water, a loaf with
  the food. Point at the one on the profile for the words. Each trade is in their history
  with its time and place. To see who gave you most, sort the People list
  by "Water and food"; the number is both together. Trades from before this was
  counted are included. Water someone of another class passes on does not count.

ASKING A MAGE FOR WATER AND FOOD
  Target a mage and a round button appears beside the target. Point at it to read the
  whisper, click to send it. It asks for the stacks your bags are short of.
  Right-click it for water only, food only or both, and drag it to move it. Each of your
  characters has its own choice. Warriors and rogues start with food only.
  The button stays away while you fight or are dead, when your bags hold enough, if you are
  a mage yourself, for five minutes after you asked that mage, and for a mage who is of the
  other faction, dead, too low to conjure it, or more than 10 levels below you.
  Right-click a mage and choose "Ask for water and food", type /pj water, or use the key,
  and a box asks instead: your target, or else the mage in your group who gave you most.
  How much you want to have and what you whisper is under Options, Mages. "Change" in the
  box and "Amounts and words" in the button's menu take you there. It also has the switch
  for the button. "Test" beside your words shows the whisper in your chat. Only you see it.
  Where the game stops addons from sending messages, as in boss fights, a click writes the
  whisper in your chat box and you press Enter.

YOUR THANK-YOU
  "Your message", below "Offer to say thanks" under Options, Alerts, is for what the button
  sends. Write a message, and everyone you thank gets it as a whisper, or with say or as
  an emote if you choose that. {name} becomes their first name. Without a message the
  button uses the game's /thank emote. The box shows the message before you click.
  "Test" beside a message shows it in your chat with a name filled in. Only you see it,
  and nothing is sent.
  "Different messages by class, race or gender" is off until you turn it on. Each line
  has a class, a race and a gender, or any, and a message. If several fit someone, the
  highest is sent. The list sorts itself: a line that asks for more stands higher, then
  class counts before race, and race before gender. A line left on any class, any race and
  any gender is for everyone no other line fits. Whoever fits none gets the message
  for everyone. So does someone whose race or gender the game has not told yet, unless
  a line without it fits.

JOURNEY
  The Journey tab plays back where you went, from the paths the journal saves in the
  open world. Your way is the golden line. Friends and the rest of your party have
  lines in the colors of their classes. In a raid, people you marked as a friend or
  favorite, or were together with three times, have a line and the others a dot.
  You are the gold dot. A thin dashed line means the game did not tell where someone was
  for up to three minutes; they may have gone another way.
  Signs: a class icon where you met someone, a skull where you died, crossed swords
  where you killed a player, a gate for a dungeon, raid or battleground, and a round
  badge with the number where you reached a level. Playback pauses briefly at the most
  important ones. Several visits to one place are one sign.
  When you die the map turns gray and blue, and dots show the way from the graveyard.
  A hearthstone, a swirl, a gryphon, a boat or a zeppelin shows how you traveled. The way
  on a boat is dotted. When the journal can't tell a portal from a teleport, it says so.
  As playback goes on, earlier lines and signs fade, so the newest part stands out. At the
  end the whole way lights up, one continent after the other, the oldest part faintest.
  Point at a sign or a companion for more: playback waits. A click on a companion, or
  on someone you met or fought, opens their profile, and one on a dungeon, raid or
  battleground opens the run. The other signs open nothing.
  Drag the slider to any moment. Turn the mouse wheel to zoom and drag to move the
  map; "Follow the way" goes back. The menu at the bottom right picks a shorter time.
  Time you were away is left out and long stands are shortened, so the days on the
  slider are not evenly spaced. Up close, only the parts of a zone you explored are
  sharp, and the rest is dark.
  With the addon OpenMap (English game only) its map is used up close, so every zone
  is sharp, explored or not.
  In dungeons, raid instances and battlegrounds the game gives no positions.
  "Options" turns saving paths off. Your level-ups and deaths are saved as well:
  Search, "Your level-ups and deaths".

AFTER A RUN
  When a battleground ends or you leave a dungeon or raid, a small box offers to
  show who was there. It goes away after a minute. The same page is on the Shared
  runs tab for every past run. In a battleground "new" means you had never met them,
  and "met before" that you had, but not in a run. "Options" turns the box off.

GUILDS
  The Guilds tab lists every guild you met someone from. Search by name, show one
  side only, or sort by members met, last seen, most fights or name. Click a guild
  to open its page: "Members" are the people you know from it, "History" is your
  PvP record against them and everything that happened with them. A guild's name on
  a profile, in the People list, after a run or on the Stats tab opens it too.
  People count under the guild you last saw them in, also for what happened before
  they joined it.

  Your own guild stands on top, and its page lists every member the game shows you,
  also those you have never met. "Last seen by you" is from your journal, "Last
  online" from the game. "Never grouped" means since you installed Player Journal.
  Point at a member for their rank, zone and guild note. The list is not saved, and
  nobody gets a profile for being on it. In dungeons, raids and PvP matches the game
  hides the member list: then you see the last one read, or the members you know.

HELLO LINES
  When someone joins your guild whom you grouped with, tagged, labelled or wrote a
  note about, a line in chat says how you know them. When a guild member tagged
  Friend or marked as favorite logs in, a line says what you did together. People on
  your friends list count as Friend while "Automatic tags" is on. Those who were
  online before you share one line. Nobody gets more than one line a day, and there
  are none in dungeons, raids and PvP matches. Lines for logins need the game's own
  message that a guild member came online. "Options" turns hello lines off.

STATS
  The Stats tab counts everything in your journal, for all your characters or only
  the one you are playing. "Messages" are the lines, whispers, emotes and mail you
  have from or to someone. A group and the dungeon it did count as one run in "You
  ran with most", but both are in the total of shared runs. People you delete are
  no longer counted. "Buffs unanswered" is out of all buffs you gave to people
  outside your group of which the journal knows how they ended. For one character, a
  person was met when that character first had something with them.

NOTES
  Click the note to write; it opens to its full size. Enter starts a new line.
  Closed, it shows two lines. "Read all" next to it means there is more.
  It is saved when you leave the box, up to 4,000 characters.

WHAT IS NEVER SAVED
  Trade, Services and group-finder channels.

DEBUG PANEL
  For finding bugs in this addon. It is off until you pick "Debug panel" under
  "Options". Then a "Debug" button stands next to the version at the top of the
  journal. The button and /pj debug open and close the panel, and a panel you left open
  is there again after a /reload or the next login.
  It shows what /pj status says, kept up to date, and a log: teleports, boats, loading
  screens, saved paths, what the game hides, and errors of this addon with the calls
  that led to them. Point at a line to read all of it.
  "Make a report" puts the status, the errors and the newest 150 lines of the log in
  one text, with your game version, place, group, options and some other addons.
  "Copy the report" selects it, and Ctrl+C (Cmd+C on a Mac) copies it. The journal
  doesn't send the report anywhere: it stays on your computer until you paste it.
  The report leaves out chat, your own names and the names of people in your journal
  or your group. The text of an error can still hold chat or a name the journal doesn't
  know, and so can what you type. Read the report before you share it.
  The log keeps the newest 300 lines and 20 errors. Closing the panel keeps the log;
  turning the panel off under "Options" deletes it.

BACKUP
  "Back up or import" under Options, Journal, or /pj backup.
  "Copy my journal" turns all of it into one long text: people, messages, notes, runs,
  paths and options. Press Ctrl+C (Cmd+C on a Mac) and paste it into a text file. A large
  journal comes in several parts, which can go into the same file. The text is not
  encrypted: whoever has it can read your notes and saved messages. The BattleTags of
  your friends are not in it. In a journal brought back on another computer, a Battle.net
  friend therefore gets the automatic Friend tag again once they are online with that
  character. Tags you set yourself are in the backup.
  "Import a backup" takes such a text, shows what is in it, and then adds it to your
  journal. Nothing you have is deleted or replaced, and importing the same backup twice
  adds nothing. When both have a note on someone, both texts are kept, yours first; if
  that is too long for a note, yours stays and you are told whose. Your tags stay, and
  so do your options, except in a new journal whose questions are not answered yet: it
  takes the options of the backup, but does not turn on "What people say". People you
  deleted since the backup come back, and so do tags, favorites and notes you removed.
  A text that is cut off, changed or not from Player Journal is refused, and you are told
  what is wrong. Nothing in it is ever run as code.
  An import can be undone for a week, on the same page. The journal then goes back to how it was
  before it with the next /reload, without what was saved since. That week the
  journal from before is kept in the saved file, which makes that larger.
  Both make the game stand still for a moment in a large journal, so neither works in a fight.

SAVED DATA (for a later backup, sync or website tool)
  File: WTF\Account\<account>\SavedVariables\PlayerJournal.lua
  The game writes it when you log out or /reload.

  PlayerJournalDB
    players[id]   name, guid, class, race, raceKey (the game's name for
                  the race, the same in every language), gender (male, female, or
                  nothing while not known), faction, guild, level, note,
                  labels = { [label] = true },
                  ganker (true while labelled), ganks = such kills, gapMin,
                  gapMax = levels above, gapHigh = some without a known level,
                  high = last seen as ??, talk = last whisper, mail, trade or duel,
                  fav, tag (friend, avoid, kos, or none = no automatic tag),
                  why = what the profile was made for (chat, whisper, target...),
                  first, last (unix time), firstPlace, lastPlace (place ids),
                  far = last heard from, not seen (then no lastPlace),
                  prev, prevPlace = last seen before the latest visit,
                  levels = { time, level, time, level, ... }, met = "crossed paths"
                  entries, visits = times met (all until you were apart for half
                  an hour is one), near = when they were last around,
                  messages, meetings (other entries), shared (dungeons, raids,
                  battlegrounds, arenas), groups, kills, groupKills, deaths,
                  groupDeaths, attacks = totals used for sorting,
                  buffs, revives = theirs to you, answered, unanswered = yours
                  to them, by whether something came back,
                  water, food = what they conjured and gave you in trades
    places[id]    zone, sub, map
    runs[id]      kind (dungeon raid bg arena scenario group), name, diff, start,
                  stop, players, foes (player ids), bosses, result, char
    chars[id]     your own characters: name, guid, askMode (water, food, both),
                  askWaterStacks, askFoodStacks = how many stacks, when you
                  changed them (askWater, askFood before 0.12.1, in items)
    labels[n]     your labels
    bnet[id]      the Battle.net friend a player belongs to
    longBuffs     { [spell id] = true } for buffs of five minutes or more
    paths[owner]  a list of stretches, oldest first; see "Path" below. The owner is
                  c<char> for you or p<player> for someone in your group
    ask           true until you answered the questions of a new journal
    before        the journal from before the last import: time, data. undo = true puts it
                  back when the addon is next loaded
    debug         the log of the debug panel; only there while that is on
    chunks[n]     up to 500 log entries, one per line
    tail[n]       the newest entries, not yet joined into a chunk

  Log entry:  time;p<player>;kind;level;z<place>;r<run>;c<char>;x:y;text
    Player 0 is you. x:y is in tenths of a percent. Line breaks are \n.
    Entries are roughly, not strictly, in time order.
    kind: s say, y yell, e emote, E your emote at them, w whisper from,
          W whisper to, p party, r raid, i instance, g guild, c/Name channel,
          m mail from, M mail to, t trade, d duel, l loot, x crossed paths,
          k you killed them, K your group killed them, v they killed you,
          V they killed a group member,
          b they buffed you, u they revived you, B you buffed them (B+ when
          something came back, B- when nothing did, B when not known),
          L you reached a level, D you died, but not by a player (both player 0),
          a they attacked you, h lines the game hid and that could not be recovered

  Path:  time;kind;how;continent;x;y;dx,dy,seconds dx,dy,seconds ...
    One stretch of a way. It starts at x, y at that time; each step then says how far
    and how many seconds it is to the next point. In between, someone went straight and
    at an even pace, to within 6 yards for you, 12 for a party and 25 for a raid. 0,0 is standing still.
    x and y are yards on the continent, as UnitPosition gives them.
    C_Map.GetMapPosFromWorldPos turns them into a place on a map.
    kind: w on foot or riding, g as a ghost, f on a flight path, s on a boat or zeppelin
    how it began: C went on from the stretch before, L logged in, H hearthstone or
          Astral Recall, T a teleport spell, P a portal, S accepted a summoning, B the
          loading screen of a boat or zeppelin, D came out of a dungeon or battleground,
          N your position came back after the game had not told it, J anything else that
          is a break: a loading screen of unknown cause, the release to the graveyard,
          someone joining the group or their position coming back
    You died where the stretch before a ghost's ends, and came back to life where the
    ghost's ends. The entrance of a dungeon is where the stretch before it ends.
