# Backloggd for Steam

A [Millennium](https://steambrew.app/) plugin that shows [Backloggd](https://backloggd.com/) play times on game pages in Steam.

![Elden Ring's library page in Steam, with 95h to finish, 150h average and 124h to master in the corner of the header](docs/img/library.png)

Open a game in your library or on the store and the box fills in with three numbers from Backloggd: time to finish, average, and time to master. A `--` means Backloggd has no time for that one.

"View Details" opens the game on Backloggd. If the plugin can't find a game with the same title, the link searches Backloggd for it instead. When several games share a name, it goes by the release year, so Hades gives you the 2020 game and not the 1995 one.

![Elden Ring's store page in Steam, with the Backloggd times in a small box at the top right](docs/img/store.png)

## Install

1. Install [Millennium](https://steambrew.app/).
2. Download this repo (Code > Download ZIP) and extract it. Rename the folder to `backloggd-for-millennium`.
3. Move the folder into `C:\Program Files (x86)\Steam\millennium\plugins`.
4. Restart Steam, turn on "Backloggd for Steam" in Millennium's plugin settings, and restart again if it asks.

Turn off HLTB for Steam if you have it. Both plugins put their box in the same spot.

I've only tested it on Windows, in the normal desktop view.

## What it sends and saves

It asks Steam's store for the game's name and release year (or SteamHunters, if Steam has no answer), then looks that name up on Backloggd's public pages. It doesn't use a Backloggd account and never changes anything on the site.

Times are saved in `backloggd_cache.json` in Steam's `millennium` folder and refreshed when they are over 12 hours old. You can clear them in the plugin's settings.

Backloggd has no public API, so a redesign of the site can break the plugin until it's updated.

## Credits

This is a fork of [HLTB for Steam](https://github.com/jcdoll/hltb-millennium-plugin) by Joey Doll, with the data source swapped. It isn't affiliated with Backloggd or Valve.

[MIT license](LICENSE)
