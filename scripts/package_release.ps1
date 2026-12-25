# Build the public, source-free release of the active Luau + ASI mod.
# Output: release\RadioSubtitles_v1.1\ (staging) and release\RadioSubtitles_v1.1.zip
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$releaseDir = Join-Path $root 'release'
$pkgName = 'RadioSubtitles_v1.1'
$stage = Join-Path $releaseDir $pkgName
$zip = Join-Path $releaseDir ($pkgName + '.zip')
$mod = Join-Path $root 'mod_files\vise'

if (Test-Path -LiteralPath $releaseDir) {
    Remove-Item -LiteralPath $releaseDir -Recurse -Force
}

foreach ($d in @('', 'scripts', 'mod_files\vise\fonts', 'mod_files\vise\plugins\radio_subtitles\lang')) {
    New-Item -ItemType Directory -Force -Path (Join-Path $stage $d) | Out-Null
}

# User-facing files (no C++ source, research docs, build scripts or Python tools).
Copy-Item -LiteralPath (Join-Path $root 'Install_Mod.bat') -Destination $stage -Force
Copy-Item -LiteralPath (Join-Path $root 'Uninstall_Mod.bat') -Destination $stage -Force
Copy-Item -LiteralPath (Join-Path $root 'README.md') -Destination (Join-Path $stage 'README.md') -Force
Copy-Item -LiteralPath (Join-Path $root 'scripts\install_vise_mod.ps1') -Destination (Join-Path $stage 'scripts\install_vise_mod.ps1') -Force
$notices = Join-Path $root 'THIRD_PARTY_NOTICES.md'
if (-not (Test-Path -LiteralPath $notices)) { throw "Missing third-party notices: $notices" }
Copy-Item -LiteralPath $notices -Destination (Join-Path $stage 'THIRD_PARTY_NOTICES.md') -Force

# Runtime files only. The Luau overlay ships readable because VISE compiles it
# as text at runtime (and the user prefers the release to stay legible).
Copy-Item -LiteralPath (Join-Path $mod 'radio_subtitles.luau') -Destination (Join-Path $stage 'mod_files\vise\radio_subtitles.luau') -Force
Copy-Item -LiteralPath (Join-Path $mod 'fonts\subtitle_bold.ttf') -Destination (Join-Path $stage 'mod_files\vise\fonts\subtitle_bold.ttf') -Force
$ruFont = Join-Path $mod 'fonts\radio_ru.ttf'
if (-not (Test-Path -LiteralPath $ruFont)) { throw "Missing Russian font: $ruFont" }
Copy-Item -LiteralPath $ruFont -Destination (Join-Path $stage 'mod_files\vise\fonts\radio_ru.ttf') -Force
Copy-Item -LiteralPath (Join-Path $mod 'plugins\radio_subtitles.asi') -Destination (Join-Path $stage 'mod_files\vise\plugins\radio_subtitles.asi') -Force
Copy-Item -LiteralPath (Join-Path $mod 'plugins\radio_subtitles.ini') -Destination (Join-Path $stage 'mod_files\vise\plugins\radio_subtitles.ini') -Force

$langs = @('de-DE', 'es-ES', 'fr-FR', 'hi-IN', 'it-IT', 'pt-BR', 'ru-RU')
foreach ($l in $langs) {
    $src = Join-Path $mod ("plugins\radio_subtitles\lang\" + $l + ".tsv")
    if (-not (Test-Path -LiteralPath $src)) { throw "Missing language pack: $src" }
    Copy-Item -LiteralPath $src -Destination (Join-Path $stage ("mod_files\vise\plugins\radio_subtitles\lang\" + $l + ".tsv")) -Force
}

# Exact allow-list of the files shipped to users.
$expected = @(
    'Install_Mod.bat',
    'README.md',
    'THIRD_PARTY_NOTICES.md',
    'Uninstall_Mod.bat',
    'scripts\install_vise_mod.ps1',
    'mod_files\vise\fonts\subtitle_bold.ttf',
    'mod_files\vise\fonts\radio_ru.ttf',
    'mod_files\vise\plugins\radio_subtitles\lang\de-DE.tsv',
    'mod_files\vise\plugins\radio_subtitles\lang\es-ES.tsv',
    'mod_files\vise\plugins\radio_subtitles\lang\fr-FR.tsv',
    'mod_files\vise\plugins\radio_subtitles\lang\hi-IN.tsv',
    'mod_files\vise\plugins\radio_subtitles\lang\it-IT.tsv',
    'mod_files\vise\plugins\radio_subtitles\lang\pt-BR.tsv',
    'mod_files\vise\plugins\radio_subtitles\lang\ru-RU.tsv',
    'mod_files\vise\plugins\radio_subtitles.asi',
    'mod_files\vise\plugins\radio_subtitles.ini',
    'mod_files\vise\radio_subtitles.luau'
) | Sort-Object

$actual = Get-ChildItem -LiteralPath $stage -Recurse -File | ForEach-Object {
    $_.FullName.Substring($stage.Length + 1)
} | Sort-Object

$diff = Compare-Object -ReferenceObject $expected -DifferenceObject $actual
if ($diff) { throw ("Release file list mismatch: " + (($diff | ForEach-Object { $_.InputObject }) -join ', ')) }

# Defensive check: no source code or development files inside the package.
$forbidden = $actual | Where-Object {
    $_ -match '\.(cpp|h|hpp|py|pdb|lib|obj)$' -or
    $_ -like 'native*' -or $_ -like 'docs*' -or $_ -like '*TEMPLATE_EN*'
}
if ($forbidden) { throw ("Forbidden development files in release: " + ($forbidden -join ', ')) }

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory(
    $stage, $zip,
    [System.IO.Compression.CompressionLevel]::Optimal,
    $true
)

$hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
$size = (Get-Item -LiteralPath $zip).Length
Write-Host "Built $zip ($size bytes, sha256=$hash)"
