<img src="art/player-journal-logo.png" width="160" alt="Player Journal logo">

# Player Journal

A World of Warcraft: Forever addon that remembers the players you meet: when and where, and the dungeons, battlegrounds and groups you shared. It can also save what they said, if you turn that on.

## Download

**[Download the newest version (PlayerJournal.zip)](https://github.com/kwizzt/PlayerJournal/releases/latest/download/PlayerJournal.zip)**

1. Unzip it. You get a folder named `PlayerJournal`.
2. Move that folder into `World of Warcraft/_forever_/Interface/AddOns`. To update, replace the old folder.
3. Restart the game and type `/pj`.

Your journal is saved outside this folder, so updating keeps it. What changed is in the [changelog](CHANGELOG.md), and older versions are on the [releases page](https://github.com/kwizzt/PlayerJournal/releases).

## Guide

[README.txt](README.txt) explains the commands, what is saved and the format of the saved data. It ships with the addon.

## Code

The files load in the order of `PlayerJournal.toc`. They share one table, `ns`.

| Files | What they do |
| --- | --- |
| `Core` | Events, guards for values the game hides, names, small helpers |
| `Store`, `Runs` | The saved data: players, places and entries, and the runs you shared |
| `Players`, `Capture`, `Trade`, `Mail`, `Instances`, `PvP`, `CatchUp` | Turn what happens in the game into saved data |
| `Tags`, `Search` | Marks and labels, and finding entries and people |
| `Look`, `Text`, `Controls`, `Lists`, `Card` | Building blocks of the window |
| `People`, `SearchPage`, `RunsPage`, `Guild`, `Stats` | One tab each. `OwnGuild` is the member list of your own guild, read by `Roster`. `Recap` has "Who was there" and the box after a run |
| `Choice` | What is saved: the questions of a new journal (who gets a profile, and whether words are saved), and the choice under Options |
| `Backup`, `BackupPanel` | The journal as a text to copy and back, and the window for it |
| `Options`, `AskOptions`, `ThankYou` | The page behind the gear, with every option in its section, the parts about asking mages, and the page for your thank-you message |
| `HoverExample` | The pictures of the two hover info layouts on that page |
| `GameOptions` | The entry in the AddOns list of the game's own Options, which opens that page |
| `MinimapButton` | The button at the minimap, made with LibDBIcon when another addon brings it |
| `Window` | The window itself, its tabs, commands and keys |
| `Status`, `Debug`, `DebugPanel` | The lines of `/pj status`, the log of the debug panel, and the panel with its report. `ns.Debug(kind, text, ...)` adds a line to the log; it does nothing while the panel is turned off under Options. Never pass it a player's name or chat text. |
| `API` | What other addons can use |
| `Path` | Saves where you and your group went |
| `Journey`, `JourneyMap`, `JourneyPage` | The Journey tab: the film made from the paths, the map with its lines, and the page that plays it. The pictures are in `journey/` |
| `Alerts`, `Hello`, `Tooltip`, `Chat`, `GroupFinder` | Outside the window: group warning, hello lines for your guild, hover info, names in chat, known people in the group finder |
| `Buffs`, `Thanks` | Buffs and revives between you and strangers, and the thank-you box |
| `Ask` | Asking a mage for water and food: what you are short of, the button beside the target, and the box |

Values that come from the game can be hidden during fights, and using one raises an error. Pass them through `ns.Plain` first.

## For other addons

List Player Journal under `## Dependencies` in your TOC and use the global `PlayerJournalAPI`. Everything else, the saved data included, can change with any version.

`AddTab` must be called while your addon loads. Call the rest from `PLAYER_LOGIN` on.

| Function | What it does |
| --- | --- |
| `GetPeople()` | A list of everyone in the journal, in no particular order. It goes through the whole journal, so call it when your page opens, not every frame. |
| `GetPerson(id)` | One person, or nil once their profile is deleted. Also asks the game for details that are missing, which can be there on a later call. |
| `OpenPerson(id)` | Opens the journal on someone's profile. |
| `OpenPeople()` | Opens the People tab with everyone. |
| `AddTab(label, build, refresh, isStart)` | Adds a tab to the window. `build(page)` runs once, with an empty frame of about 912 by 557. `refresh()` runs each time the tab opens and may be left out. With `isStart` the tab stands first and the journal opens on it. |
| `VERSION` | 1. Goes up when functions or fields are added. |

A person is a new table each time, so changing it changes nothing in the journal:

| Field | Value |
| --- | --- |
| `id`, `name`, `guid` | `id` stays the same for as long as the profile exists. `guid` can be missing. |
| `class`, `raceKey` | The game's own names, such as `MAGE` and `NightElf`, the same in every language. |
| `race` | The race in the player's language. |
| `gender` | `"male"` or `"female"` |
| `faction`, `guild`, `level` | `faction` is `"Alliance"` or `"Horde"`. |
| `tag` | `"friend"`, `"avoid"`, `"kos"` or nil |
| `favorite`, `ganker` | true or false |
| `labels` | A list of the labels, sorted by name |
| `timesMet` | How often you met, in the world or on the same side of a group, dungeon or battleground. Everything until you were apart for half an hour is one meeting. 0 for someone you only heard from. |
| `firstMet`, `lastSeen` | Unix times |

Class, race, `raceKey`, gender, faction, guild and level are nil while not known.

## Test

```
pip install lupa
python tests/run.py   # checks, in a simulated game
python tests/b.py     # speed
python tests/backupbench.py  # size and speed of a backup, with real compression
python tests/drawjourney.py OUT MAP.jpg  # pictures of the Journey tab, with any picture as the map
```

GitHub runs the checks on every push.

## Publish a version

Change the version in `PlayerJournal.toc`, `Core.lua` and `README.txt`, add what is new to `CHANGELOG.md`, and push to `main`. Players see the changelog on CurseForge.

When the checks pass, GitHub tags the version, builds the zip, attaches it to a GitHub release and sends it to CurseForge. Pushes that keep the version are not published.

Only published versions get a number. Builds to try before that are named after the next one, such as `0.10.0-test1`, and share its section in `CHANGELOG.md`. `bash tests/version.sh --test` checks them. They are never published: the tag job stops at that name.

`## X-Release-Type` in `PlayerJournal.toc` is `beta` or `release`. Changing it from `beta` to `release` publishes the same version again as a full release.

CurseForge needs a one-time setup: save a [CurseForge API token](https://authors.curseforge.com/#/settings/api-tokens) in this repo under Settings > Secrets and variables > Actions, named `CF_API_KEY`.

Until it is there, a new version only makes the GitHub release.

### Send a test build to CurseForge as an Alpha

A test build is named after the next version, such as `0.10.0-test2`. It never goes out by itself: merging or tagging one publishes nothing.

To send one, open [Actions > Alpha](https://github.com/kwizzt/PlayerJournal/actions/workflows/alpha.yml), choose "Run workflow" on `main`, and give the version and the branch or commit that has it. With "Upload to CurseForge" off it is a dry run: it tests and packages the build, shows the release type, and sends nothing.

An Alpha gets no tag and no GitHub release, so the download link above stays on the newest published version.

## License

[MIT](LICENSE)
