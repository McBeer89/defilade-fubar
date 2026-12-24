# FUBAR, a skirmish bot for Defilade

FUBAR is a fan-made AI general for [Defilade](https://store.steampowered.com/app/5246700), built to be a real challenge for players. You pick it in the skirmish menu like any of the game's own bots.

Version 0.1.6, for Defilade v0.1.261 on Windows. Offline skirmish only.

## Install

Defilade needs to be closed for this.

1. Download [FUBAR.zip](https://github.com/McBeer89/defilade-fubar/releases/latest/download/FUBAR.zip) and unzip it.
2. Double-click `FUBAR.cmd`, type `1` and press Enter.
3. In the game, go to **SKIRMISH RTS > Seats** and click a seat's bot until it says **FUBAR**.

To update, download the new version and repeat the steps above.

Windows may show a warning because the download isn't signed: choose **More info > Run anyway**. `FUBAR.cmd` is plain text, so you can open it in Notepad and see what it does.

If you use the Defilade Script Extender, `FUBAR.cmd` installs FUBAR as one of its mods, next to the ones you already have. If you add the extender later, run `FUBAR.cmd` again and type `1`.

## Uninstall

With the game closed, run `FUBAR.cmd`, type `2` and press Enter. Matches you saved with FUBAR in them may not continue properly after that.

## After a game update

A game update can switch FUBAR off. To switch it back on, run `FUBAR.cmd` again and type `1`. If you use the script extender, reinstall that first.

If FUBAR is missing from the menu after an update, or a match goes wrong, uninstall it and check here for a new version.

## Mod compatibility

FUBAR works alongside **Foot Soldier**, the mod that lets you fight in first person as one of your own soldiers. Use its mod loader edition, which runs on the Defilade Script Extender. With both installed, there is nothing to set up.

- **Start the match from the game's own menu**, under **SINGLE PLAYER > SKIRMISH RTS**. Skirmishes started from Foot Soldier's menu always use 100% **Supply**, whatever you set.
- **While you are a soldier**, FUBAR leads your side: it commands your squads, builds and buys, whichever bots you picked for the match. It stays in charge while you use Foot Soldier's free camera.
- **When you go back to commanding**, everything is yours again.

If the markers over towns and bases get in your way in first person, the small mod [Marker Toggle](https://github.com/McBeer89/defilade-marker-toggle) hides them with one key.

For more of a challenge, set **Supply** (next to **Seats**) to 150% or 200%, so the enemy gets more from each delivery than you do. For even more, generate maps until you get one that favors the enemy.

Foot Soldier's own game modes stay as they are. If you would rather have your squads wait for your orders, turn off Foot Soldier's AI commander.

> [!TIP]
> **Low FPS in first person?** Foot Soldier can slow down a lot when you look across a map with many trees. These settings can help:
>
> - **Woods:** set it to **FEW** in the game's **MAP GENERATOR**. Smaller maps help too.
> - **View distance:** lower it in Foot Soldier's settings. 1000 m is a good start.
> - **Performance:** try **High FPS** or **Maximum** in Foot Soldier's settings.
>
> Foot Soldier's settings are in the main menu, under **FOOT SOLDIER > SETTINGS**, so change them before you start a match.

## How it differs from the game's bots

| Bot | Plays under fog of war | Style |
|---|---|---|
| **FUBAR** | **Yes** | Builds an army first, guards what it holds, attacks in strength, and changes its plan with the match |
| ECHELON | Yes | Constant small attacks from several directions |
| DEM | No | Picks a plan and changes it, with sudden all-in pushes |
| SPEARHEAD | No | A rocket barrage, then a wide flank |
| EXPERIMENTAL | No | SPEARHEAD with less risk |
| PLAYER 1 | No | EXPERIMENTAL with a quick forward base, like a person's opening |

The bots marked "No" always know where your units are (as of v0.1.261). FUBAR only knows what its side has seen, and it pays for everything like you do.

FUBAR is based on DEM. This is what it does differently:

- **Economy:** builds up infantry first and saves for vehicles after that. Refills worn squads and merges the leftovers.
- **Air defense:** guards its headquarters, front base and helipad with missile teams, to survive an early helicopter rush. Buys anti-air vehicles only while it knows of an enemy helicopter, and spreads them over its bases.
- **Helicopters:** strikes bases with little or no anti-air, and flies around the anti-air it knows of.
- **Attacks:** gathers its men first, goes around known enemies, and calls off an attack when it is too weak. Sends its whole army when the odds are good.
- **Defense:** puts machine gun posts at its bases and front flags, sends men to a flag or base under attack, and goes to take back what it lost.
- **Tanks:** sends several rocket soldiers at once after an enemy tank, and repairs its own damaged vehicles.
- **Supply:** holds its trucks back for a while when a road has just cost it two of them.

## Goals

FUBAR should read the match, change its plan to fit, and use everything the game offers:

- hold a lead behind strong defenses, with bunkers, machine guns and traps
- press when it has the momentum
- try a raid or a feint when the front is stuck
- answer raids on its rear quickly
- learn from its losses during the match

Some of this works today. Bunkers, big raids and quick answers at the rear need the most work.

## Good to know

- **Multiplayer:** uninstall FUBAR before you play online, or turn it off in the script extender's menu (F9).
- **Changes on your PC:** FUBAR's files go to `%APPDATA%\Godot\app_userdata\Defilade\mods\fubar`. Without the script extender, the game's crash reporter (`libsentry.windows.release.x86_64.dll`) is also renamed, and a small loader takes its place. Uninstalling undoes both. Nothing is sent anywhere.
- **Crash reports are off while that loader is installed**, so the developer doesn't get reports about problems a mod caused. Before you report a bug to them, check that it also happens without FUBAR.
- **Antivirus:** some programs may flag the loader, because it is unsigned and replaces a file. Its source code is [on GitHub](https://github.com/McBeer89/defilade-fubar/tree/main/loader).

## License

[MIT](LICENSE). This is a fan project, not made or endorsed by RBGames, and it contains none of the game's files.
