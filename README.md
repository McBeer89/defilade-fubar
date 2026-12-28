# FUBAR

An AI general for [Defilade](https://store.steampowered.com/app/5246700). Pick it in the skirmish menu like any other bot.

Version 0.2.19, for Defilade v0.1.277 on Windows. Offline skirmish only.

FUBAR plays on the game's own general GAMBIT and adds to it: rifle squads, attacks that go in as squads, dug-in flanks and rear, bases on the richest supply places and helicopter strikes on bases.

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

- **Enemy bot:** the default enemy bot in skirmish. **Last picked** keeps the whole **Seats** page.
- **Foot Soldier commander:** who leads your side while you're a soldier: FUBAR or one of the game's bots, except GAMBIT.
- **Auto commander:** with Foot Soldier, your commander leads your side from the start of a match. **Num 4** takes it back.
- **My side as spectator:** who plays your side in **WATCH THE AI PLAY**.
- **Base spots:** circles where a new base would earn you the most, with what a truck brings there a minute. **Num \*** or **Alt+J** switches them on and off.
- **Watch view:** while you watch the AI play, shows what every squad and vehicle of both sides can see, a yellow ring on whoever an enemy sees, both sides' attack plans, a sign over every unit and a match clock. **Num /** or **Alt+I** switches it on and off.

## Uninstall

Close the game, run `FUBAR.cmd`, type `2` and press Enter. Saved matches with FUBAR may not continue properly afterwards.

## After a game update

An update can switch FUBAR off. Install it again. If you use the script extender, reinstall that first.

FUBAR needs the game's GAMBIT. If an update takes GAMBIT away, another of the game's bots plays instead, and the game's log says so.

If FUBAR is still missing or a match goes wrong, uninstall it and check here for a new version.

## Mod compatibility

FUBAR works with **Foot Soldier**, the first-person mod (mod loader edition). Tested with Foot Soldier 0.29.8.1 and the Defilade Script Extender 1.3.2.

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
| **FUBAR** | **Yes** | GAMBIT, with rifle squads, attacks by squad, dug-in flanks and rear, and helicopter strikes on bases |
| GAMBIT | Yes | Raids weak bases, mines supply roads, gathers out of sight |
| ECHELON | Yes | Constant small attacks from several directions |
| DEM | No | Switches plans, sudden all-in pushes |
| SPEARHEAD | No | A rocket barrage, then a wide flank |
| EXPERIMENTAL | No | SPEARHEAD with less risk |
| PLAYER 1 | No | EXPERIMENTAL with a quick forward base |

"No" means the bot always knows where your units are (as of v0.1.277). FUBAR knows only what its side has seen, and pays for everything like you do.

## What it does

Like GAMBIT, it gathers its attacks out of sight, raids weak bases, mines supply roads and guards its flags. It adds:

- **Army:** buys rifle squads beside GAMBIT's support squads and weapon teams.
- **Attacks:** at a flag or base that is held, its soldiers gather and go in as squads. Gunners and marksmen fire from a distance. Rocket and missile teams stay out. If it's too weak, it waits.
- **Houses:** where a house is near, those gunners and marksmen fire from its roof or windows.
- **Bases:** keeps soldiers inside a base's walls and takes lost bases back.
- **New bases:** a guard sets out with its digger.
- **Rich supply places:** in some places a truck brings up to two and a half times as much. FUBAR tries to build on the one in the middle of the map and on the one near its headquarters.
- **Flanks:** digs a machine gun post at each end of its line of flags, facing outward.
- **Flank guard:** a rocket team, mines and tank traps there too, and an outpost with two gunners where a forward base is near.
- **Rear:** digs two machine guns, a trench, a bunker and a pit for its missile soldier behind its headquarters, facing the road its trucks come in on.
- **Helicopters:** strikes bases with no known missile team, those that earn the enemy the most first. Leaves headquarters alone. Flies around known anti-air, on the way home too. Builds its helipads at rear bases.
- **Ahead:** when it's clearly ahead, its main attack sets out sooner.

## Good to know

- **Harder matches:** set **Supply** to 150% or 200%, so the enemy gets more from each delivery, or generate a map that favors the enemy.
- **Team matches:** FUBAR plays them if you're the only human player.
- **Matches saved with 0.1.36 or older:** DEM takes FUBAR's seat in them.
- **Multiplayer:** before you play online, uninstall FUBAR or turn it off in the script extender's menu (F9).
- **Changes on your PC:** FUBAR's files go to `%APPDATA%\Godot\app_userdata\Defilade\mods\fubar`. Without the script extender, a small loader also replaces the game's crash reporter (`libsentry.windows.release.x86_64.dll`), which is renamed. Uninstalling undoes both.
- **Crash reports:** with that loader, reports aren't sent. Before you report a bug to the developer, check that it also happens without FUBAR.
- **Antivirus:** some programs may flag the loader, because it's unsigned and replaces a file. [Source code](https://github.com/McBeer89/defilade-fubar/tree/main/loader).

## License

[MIT](https://github.com/McBeer89/defilade-fubar/blob/main/LICENSE). A fan project, not made or endorsed by RBGames. Contains no game files.
