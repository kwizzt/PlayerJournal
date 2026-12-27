<img src="art/player-journal-logo.png" width="160" alt="Player Journal logo">

# Player Journal

A World of Warcraft: Forever addon that remembers the players you meet: what they said, where, and the dungeons, battlegrounds and groups you shared.

[README.txt](README.txt) explains the commands, what is saved and the format of the saved data. It ships with the addon.

## Install

Put the addon files in a folder named `PlayerJournal` inside `_forever_/Interface/AddOns`, restart the game and type `/pj`.

## Test

```
pip install lupa
python tests/run.py   # checks, in a simulated game
python tests/b.py     # speed
```

GitHub runs the checks on every push.

## Publish a version

1. Change the version in `PlayerJournal.toc`, `Core.lua` and `README.txt`, add what is new to `CHANGELOG.md`, and commit. Players see the changelog on CurseForge.
2. Tag that commit with the same version and push the tag:

```
git tag v0.5.1
git push origin v0.5.1
```

GitHub then runs the checks, builds the zip, attaches it to a GitHub release and sends it to CurseForge.

To publish a beta, add `-beta` to the tag, such as `v0.6.0-beta`. The version in the files stays `0.6.0`.

CurseForge needs a one-time setup: save a [CurseForge API token](https://authors.curseforge.com/#/settings/api-tokens) in this repo under Settings > Secrets and variables > Actions, named `CF_API_KEY`.

Until it is there, a version tag only makes the GitHub release.

## License

[MIT](LICENSE)
