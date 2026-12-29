<img src="art/player-journal-logo.png" width="160" alt="Player Journal logo">

# Player Journal

A World of Warcraft: Forever addon that remembers the players you meet: what they said, where, and the dungeons, battlegrounds and groups you shared.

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
| `People`, `SearchPage`, `RunsPage`, `Guild`, `Stats` | One tab each. `Recap` has "Who was there" and the box after a run |
| `Window` | The window itself, its options, commands and keys |
| `Alerts`, `Chat` | Outside the window: hover info, group warning, names in chat |

Values that come from the game can be hidden during fights, and using one raises an error. Pass them through `ns.Plain` first.

## Test

```
pip install lupa
python tests/run.py   # checks, in a simulated game
python tests/b.py     # speed
```

GitHub runs the checks on every push.

## Publish a version

Change the version in `PlayerJournal.toc`, `Core.lua` and `README.txt`, add what is new to `CHANGELOG.md`, and push to `main`. Players see the changelog on CurseForge.

When the checks pass, GitHub tags the version, builds the zip, attaches it to a GitHub release and sends it to CurseForge. Pushes that keep the version are not published.

`## X-Release-Type` in `PlayerJournal.toc` is `beta` or `release`. Changing it from `beta` to `release` publishes the same version again as a full release.

CurseForge needs a one-time setup: save a [CurseForge API token](https://authors.curseforge.com/#/settings/api-tokens) in this repo under Settings > Secrets and variables > Actions, named `CF_API_KEY`.

Until it is there, a new version only makes the GitHub release.

### Send a test build to CurseForge as an Alpha

A test build is named after the next version, such as `0.10.0-test2`. It never goes out by itself: merging or tagging one publishes nothing.

To send one, open [Actions > Alpha](https://github.com/kwizzt/PlayerJournal/actions/workflows/alpha.yml), choose "Run workflow" on `main`, and give the version and the branch or commit that has it. With "Upload to CurseForge" off it is a dry run: it tests and packages the build, shows the release type, and sends nothing.

An Alpha gets no tag and no GitHub release, so the download link above stays on the newest published version.

## License

[MIT](LICENSE)
