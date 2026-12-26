# FUBAR

An AI general for [Defilade](https://store.steampowered.com/app/5246700). Pick it in the skirmish menu like any other bot.

Version 0.1.36, for Defilade v0.1.275 on Windows. Offline skirmish only.

## Install

Close Defilade first.

1. Download [FUBAR.zip](https://github.com/McBeer89/defilade-fubar/releases/latest/download/FUBAR.zip) and unzip it.
2. Double-click `FUBAR.cmd`, type `1` and press Enter.
3. In the game, go to **SINGLE PLAYER > SKIRMISH RTS**, choose a map and open **Seats**. Click a seat's bot until it says **FUBAR**.

To update, repeat steps 1 and 2 with the new version.

If Windows warns about an unsigned download, choose **More info > Run anyway**. You can read `FUBAR.cmd` in Notepad.

FUBAR doesn't need the Defilade Script Extender. With it, `FUBAR.cmd` installs FUBAR as one of its mods, and you get FUBAR's settings. If you add the extender later, install FUBAR again.

To add it to the extender by hand, unzip [FUBAR-DefiladeSE.zip](https://github.com/McBeer89/defilade-fubar/releases/latest/download/FUBAR-DefiladeSE.zip) into the `mods` folder in the game's folder. To uninstall it, delete `mods\fubar`. [Nexus Mods](https://www.nexusmods.com/defilade/mods/247) has the same file.

## Settings

Only with the Defilade Script Extender: press **F9** and click **FUBAR**.

- **Enemy bot:** the default enemy bot in skirmish. **Last picked** keeps your last choice.
- **Foot Soldier commander:** who leads your side while you're a soldier: FUBAR or one of the game's bots, except GAMBIT.
- **My side as spectator:** who plays your side in **WATCH THE AI PLAY**.

## Uninstall

Close the game, run `FUBAR.cmd`, type `2` and press Enter. Saved matches with FUBAR may not continue properly afterwards.

## After a game update

An update can switch FUBAR off. Install it again. If you use the script extender, reinstall that first.

If FUBAR is still missing or a match goes wrong, uninstall it and check here for a new version.

## Mod compatibility

FUBAR works with **Foot Soldier**, the first-person mod (mod loader edition).

- **Start the match from the game's own menu.** Foot Soldier's menu always uses 100% **Supply**.
- **While you're a soldier** or use the free camera, FUBAR leads your side. You can choose another bot in the settings.
- **When you command again**, everything is yours.
- **For no AI leader**, turn off Foot Soldier's AI commander.
- **Foot Soldier's own game modes:** FUBAR doesn't play them.

[Marker Toggle](https://github.com/McBeer89/defilade-marker-toggle) hides the markers over towns and bases with one key.

> [!TIP]
> **Low FPS in first person?** Maps with many trees slow Foot Soldier down. Before a match:
>
> - In **MAP GENERATOR**, set **Woods** to **FEW**. Smaller maps help too.
> - In **FOOT SOLDIER > SETTINGS**, lower **View distance** (try 1000 m) and set **Performance** to **High FPS** or **Maximum**.

## FUBAR and the game's bots

| Bot | Fog of war | Style |
|---|---|---|
| **FUBAR** | **Yes** | Opens flags early, guards what it holds, attacks in strength, changes its plan with the match |
| GAMBIT | Yes | Raids weak bases, mines supply roads, gathers out of sight |
| ECHELON | Yes | Constant small attacks from several directions |
| DEM | No | Switches plans, sudden all-in pushes |
| SPEARHEAD | No | A rocket barrage, then a wide flank |
| EXPERIMENTAL | No | SPEARHEAD with less risk |
| PLAYER 1 | No | EXPERIMENTAL with a quick forward base |

"No" means the bot always knows where your units are (as of v0.1.275). FUBAR knows only what its side has seen, and pays for everything like you do.

## What it does

- **Opening:** sends pairs of soldiers to open flags.
- **Economy:** infantry first, then vehicles. Refills worn squads and merges leftovers.
- **Air defense:** keeps missile teams at its headquarters, front base and helipad. Buys anti-air vehicles only against helicopters it knows of.
- **Helicopters:** strikes bases with no known missile team. Headquarters start with a missile soldier, so it leaves them alone. Avoids known anti-air.
- **Attacks:** gathers first, goes around known enemies, and sends the whole army when the odds are good. Calls off attacks that are too weak or stall.
- **Defense:** builds machine gun posts at bases and front flags, trenches at front bases, and bunkers when it has supply to spare. Gunners stay at their guns. Keeps squads on its front flags, helps flags and bases under attack, its ally's too, and retakes lost bases.
- **Tanks:** hunts enemy tanks with several rocket soldiers at once. Repairs its own vehicles.
- **Supply lines:** trucks drive on their own, even into an ambush. After losing two on one road, FUBAR holds the rest back and sends one ahead to test it.

## Goals

Hold a lead with strong defenses. Press when it's winning. Raid or feint when the front is stuck. Answer raids quickly. Learn from its losses.

Weakest today: defended flags and long marches.

## Good to know

- **Harder matches:** set **Supply** to 150% or 200%, so the enemy gets more from each delivery, or generate a map that favors the enemy.
- **Team matches:** FUBAR plays them if you're the only human player.
- **Multiplayer:** before you play online, uninstall FUBAR or turn it off in the script extender's menu (F9).
- **Changes on your PC:** FUBAR's files go to `%APPDATA%\Godot\app_userdata\Defilade\mods\fubar`. Without the script extender, a small loader also replaces the game's crash reporter (`libsentry.windows.release.x86_64.dll`), which is renamed. Uninstalling undoes both.
- **Crash reports:** with that loader, reports aren't sent. Before you report a bug to the developer, check that it also happens without FUBAR.
- **Antivirus:** some programs may flag the loader, because it's unsigned and replaces a file. [Source code](https://github.com/McBeer89/defilade-fubar/tree/main/loader).

## License

[MIT](LICENSE). A fan project, not made or endorsed by RBGames. Contains no game files.
