param(
    [Parameter(Mandatory=$false)][string]$Godot = "godot",
    [switch]$Release
)
$ErrorActionPreference = "Stop"
$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Build = Join-Path $Root "build"
$Output = Join-Path $Build "FC_Custom_Arena.apk"
New-Item -ItemType Directory -Path $Build -Force | Out-Null
if ($Release) {
    foreach ($Name in @("GODOT_ANDROID_KEYSTORE_RELEASE_PATH","GODOT_ANDROID_KEYSTORE_RELEASE_USER","GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD")) {
        if (-not [Environment]::GetEnvironmentVariable($Name)) { throw "Set $Name for your own signing key before using -Release." }
    }
}
& $Godot --headless --editor --path $Root --import --quit
if ($LASTEXITCODE -ne 0) { throw "Godot import failed ($LASTEXITCODE)." }
if (Test-Path $Output) { Remove-Item $Output }
$Mode = if ($Release) { "--export-release" } else { "--export-debug" }
& $Godot --headless --path $Root $Mode Android $Output
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Output)) { throw "Android export failed. Check the Godot output, templates, JDK and Android SDK." }
Write-Host "Created $Output"
