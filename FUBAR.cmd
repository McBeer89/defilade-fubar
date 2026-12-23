<# : FUBAR for Defilade. Double-click this file, then type 1 to install or 2 to uninstall.
@echo off
rem This first part only starts Windows PowerShell with the rest of this file.
rem Without the menu: FUBAR.cmd install   or   FUBAR.cmd uninstall
rem If it can't find the game, add the game's folder: FUBAR.cmd install "D:\Games\Defilade"
setlocal
title FUBAR for Defilade
set "FUBAR_SCRIPT=%~f0"
set "FUBAR_ACTION=%~1"
set "FUBAR_GAME=%~2"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create([IO.File]::ReadAllText($env:FUBAR_SCRIPT)))"
set "FUBAR_RESULT=%ERRORLEVEL%"
if "%FUBAR_ACTION%"=="" pause
exit /b %FUBAR_RESULT%
#>

# What it changes on your PC, and nothing else:
# - It puts the bot's files in %APPDATA%\Godot\app_userdata\Defilade\mods\fubar. Uninstalling
#   deletes them.
# - In the game's folder, it renames the game's crash reporter (libsentry...dll) to ...orig.dll and
#   puts the loader in its place, which starts the bot. Uninstalling puts the game's own file back.
#   With the Defilade Script Extender it leaves that folder alone: the extender starts him. Only if
#   the extender was put over the loader and still runs it, as libsentry_orig.dll, the loader goes
#   and the game's own file gets that name.
# It checks everything it needs before it changes anything, and it never deletes the only copy of
# the game's own file.

$ErrorActionPreference = 'Stop'

# The game this version of FUBAR was tested with.
$TestedVersion = 'v0.1.261'
$TestedBuild = '27568766'
$Downloads = 'https://github.com/McBeer89/defilade-fubar/releases/latest'

$SlotName = 'libsentry.windows.release.x86_64.dll'
$OrigName = 'libsentry.windows.release.x86_64.orig.dll'
# The script extender also runs the file whose place it took, if that one got this name first.
$ExtenderOrigName = 'libsentry_orig.dll'
# The bot remembers in this file which seats you picked for him.
$SeatsName = 'fubarfor_seats.json'
$VerifyHint = 'In Steam, right-click Defilade > Properties > Installed Files > Verify integrity of game files. Then run this again.'

function Get-Kind([string]$Path) {
    # What the DLL at Path is: the 'game' its own, our 'loader', some 'other' one, or 'none'.
    if (-not [IO.File]::Exists($Path)) { return 'none' }
    $text = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($Path))
    if ($text.Contains('DEFILADE-MODLOADER-SENTRY-PROXY')) { return 'loader' }
    if ($text.Contains('sentry.native.godot')) { return 'game' }
    return 'other'
}

function Test-Extender {
    # Whether the files of the Defilade Script Extender are there: beside the game or in the user folder.
    $file = 'mods\DefiladeSE\core\DefiladeSE.gd'
    return [IO.File]::Exists([IO.Path]::Combine($game, $file)) -or [IO.File]::Exists([IO.Path]::Combine($userFolder, $file))
}

function Get-SlotKind {
    # What has the loader's place: one of the kinds above, or the 'extender'.
    $kind = Get-Kind $slot
    if ($kind -eq 'other' -and (Test-Extender)) { return 'extender' }
    return $kind
}

function Get-BotFile([string]$Folder) {
    # The bot's own files in Folder.
    Get-ChildItem -LiteralPath $Folder -File |
        Where-Object { $_.Name -like 'fubarfor*.gd' -or $_.Name -in 'main.gd', 'mod.json', $SeatsName }
}

function Get-BotVersion([string]$Folder) {
    # The version written in the bot's main script in Folder, or nothing if he isn't there.
    $main = [IO.Path]::Combine($Folder, 'fubarfor.gd')
    if (-not [IO.File]::Exists($main)) { return $null }
    $found = [regex]::Match([IO.File]::ReadAllText($main), 'const VERSION := "([^"]+)"')
    if ($found.Success) { return $found.Groups[1].Value }
    return 'unknown'
}

function Find-SecondCopy {
    # Another folder from which the extender could start him, beside the game or in the user folder, or nothing.
    foreach ($mods in [IO.Path]::Combine($game, 'mods'), [IO.Path]::Combine($userFolder, 'mods')) {
        foreach ($name in (Get-ChildItem -LiteralPath $mods -Directory -ErrorAction SilentlyContinue).Name) {
            $folder = [IO.Path]::Combine($mods, $name)
            # The extender leaves out names that start with a dot.
            if ($folder -eq $scripts -or $name -like '.*') { continue }
            # Another mod's file may be missing or broken.
            try { $mod = [IO.File]::ReadAllText([IO.Path]::Combine($folder, 'mod.json')) } catch { continue }
            if ($mod -cmatch '"id"\s*:\s*"fubar"') { return $folder }
        }
    }
    return $null
}

function Get-SteamFolder {
    # Where Steam is installed, from the registry.
    $places = @(
        @('HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'InstallPath'),
        @('HKLM:\SOFTWARE\Valve\Steam', 'InstallPath'),
        @('HKCU:\Software\Valve\Steam', 'SteamPath')
    )
    foreach ($place in $places) {
        $key = Get-ItemProperty -Path $place[0] -ErrorAction SilentlyContinue
        if ($key -and $key.($place[1])) { $key.($place[1]).Replace('/', '\') }
    }
}

function Find-Game {
    # The game's folder, from Steam's own list of the drives and folders it keeps games in.
    foreach ($steam in @(Get-SteamFolder)) {
        $libraries = @($steam)
        $list = [IO.Path]::Combine($steam, 'steamapps\libraryfolders.vdf')
        if ([IO.File]::Exists($list)) {
            foreach ($entry in [regex]::Matches([IO.File]::ReadAllText($list), '"path"\s+"([^"]+)"')) {
                $libraries += $entry.Groups[1].Value.Replace('\\', '\')
            }
        }
        foreach ($library in $libraries) {
            $folder = [IO.Path]::Combine($library, 'steamapps\common\Defilade')
            if ([IO.File]::Exists([IO.Path]::Combine($folder, 'Defilade.exe'))) { return $folder }
        }
    }
    return $null
}

function Get-GameBuild([string]$Folder) {
    # The game's build number from Steam's file about it, or nothing.
    $manifest = [IO.Path]::Combine($Folder, '..\..\appmanifest_5246700.acf')
    if (-not [IO.File]::Exists($manifest)) { return $null }
    $found = [regex]::Match([IO.File]::ReadAllText($manifest), '"buildid"\s+"(\d+)"')
    if ($found.Success) { return $found.Groups[1].Value }
    return $null
}

function Get-State {
    # One line about how things stand.
    if ($secondCopy) { return "in $secondCopy, put there by hand or by a mod manager" }
    $version = Get-BotVersion $scripts
    $slotKind = Get-SlotKind
    if ($slotKind -eq 'extender') {
        if ($version) { return "installed, version $version, as a mod of the Defilade Script Extender" }
        return 'not installed. He will run as a mod of your Defilade Script Extender'
    }
    switch ("$slotKind $(Get-Kind $orig)") {
        'loader game' {
            if ($version) { return "installed, version $version" }
            return 'only half installed: his scripts are missing'
        }
        'game none' {
            if ($version) { return 'switched off: nothing starts him. Install him again to switch him back on' }
            return 'not installed'
        }
        'game game' {
            if ($version) { return 'switched off by a game update. Install him again to switch him back on' }
            return 'not installed. Type 2 to delete a leftover file from the game''s folder'
        }
        'none game' {
            if ($version) { return 'switched off: the loader is gone. An antivirus may have removed it' }
            return "not installed, but the game's own $SlotName is missing. Type 2 to put it back"
        }
        default { return "can't tell: $SlotName isn't the game's own file, or it is missing" }
    }
}

function Install-Fubar {
    # Everything it needs, checked first.
    $bot = [IO.Path]::Combine($here, 'fubar')
    $version = Get-BotVersion $bot
    if (-not $version) {
        throw 'The folder "fubar" is missing next to this script. Unzip the whole download first, then run FUBAR.cmd from the unzipped folder.'
    }
    $slotKind = Get-SlotKind
    if ($slotKind -eq 'extender') {
        Copy-Bot $bot
        Clear-OldLoader
        Write-Host "Done: FUBAR $version is installed as a mod of the Defilade Script Extender." -ForegroundColor Green
        Show-Hint
        return
    }
    $loader = @('loader\defilade_loader.dll', 'loader\target\release\defilade_loader.dll') |
        ForEach-Object { [IO.Path]::Combine($here, $_) } | Where-Object { [IO.File]::Exists($_) } | Select-Object -First 1
    if (-not $loader) {
        throw "The loader (loader\defilade_loader.dll) is missing. If an antivirus removed it, allow it there and unzip the download again. The source code comes without it: get FUBAR.zip from $Downloads"
    }
    if ((Get-Kind $loader) -ne 'loader') { throw "$loader is damaged. Unzip the download again." }

    if ($slotKind -eq 'other') {
        throw "Another mod is using $SlotName, and FUBAR needs the same place. Remove that mod first. $VerifyHint"
    }
    if ($slotKind -ne 'game' -and (Get-Kind $orig) -ne 'game') {
        throw "The game's own $SlotName is missing. $VerifyHint"
    }

    # The scripts first: without the loader they do nothing.
    Copy-Bot $bot
    $renamed = $false
    if ($slotKind -eq 'game') {
        Move-Item -LiteralPath $slot -Destination $orig -Force
        $renamed = $true
    }
    try {
        Copy-Item -LiteralPath $loader -Destination $slot -Force
    }
    catch {
        if ($renamed) { Move-Item -LiteralPath $orig -Destination $slot -Force }
        throw
    }
    if ("$(Get-Kind $slot) $(Get-Kind $orig)" -ne 'loader game') {
        throw 'The loader did not stay in place. An antivirus may have removed it: allow it there, then run this again.'
    }

    Write-Host "Done: FUBAR $version is installed." -ForegroundColor Green
    if (Test-Extender) {
        Write-Host 'The Defilade Script Extender isn''t running, probably since a game update, so your other mods are off. To get them back, install it again. FUBAR then runs as one of its mods.' -ForegroundColor Yellow
    }
    Show-Hint
}

function Copy-Bot([string]$From) {
    # Puts the bot's files from the download in his folder, in place of the old ones. If somebody unpacked
    # the download right beside that folder, it is the download's own, and he is there already.
    if ($From -eq $scripts) { return }
    $null = [IO.Directory]::CreateDirectory($scripts)
    Get-BotFile $scripts | Where-Object { $_.Name -ne $SeatsName } | Remove-Item -Force
    Get-BotFile $From | Copy-Item -Destination $scripts -Force
}

function Clear-OldLoader {
    # Somebody put the extender over the loader, and the extender still runs that as well. The game's
    # own file gets that place, if it is there.
    if ((Get-Kind $extenderOrig) -ne 'loader') { return }
    if ((Get-Kind $orig) -eq 'game') { Move-Item -LiteralPath $orig -Destination $extenderOrig -Force }
    else { Remove-Item -LiteralPath $extenderOrig -Force }
}

function Show-Hint {
    # Where he is in the game, and whether he was tested with this version of it.
    Write-Host 'In the game: SKIRMISH RTS > Seats, then click a seat''s bot until it says FUBAR. He comes right after DEM.'
    $build = Get-GameBuild $game
    if ($build -and $build -ne $TestedBuild) {
        Write-Host "He was tested with Defilade $TestedVersion, and your game has another version. He may still work. If he isn't in the menu or a match goes wrong, look for a new version: $Downloads" -ForegroundColor Yellow
    }
}

function Uninstall-Fubar {
    # The reasons to stop come first, before anything is deleted.
    $slotKind = Get-SlotKind
    $origKind = Get-Kind $orig
    if ($slotKind -eq 'other') {
        throw "$SlotName is from another mod, so nothing was changed. Remove that mod first. $VerifyHint"
    }
    if ($slotKind -in 'loader', 'none' -and $origKind -ne 'game') {
        throw "The game's own $SlotName is missing, so it can't be put back. $VerifyHint"
    }

    # His files before the loader. If Windows protects the game's folder, this has to run again as
    # administrator, and that may be another user, with another folder for his files.
    if ([IO.Directory]::Exists($scripts)) {
        Get-BotFile $scripts | Remove-Item -Force
        foreach ($folder in $scripts, [IO.Path]::GetDirectoryName($scripts)) {
            if (-not (Get-ChildItem -LiteralPath $folder -Force | Select-Object -First 1)) { Remove-Item -LiteralPath $folder }
        }
    }

    if ($slotKind -eq 'extender') {
        Clear-OldLoader
        Write-Host 'Done: FUBAR is gone. The Defilade Script Extender and its other mods are still there.' -ForegroundColor Green
        if ((Get-Kind $orig) -eq 'game') {
            Write-Host "The game's own $SlotName is still there as $OrigName. If you remove the extender one day, give it its old name back."
        }
        return
    }
    # In one move, so the game's own file is never gone.
    if ($slotKind -ne 'game') { Move-Item -LiteralPath $orig -Destination $slot -Force }
    # An update already put a new one in place, so this is only the old one.
    elseif ($origKind -eq 'game') { Remove-Item -LiteralPath $orig -Force }
    Write-Host 'Done: FUBAR is gone, and the game has its own files back.' -ForegroundColor Green
}

try {
    $here = [IO.Path]::GetDirectoryName($env:FUBAR_SCRIPT)
    $userFolder = [IO.Path]::Combine($env:APPDATA, 'Godot\app_userdata\Defilade')
    $scripts = [IO.Path]::Combine($userFolder, 'mods\fubar')
    # In quotes, because a value that wasn't given is no text at all.
    $action = "$env:FUBAR_ACTION"
    $game = "$env:FUBAR_GAME"
    if ($action -notin '', 'install', 'uninstall') { throw "Use FUBAR.cmd install or FUBAR.cmd uninstall, not '$action'." }

    if (-not $game) { $game = Find-Game }
    if (-not $game -and -not $action) {
        Write-Host "Can't find Defilade. In Steam, right-click it > Manage > Browse local files, and copy the path of the folder that opens."
        $game = "$(Read-Host 'Paste it here')".Trim().Trim('"')
    }
    if (-not $game -or -not [IO.File]::Exists([IO.Path]::Combine($game, 'Defilade.exe'))) {
        throw "Can't find Defilade.exe in the game's folder '$game'."
    }
    $game = [IO.Path]::GetFullPath($game)
    $slot = [IO.Path]::Combine($game, $SlotName)
    $orig = [IO.Path]::Combine($game, $OrigName)
    $extenderOrig = [IO.Path]::Combine($game, $ExtenderOrigName)
    $secondCopy = Find-SecondCopy

    Write-Host "Defilade:  $game"
    Write-Host "FUBAR:     $(Get-State)"
    Write-Host ''
    if (-not $action) {
        Write-Host '  1  Install or update FUBAR'
        Write-Host '  2  Uninstall FUBAR'
        Write-Host ''
        $choice = "$(Read-Host 'Type 1 or 2, then press Enter')".Trim()
        $action = switch ($choice) { '1' { 'install' } '2' { 'uninstall' } default { '' } }
        if (-not $action) {
            Write-Host 'Nothing was changed.'
            exit 0
        }
    }
    if (Get-Process -Name 'Defilade' -ErrorAction SilentlyContinue) {
        throw 'Defilade is running. Close the game, then run this again.'
    }
    if ($secondCopy) {
        throw "FUBAR is already in $secondCopy, put there by hand or by a mod manager. Remove him there first, then run this again."
    }
    if ($action -eq 'install') { Install-Fubar } else { Uninstall-Fubar }
}
catch [UnauthorizedAccessException] {
    Write-Host "Stopped: Windows didn't allow it. $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Right-click FUBAR.cmd, choose "Run as administrator", and try again.'
    exit 1
}
catch [IO.IOException] {
    Write-Host "Stopped: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Another program may be using that file. Restart the PC, then run this again.'
    exit 1
}
catch {
    Write-Host "Stopped: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
