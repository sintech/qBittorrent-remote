param(
    [Parameter(Mandatory)] [string] $PayloadDirectory,
    [Parameter(Mandatory)] [string] $OutputDirectory,
    [string] $MakeNsis = 'makensis.exe'
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$payload = (Resolve-Path -LiteralPath $PayloadDirectory).Path
$app = Get-Item -LiteralPath (Join-Path $payload 'qbittorrent-remote.exe')
$version = (Get-Content -Raw (Join-Path $repoRoot 'src/remote/VERSION.txt')).Trim()
if ($version -notmatch '^\d+\.\d+\.\d+$' -or $app.VersionInfo.ProductVersion -ne $version) {
    throw "The payload executable must be built from version $version."
}
foreach ($required in 'Qt6Core.dll', 'platforms/qwindows.dll', 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    if (-not (Test-Path -LiteralPath (Join-Path $payload $required) -PathType Leaf)) {
        throw "Missing installer dependency $required."
    }
}

$output = (New-Item -ItemType Directory -Force -Path $OutputDirectory).FullName
$setup = Join-Path $output "qbittorrent-remote-$version-windows-x64-setup.exe"
$work = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString()))
try {
    Expand-Archive -LiteralPath (Join-Path $PSScriptRoot 'NSISPlugins.zip') -DestinationPath $work.FullName
    $plugins = Join-Path $work.FullName 'NSISPlugins'
    $manifest = Join-Path $work.FullName 'remove-payload.nsh'

    # Reverse nesting order so RMDir removes parents only after their children.
    $files = Get-ChildItem -LiteralPath $payload -Recurse -File
    $directories = Get-ChildItem -LiteralPath $payload -Recurse -Directory |
        Sort-Object { $_.FullName.Length } -Descending
    $remove = @(
        foreach ($file in $files) {
            $path = [IO.Path]::GetRelativePath($payload, $file.FullName).Replace('$', '$$')
            'Delete "$INSTDIR\{0}"' -f $path
        }
        foreach ($directory in $directories) {
            $path = [IO.Path]::GetRelativePath($payload, $directory.FullName).Replace('$', '$$')
            'RMDir "$INSTDIR\{0}"' -f $path
        }
    )
    Set-Content -LiteralPath $manifest -Encoding utf8BOM -Value $remove

    & $MakeNsis /WX "/DREMOTE_VERSION=$version" "/DPAYLOAD_DIR=$payload" "/DSETUP_FILE=$setup" `
        "/DPLUGIN_DIR=$plugins" "/DREMOVE_PAYLOAD=$manifest" (Join-Path $PSScriptRoot 'qbittorrent-remote.nsi')
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $setup -PathType Leaf)) {
        throw "NSIS failed to build the installer ($LASTEXITCODE)."
    }
}
finally {
    Remove-Item -LiteralPath $work.FullName -Recurse -Force
}
