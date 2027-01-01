# Player Journal

## 0.10.0

- A new journal asks whether to save what people say: whispers, chat, emotes and mail. This is off until you turn it on. With it off, you still see who you met, when and where, and what you did together. If you already have a journal, it keeps saving messages until you turn off "What people say" under Options. Turning it off deletes nothing.
- It also asks who it should remember: the people you play with, or everyone you meet. If you already have a journal, nothing changes. The same choice is under Options, where strangers who talk near you now have a switch of their own.
- New "Back up or import" under Options, also `/pj backup`: copy your whole journal as text, and add a backup to a journal. An import deletes and replaces nothing, and you can undo it for a week. Your friends' BattleTags are not in the text.
- Group finder: a journal icon before groups with someone you know, and your history with them when you point at the listing. People you avoid or hunt get a warning sign there.
- When someone outside your group buffs or revives you, the journal remembers it and offers a "Say thanks" button that uses the game's thank emote.
- You can write your own thank-you for that button: "Your message" beside "Offer to say thanks" under Options. It goes out as a whisper, or as say or an emote if you prefer, and can hold their name. If you like, turn on different messages by class, race or gender. The box shows what will be sent before you click.
- When you buff someone outside your group, the journal notes whether a buff, an emote or a thank-you came back within two minutes. A small pill on their profile and in the hover info shows how many were answered and how many were not, and the Stats tab has the total. Buffs from a fight are read after it, and what can't be known isn't counted.
- The hover info now also shows in Total RP 3's tooltip.
- New filter "Buffs and revives" for messages, and two new orders for the People list.
- The group finder, the buff counts and the thank-you button each have a switch under Options.
- The journal now saves where you go in the open world, and where the people in your party or raid go. The new Journey tab plays it back on the game's map: your way as a golden line, your companions in the colors of their classes, and signs where you met someone, died, reached a level, killed another player or entered a dungeon. You are a glowing gold dot. Where the game did not tell a companion's place for a short while, a thin dashed line joins the two ends. Earlier lines and signs fade as it plays. When you die, the map turns gray and blue until you are back at your body.
- It also shows how you traveled: hearthstone, teleport, portal, summoning, flight path, boat, zeppelin and the Deeprun Tram each look different. Trips from earlier test builds may only say "Portal or teleport".
- On that map, point at a sign or a companion to see who or what it was, and click it to open the profile or the run. Drag the slider to any moment, or drag and zoom the map yourself. In a raid, people you know have a line and the others are dots.
- If you have the addon OpenMap and play in English, the Journey tab uses its map when you zoom in, so every zone is sharp.
- Paths are kept from this version on, so the map starts empty. An hour of play takes about 1 to 2 KB, and about 56 KB in an open world raid of 40. Paths stay on your computer, and a companion's path goes when you delete their profile. "Where you go" under Options turns it off.
- Your level-ups and your deaths to monsters are now saved too. Find them on the Search tab under "Your level-ups and deaths".
- The journal now saves whether someone's character is male or female, when the game shows it. Nothing in the window changes. People you already have get it when you see or hear from them again, or open their profile while the game still knows them. `/pj status` says for how many it is known.
- Your own guild now has a page that lists every member the game shows you, also those you have never met: how often you were together, when you last saw them and when they were last online. It stands on top of the Guilds tab. You can show only those you grouped with, those you never grouped with, or those you have not seen in three weeks. Being on the list does not give anyone a profile.
- Hello lines: when someone you know joins your guild, a line in chat says how you know them. When a guild member you marked as friend or favorite logs in, a line says what you did together. Each person gets at most one a day, and "Hello lines for your guild" under Options turns them off.
- Options now has its own page. The gear in the title bar opens it inside the journal, with the options in groups and a line on what each one does. Your choices stay as they were. You can also get there from the game's own Options, under AddOns.
- A minimap button: click it to open or close the journal, right-click it for the options, drag it to move it. It also shows in addons that collect or keep minimap buttons, such as Leatrix Plus. "Minimap button" under Options removes it.
- People and Shared runs show someone, or your latest run, as soon as you open the tab. Empty tabs say what will appear there.
- A long name is now cut before the icons beside it, so you always see someone's tags. Point at a cut name to read all of it.
- When someone whispers you from another zone, the journal no longer says you last saw them where you were standing. It says "last heard from" instead.
- PvP counts are now sentences, such as "you killed them 2 times, they killed you 3 times". In lists, "Killed by" is now "Killed you".
- The journal icon before names in chat now also shows in ElvUI's chat, and no longer hides the level that Chattynator puts before a name.
- When you come back to a tab, its lists are where you left them. This was only so for some of them.
- In a list of runs, a group goes by the people in it: "Group with Anna, Roland".
- After a battleground, only people you had never met before are called "new".
- Your note on a profile shows two lines, and a gold "Read all" button when there is more. The box that warns you about someone in your group shows more of your note, and their labels.
- Opening a profile, or typing `/pj Name`, clears a search or filter that was hiding the person in the list.
- Search finds capital letters with accents and in Cyrillic when you type them small, and no longer finds the hidden code of item links.
- `/pj help` lists the commands, and a new journal says in chat how to open it.
- Fixed: a battleground could be saved with enemies on your team, or as a draw or a loss, when the game had not said who was on which side or who won.
- Fixed: a group that stays together was told only once how many players it had met before, not again in the next battleground.
- Fixed: "[Show them]" in chat, for people you met before, showed nobody once you had left the raid or battleground.
- Fixed: people in your group could be "last seen" where you were while they were somewhere else, and long quiet groups did not count as seeing them.
- Fixed: mail from someone whose profile you deleted brought the profile back while it was still in your mailbox.
- Fixed: a whisper with a Battle.net friend who was playing another version of WoW gave their character there a profile in your journal. It could also tag a player here with the same name as a friend.
- Fixed: "need tanks" counted as a thank-you.
- Fixed: renaming a label to nothing deleted it.
- New under Options, off by default: a debug panel for finding bugs in Player Journal. It shows what `/pj status` says, a log of recent events and errors, and a report to copy. The report leaves out chat and the names of people in your journal, but read it before you share it: the text of an error can still hold a name.
- Other addons can now read the people in your journal and add a tab to its window.
- For those addons, the journal counts how often you met someone: everything until you were apart for half an hour is one meeting. Past meetings are counted once from what is saved.

## 0.9.3

- Opening the messages of a shared run, someone's history and the Stats tab is faster in a large journal.
- Fixed: the text of a mail could be saved with another mail from the same person when one subject began with the other.
- Fixed: after you deleted a profile, people in your group could get a "Crossed paths" entry.
- Fixed: a deleted profile stayed in "Who was there" until you opened the run again, and clicking a mark there gave an error.
- Fixed: when a name was given up and taken by someone else, a mail or duel could be saved with the earlier character.
- The code was reorganized. The journal looks the same and keeps everything it has saved.

## 0.9.2

- New Guilds tab: every guild you met someone from, with search, sorting and a filter for one side. A guild's page now has the members you know, next to its PvP record and history.
- Clicking a guild's name anywhere opens it there, so the People list stays as you left it.
- Options is now the gear in the title bar, and every tab uses the freed row.
- A battleground or arena match against someone no longer counts as "Together" in the hover info. It now says "Against you".
- The journal window now shows its version number, small and gray, at the right end of the title bar.

## 0.8.6

- New look for the hover info: a centered title and thin gold lines instead of the box, with room above and below so it no longer touches what other addons add.
- Pointing at a name in chat now also works with the Chattynator addon.
- Right-click a player's frame (target, focus, party, raid, enemy) and choose "Open in Player Journal" for their profile.
- Trades now say what was enchanted, on whose item and by whom.

## 0.8.2

- Point at a player's name in chat to see your history with them, in the same box as when you hover over the player.
- Right-click a name in chat to open that person's profile.
- A small journal icon stands before the names of people you have a history with. Options can turn it off.
- When someone whispers you or joins your group, the line about your history now also covers people you only fought.

## 0.8.1

- The hover info now has a Player Journal heading and a thin gold box around it, so you can tell it from what other addons add.
- When you first met someone and when you last saw them are now on one line, and the empty line above is gone.

## 0.8.0

- Guild pages. Click a guild's name to see everyone you met from it, your PvP record against them and everything that happened with them.
- New Stats tab: who you ran and talked with most, new people each week, your busiest places, guilds, opponents and milestones. It shows all your characters or only the one you are playing.

## 0.7.0

- New Ganker label. It appears by itself on enemies who kill you or a group member from 6 or more levels above.
- A key that opens your target's entry. Pick it in the game's Key Bindings, under Player Journal, or use /pj target.
- Your own labels, such as "good tank" or "crafter", with a filter in the People list.
- A line in chat when someone you met before joins your group or whispers you.
- After a dungeon, raid or battleground, a small box offers a page of everyone who was there, where you can tag, label and note them all at once. It works for past runs too.

## 0.6.0

- Hover over a player to see their tag, your note and your history together in the game's tooltip.
- A warning when someone you marked is in your group.
- New Avoid tag, for people on your own side you don't want to group with again.

## 0.5.1

- New logo, as the addon icon and in the corner of the window.

## 0.5.0

- New look: faction banner, class icons, guild in gold and place headings.
- Friend, Kill on Sight and favorite marks, with filters for the People list. Kill on Sight can come from the Spy addon.
- Newest or oldest messages first.
- Larger notes with several lines.

## 0.4.0

- PvP history: who you killed, who your group killed, who killed you and who attacked you.

## 0.3.0

- Loot history for your group.

## 0.2.0

- Sorting for the People list.

## 0.1.0

- First version.
