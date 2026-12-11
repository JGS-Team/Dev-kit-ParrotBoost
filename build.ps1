param(
    [switch]$Verify,
    [switch]$WithInstaller,
    [switch]$WithMsix
)

$ErrorActionPreference = "Stop"

$devkitPath = $PSScriptRoot
$rootPath = Split-Path $devkitPath -Parent
$projectPath = Join-Path $rootPath "Source\ParrotBoost\ParrotBoost.csproj"
$publishStage = Join-Path $rootPath "Source\ParrotBoost\bin\Publish"
$targetExe = Join-Path $rootPath "ParrotBoost.exe"

Write-Host "Publishing ParrotBoost v3.1.5 (Single-File win-x64)..." -ForegroundColor Cyan

dotnet publish $projectPath -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -p:EnableCompressionInSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -o $publishStage --no-restore
if ($LASTEXITCODE -ne 0) {
    dotnet publish $projectPath -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -p:EnableCompressionInSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -o $publishStage
    if ($LASTEXITCODE -ne 0) {
        throw "Publish failed with exit code $LASTEXITCODE"
    }
}

$builtExe = Join-Path $publishStage "ParrotBoost.exe"
if (-not (Test-Path $builtExe)) {
    throw "Published executable not found at $builtExe"
}

if (Test-Path $targetExe) {
    try {
        Remove-Item "$targetExe.old" -Force -ErrorAction SilentlyContinue
        Rename-Item $targetExe "ParrotBoost.exe.old" -Force
    } catch {
        Write-Warning "Could not rename existing ParrotBoost.exe: $($_.Exception.Message)"
    }
}

Copy-Item $builtExe $targetExe -Force
Remove-Item "$targetExe.old" -Force -ErrorAction SilentlyContinue
$exeHash = (Get-FileHash $targetExe -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Host "Successfully built: $targetExe (SHA-256: $exeHash)" -ForegroundColor Green

if ($Verify) {
    Write-Host "Running DevKit verification suite..." -ForegroundColor Cyan
    & (Join-Path $devkitPath "test.ps1")
}

if ($WithInstaller) {
    Write-Host "Building Inno Setup installer (GitHub & Website)..." -ForegroundColor Cyan
    & (Join-Path $rootPath "Installer\build_installer.ps1")
}

if ($WithMsix) {
    Write-Host "Staging & building Microsoft Store MSIX..." -ForegroundColor Cyan
    $pkgDir = Join-Path $rootPath "microsoft\pkg"
    Copy-Item $targetExe (Join-Path $pkgDir "ParrotBoost.exe") -Force
    Copy-Item (Join-Path $rootPath "EULA.txt") (Join-Path $pkgDir "EULA.txt") -Force
    Copy-Item (Join-Path $rootPath "LICENSE.txt") (Join-Path $pkgDir "LICENSE.txt") -Force
    Copy-Item (Join-Path $rootPath "PRIVACY_POLICY.md") (Join-Path $pkgDir "PRIVACY_POLICY.md") -Force
    Copy-Item (Join-Path $rootPath "Source\default_settings.json") (Join-Path $pkgDir "Source\default_settings.json") -Force
    & (Join-Path $rootPath "microsoft\build_msix.ps1")
}
