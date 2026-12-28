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

## License

[MIT](LICENSE)
