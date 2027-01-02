# Player Journal

## 0.12.3

- Fixed: "Say thanks" could send the game's own /thank, or your message for everyone else, instead of the message you wrote. This happened in three cases:
  - A line under "Different messages by class, race or gender" was left on any class, any race and any gender. Such a line is now for everyone, unless a more specific line fits.
  - You changed your message while the "Say thanks" box was already open. The box now changes with it.
  - The game told the journal someone's class, race or gender only after the box had opened. The box now switches to the line that fits them.

## 0.12.2

- New: a "Test" button beside each message you can write yourself. Press it and the finished message appears in your own chat, with a name filled in. Nobody else sees it.
- You find it beside the whisper to a mage (Options, Mages) and beside your thank-you messages (Options, Alerts, "Your message").

## 0.12.1

- You now ask mages for water and food in stacks: "2 stacks of water and 1 stack of food" instead of "40 water and 20 food". Set how many under Options, Mages. Amounts you had set are changed to stacks, so 40 becomes 2, and a part of a stack counts as a whole one.
- If you wrote your own whisper, look at the example on that page to see whether your words still fit.

## 0.12.0

### Options page

- Options now has six sections, listed on the left: Profiles, Saving, Display, Alerts, Mages and Journal. Pick one to see its options in larger text. Your settings stay as they were.
- Mages has everything about asking a mage for water and food: the button beside a mage you target, water only, food only or both, how much you want to have, and what you whisper. It replaces the separate page for the amounts and words.
- Display shows an example of each hover info layout, Roomy and Compact.
- "Back up or import" moved to Journal.

## 0.11.0

### Water and food from mages

- The journal now counts the water and food mages give you in trades, including trades it already saved. A mage's profile and the hover info show both numbers. You can sort the People list by "Water and food".
- Target a mage while you are short of water or food, and a button appears beside the target. Point at it to read the whisper, and click to send it. Where the game does not let addons send chat, such as in battlegrounds, the click writes the whisper in your chat box and you press Enter. The button is hidden during a fight, and for five minutes after you asked that mage.
- Right-click the button to choose water only, food only or both, or drag it to move it. "Amounts and words..." in its right-click menu opens a page where you can change how much you ask for and what you whisper. Switch, on that page: "A button beside a mage you target".
- You can also right-click a mage and choose to ask them, type `/pj water`, or set a key in Key Bindings. Each opens a small box with the whisper. With no mage targeted, the command and the key pick one from your group. "Change" in the box opens the page with the amounts and the switch.
- After a mage gives you water or food, the "Say thanks" box offers to thank them. Switch: "Offer to say thanks".

### Last seen, first met and the hover info

- A profile now shows when you last saw someone and when you first met them on two cards, with the place if the journal knows it. Point at a card for the exact date and time.
- The hover info shows the same two on a line each, and has more space between its parts. To keep the lines close together, choose "Compact" in Options, beside "Your history when you point at someone".

### Options page

- Fixed: a description could run over the bottom edge of its box. Now the boxes fit their text at any window size.

## 0.10.0

- If you already have a journal, your saved data and your choices stay as they were. Most new features are on from the start. Where one has a switch under Options, its line below names it.

### Minimap button and Options page

- New minimap button: click it to open or close the journal, right-click it for the options, drag it to move it. An addon that tidies up minimap buttons, such as Leatrix Plus, may hide it until you tell it to keep Player Journal. Switch: "Minimap button".
- Options now has its own page, with a line on what each option does. Open it with the gear in the title bar, or from the game's own Options, under AddOns.

### What the journal saves

- A new journal asks whether to save what people say: whispers, chat, emotes and mail. This is off until you turn it on. Without it you still see who you met, when and where, and what you did together. A journal you already have keeps saving messages until you turn off "What people say". Turning it off deletes nothing.
- A new journal also asks who to remember: the people you play with, or everyone you meet. You can change this under Options, where strangers who talk near you now have their own switch.
- Strangers who buff or revive you, or whom you buff, now get a profile, also in a journal you already have. To leave them out, turn off both "Buffs and revives" and "Offer to say thanks".
- Where you go in the open world is now saved, and where the people in your party or raid go. Paths stay on your computer, and a companion's path goes when you delete their profile. Switch: "Where you go".
- Your level-ups and your deaths to monsters are now saved. Find them on the Search tab.
- The journal now saves whether someone's character is male or female, when the game shows it. This also fills in for people you already have, when you see or hear from them again or open their profile.

### Journey tab: your travels on the map

- The new Journey tab plays back where you went: you are a gold dot with a golden line behind it, and your companions have lines in the colors of their classes. In a raid, only people you marked as friend or favorite, or were together with three times, have a line; the others are dots. Signs show where you met someone, reached a level, died, killed another player or entered a dungeon, and how you traveled. A thin dashed line means the game did not say where a companion was for up to three minutes, so they may have gone another way. The map starts empty, because paths are saved from this version on.
- Point at a sign or a companion to see who or what it was. Click a companion or someone you met to open their profile, or a dungeon to open the run. You can drag the slider to any moment, and drag and zoom the map.
- With the addon OpenMap and the game in English, every zone is sharp when you zoom in.

### Buffs, revives and thank-yous

- When someone outside your group gives you a long buff or revives you, a small box offers a "Say thanks" button that uses the game's thank emote. Switch: "Offer to say thanks".
- "Your message" beside that switch lets you write your own thank-you, sent as a whisper, say or emote. You can set different messages by class, race or gender. The box shows the message before you click.
- When you buff someone outside your group, the journal notes whether a buff, an emote or a thank-you came back within two minutes. Their profile, the hover info and the Stats tab show the counts. What the journal can't know isn't counted. Switch: "Buffs and revives".
- You can filter messages by "Buffs and revives", and sort the People list by who buffed or revived you most or whom you buffed most.

### Your guild and the group finder

- Your own guild now has a page at the top of the Guilds tab. It lists every member the game shows you: how often you were together, when you last saw them and when they were last online. The list is not saved, and being on it does not give anyone a profile.
- A line in chat says how you know someone who joins your guild, and what you did together when a guild member you marked as friend or favorite logs in. Each person gets at most one a day. Switch: "Hello lines for your guild".
- The group finder shows a journal icon before groups with someone you know, and a warning sign if you tagged them Avoid or Kill on Sight. Point at the listing for your history with them. Switch: "People you know in the group finder".

### Back up or import your journal

- "Back up or import" under Options, or `/pj backup`, copies your whole journal as text, or adds a backup to a journal. An import deletes and replaces nothing, and you can undo it for a week. Undoing it also takes back what was saved since.
- The text is not encrypted: whoever has it can read your notes and saved messages. Your friends' BattleTags are not in it.

### Names, lists and search

- The hover info now also shows in Total RP 3's tooltip, and the journal icon before names also in ElvUI's chat. The icon no longer hides the level that Chattynator puts before a name.
- When someone whispers you from another zone, the journal says "last heard from", no longer that you last saw them where you were standing.
- PvP counts are now sentences, such as "you killed them 2 times, they killed you 3 times". In lists, "Killed by" is now "Killed you".
- People and Shared runs show someone, or your latest run, as soon as you open the tab. Lists stay where you left them when you come back.
- A long name is now cut before the icons beside it, so you always see someone's tags. Point at it to read all of it.
- A profile shows two lines of your note, and a "Read all" button when there is more. The warning about someone in your group shows more of your note, and their labels.
- In a list of runs, a group goes by the people in it: "Group with Anna, Roland".
- After a battleground, only people you had never met before are called "new".
- Opening a profile, or typing `/pj Name`, clears a search or filter that was hiding the person.
- Search finds capital letters with accents and in Cyrillic when you type them small, and no longer finds the hidden code of item links.
- `/pj help` lists the commands.

### Fixed in this version

- Fixed: a battleground could be saved with enemies on your team, or as a draw or a loss, when the game had not said who was on which side or who won.
- Fixed: a whisper with a Battle.net friend who was playing another version of WoW gave their character there a profile. It could also tag a player here with the same name as a friend.
- Fixed: mail still in your mailbox brought back the profile of someone you had deleted.
- Fixed: people in your group could be "last seen" where you were while they were somewhere else, and long quiet groups did not count as seeing them.
- Fixed: a group that stays together was told only once how many players it had met before, not again in the next battleground.
- Fixed: "[Show them]" in chat showed nobody once you had left the raid or battleground.
- Fixed: renaming a label to nothing deleted it.

### Debug panel and other addons

- New, off by default: a "Debug panel" under Options for finding bugs in Player Journal. Its report leaves out chat and the names of people in your journal, but read it before you share it: the text of an error can still hold a name.
- Other addons can now read the people in your journal, including your tags and labels and how often you met them, and add a tab to its window.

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
