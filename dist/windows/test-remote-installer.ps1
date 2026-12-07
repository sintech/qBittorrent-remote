param([Parameter(Mandatory)] [string] $Setup)

$ErrorActionPreference = 'Stop'
$location = Join-Path $env:RUNNER_TEMP 'Remote installer smoke test'
$app = Join-Path $location 'qbittorrent-remote.exe'
$uninstaller = Join-Path $location 'uninstall.exe'
$settingsKey = 'HKCU:\Software\qBittorrent\qBittorrent-remote\remote'
$uninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\qBittorrent Remote'
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$startupName = 'qBittorrent Remote'
$startupCommand = '"{0}"' -f $app
$classes = 'HKCU:\Software\Classes'
$torrentChoice = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.torrent\UserChoice'
$torrentCommand = "$classes\qBittorrent.Remote.Torrent\shell\open\command"
$magnetCommand = "$classes\qBittorrent.Remote.Magnet\shell\open\command"
$defaultChoice = Get-ItemPropertyValue $torrentChoice -Name ProgId -ErrorAction SilentlyContinue
$existingMagnet = Get-ItemPropertyValue "$classes\magnet\shell\open\command" -Name '(default)' -ErrorAction SilentlyContinue

New-Item $settingsKey -Force | Out-Null
Set-ItemProperty $settingsKey -Name InstallerSmokeTest -Value 'preserve settings'
$env:QT_QPA_PLATFORM = 'offscreen'
$env:QT_COMMAND_LINE_PARSER_NO_GUI_MESSAGE_BOXES = '1'
if (-not (Test-Path $runKey)) { New-Item $runKey | Out-Null }
Set-ItemProperty $runKey -Name qBittorrent -Value '"C:\Other\qbittorrent.exe"'
foreach ($attempt in 'installation', 'upgrade') {
    if ($attempt -eq 'upgrade') {
        # Simulate enabling startup from Options between the two runs.
        Set-ItemProperty $runKey -Name $startupName -Value $startupCommand
    }
    # NSIS requires /D to be the last argument with the directory left unquoted.
    $result = Start-Process -FilePath $Setup -ArgumentList "/S /D=$location" -Wait -PassThru
    if ($result.ExitCode -ne 0) { throw "Silent $attempt failed with exit code $($result.ExitCode)." }
    $startupValue = Get-ItemPropertyValue $runKey -Name $startupName -ErrorAction SilentlyContinue
    if (($attempt -eq 'installation' -and $null -ne $startupValue) -or
        ($attempt -eq 'upgrade' -and $startupValue -ne $startupCommand)) {
        throw "The $attempt did not respect the startup setting."
    }
    if ((Get-ItemPropertyValue $uninstallKey -Name InstallLocation) -ne $location) {
        throw "The $attempt did not register the install location."
    }
    foreach ($key in $torrentCommand, $magnetCommand) {
        if ((Get-Item $key).GetValue('') -ne ('"{0}" -- "%1"' -f $app)) {
            throw "Incorrect shell open command: $key"
        }
    }
    foreach ($name in 'Qt6Core.dll', 'platforms/qwindows.dll', 'msvcp140.dll', 'vcruntime140.dll', 'uninstall.exe') {
        if (-not (Test-Path -LiteralPath (Join-Path $location $name) -PathType Leaf)) {
            throw "The $attempt is missing $name."
        }
    }
    $result = Start-Process -FilePath $app -ArgumentList '--version' -WorkingDirectory $location -PassThru
    if (-not $result.WaitForExit(30000)) {
        $result.Kill()
        throw 'Installed executable timed out during startup.'
    }
    if ($result.ExitCode -ne 0) { throw "Installed executable failed with exit code $($result.ExitCode)." }
}

$marker = Join-Path $location 'unrelated-user-file.txt'
Set-Content -LiteralPath $marker 'preserve this file'
$result = Start-Process -FilePath $uninstaller -ArgumentList '/S' -WorkingDirectory $env:RUNNER_TEMP -Wait -PassThru
if ($result.ExitCode -ne 0) { throw "Silent uninstall failed with exit code $($result.ExitCode)." }
if ($null -ne (Get-ItemPropertyValue $runKey -Name $startupName -ErrorAction SilentlyContinue) -or
    (Get-ItemPropertyValue $runKey -Name qBittorrent) -ne '"C:\Other\qbittorrent.exe"') {
    throw 'Uninstall did not remove only the startup entry for Remote.'
}
foreach ($item in $app, (Join-Path $location 'platforms'), $uninstaller, $uninstallKey, $torrentCommand, $magnetCommand) {
    if (Test-Path -LiteralPath $item) { throw "Uninstall left $item behind." }
}
if ((Get-Content -LiteralPath $marker) -ne 'preserve this file' -or
    (Get-ItemPropertyValue $settingsKey -Name InstallerSmokeTest) -ne 'preserve settings') {
    throw 'Uninstall changed user data.'
}
if ((Get-ItemPropertyValue $torrentChoice -Name ProgId -ErrorAction SilentlyContinue) -ne $defaultChoice -or
    (Get-ItemPropertyValue "$classes\magnet\shell\open\command" -Name '(default)' -ErrorAction SilentlyContinue) -ne $existingMagnet) {
    throw 'The installer changed an existing default handler.'
}
