# FUBAR, a skirmish bot for Defilade

FUBAR is a fan-made general for [Defilade](https://store.steampowered.com/app/5246700), built to be a real challenge for people. You pick him in the skirmish menu, next to the game's own bots. Those stay as they are.

**Version 0.1.0**, made for Defilade v0.1.261 on Windows. He is early work and changes often. In bot matches he won his last two 1v1s against ECHELON. Against people he still loses, so [your matches](#help-make-him-better) are what he needs most.

## Install

1. Download [FUBAR.zip](https://github.com/McBeer89/defilade-fubar/releases/latest/download/FUBAR.zip) and unzip it.
2. Close Defilade.
3. Double-click `FUBAR.cmd`, type `1` and press Enter. It finds the game through Steam.
4. In the game, go to **SKIRMISH RTS > Seats** and click a seat's bot until it says **FUBAR**. He comes right after DEM.

- **You have the Defilade Script Extender?** The steps are the same. `FUBAR.cmd` sees it and installs him as one of its mods, so your other mods keep working. If you add the extender after FUBAR, run `FUBAR.cmd` and type `1` once more. This is new, and so far only tested with a stand-in for the extender: if it doesn't work for you, please [open an issue](https://github.com/McBeer89/defilade-fubar/issues). By hand works too: copy the folder `fubar` inside the unzipped folder, the one next to `FUBAR.cmd`, into the folder `mods` beside the game.
- **Windows may warn you**, because the download isn't signed. Choose **More info > Run anyway**. `FUBAR.cmd` is plain text, so you can open it in Notepad first and read what it does.
- **In a 2v2 or 3v3, put a bot in every seat but your own.** With more seats open, he can't tell whether another person will join, so DEM plays in his place.
- **To update him**, download the new version and do the same again.

## Uninstall

Close Defilade, double-click `FUBAR.cmd`, type `2` and press Enter. FUBAR's files are deleted. Without the script extender, the game also gets its own file back.

If you saved a match with FUBAR in it, finish it first. Without him it may not go on properly.

## After a game update

An update can put the game's own file back, and that switches FUBAR off. It does the same to the script extender.

1. If you use the script extender, install that again first.
2. Run `FUBAR.cmd` again. It tells you whether he is still installed. Type `1` to switch him back on.
3. If he isn't in the menu, or a match goes wrong, the update changed something he relies on. Uninstall him and look here for a new version.

## How he differs from the game's bots

| Bot | Plays under fog of war | Style |
|---|---|---|
| **FUBAR** | **Yes** | Builds an army first, guards what he has, attacks in strength, and changes his plan with the match |
| ECHELON | Yes | Constant small attacks from several directions |
| DEM | No | Picks a plan and changes it, with sudden all-in pushes |
| SPEARHEAD | No | A rocket barrage, then a wide flank |
| EXPERIMENTAL | No | SPEARHEAD with less risk |
| PLAYER 1 | No | EXPERIMENTAL with a quick forward base, like a person's opening |

"No" means that the bot is told where all your units are (seen in v0.1.261). FUBAR only knows what his side has seen, and he pays for everything like you do.

He starts from DEM's way of playing. This is what he does differently:

- **Economy:** he builds up his men first and saves for vehicles after that. He refills worn squads and merges the leftovers.
- **Air defence:** missile teams guard his headquarters, front base and helipad, so that a helicopter rush doesn't end the match.
- **Helicopters:** he strikes bases with little or no anti-air, and flies around the anti-air he knows of.
- **Attacks:** he gathers his men first, goes around the enemies he knows of, and calls an attack off when he is too weak.
- **Defence:** he sends men to a flag or base that is under attack, and goes to take back what he lost.
- **Supply:** when a road has just cost him two trucks, the others wait. After a quiet minute one of them tries it again.

## Goals

FUBAR should read the match, change his plan to fit it, and use everything the game offers. He should:

- **hold a lead** behind strong defences, with bunkers, machine guns and traps;
- **press when he has the momentum**, instead of sitting on a lead he could finish;
- **try something else when the front is stuck**, such as a raid behind your lines or a feint;
- **survive the helicopter rush** on his headquarters, and answer raids on his rear quickly;
- **learn from his losses** during the match.

He does part of this today. Bunkers, big raids and quick answers at the rear need the most work.

## Good to know

- **Offline skirmishes only.** He stays out of multiplayer matches. Uninstall him before you play one, or turn him off in the script extender's menu (F9). The extender remembers that, so installing him again doesn't turn him on: do that in the same menu.
- **What changes on your PC:** his files go to `%APPDATA%\Godot\app_userdata\Defilade\mods\fubar`. He also remembers there which seats you picked for him. Without the script extender, one file in the game's folder is renamed too (`libsentry.windows.release.x86_64.dll`, the crash reporter), and a small loader takes its place. The mod sends nothing anywhere.
- **Crash reports are off with that loader**, so that the developer doesn't get reports about problems this mod caused. If something goes wrong, uninstall FUBAR and try again before you report it to the developer.
- **An antivirus may not like the loader**, because it is unsigned and takes the place of another file. Its source is [on GitHub](https://github.com/McBeer89/defilade-fubar/tree/main/loader).

## Help make him better

After a match, [open an issue](https://github.com/McBeer89/defilade-fubar/issues): who won, what he did well, and what looked stupid.

If you can, add the recording. In `%APPDATA%\Godot\app_userdata\Defilade\play_logs`, zip the newest `rec_….jsonl` and attach it. The newest `play_….log` files help too, but they contain your Windows user name.

## Build the loader yourself

It is written in Rust and has no dependencies. The source isn't in the zip, only [on GitHub](https://github.com/McBeer89/defilade-fubar/tree/main/loader). Clone the repo from there, run `cargo build --release` in its folder `loader/`, then use the `FUBAR.cmd` next to that folder.

## Licence

The code here is under the [MIT licence](LICENSE). This is a fan project, not made or endorsed by RBGames. Defilade belongs to them, and none of the game's files are in here.
