# Külden Doğan — yeni sürüm yayınlama betiği
# Kullanım:  powershell -ExecutionPolicy Bypass -File tools\release.ps1 1.2.0
#  1) scripts/updater.gd ve export_presets.cfg içindeki sürümü günceller
#  2) Godot ile build/KuldenDogan.exe dışa aktarır
#  3) Inno Setup ile build/Kulden-Dogan-Setup.exe üretir
#  4) Değişiklikleri commit + push eder, GitHub Release (vX.Y.Z) oluşturup setup'ı yükler
# Kurulu oyunlar açılışta bu sürümü görüp kendini otomatik günceller.
param([Parameter(Mandatory = $true)][string]$Version)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$godot = $env:GODOT
if (-not $godot) { $godot = "$env:USERPROFILE\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe" }
$iscc = "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
if (-not (Test-Path $iscc)) { $iscc = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" }

if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Sürüm x.y.z biçiminde olmalı (ör. 1.2.0)" }
# Aynı sürüm daha önce yayınlandıysa baştan dur (var olan yayının üzerine yazma)
$ErrorActionPreference = "Continue"
gh release view "v$Version" *> $null
$exists = ($LASTEXITCODE -eq 0)
$ErrorActionPreference = "Stop"
if ($exists) { throw "v$Version zaten yayınlanmış. Daha büyük bir sürüm numarası kullan." }

# 1) Sürüm numaraları
$u = Get-Content scripts\updater.gd -Raw -Encoding UTF8
$u = $u -replace 'const VERSION := "[\d\.]+"', "const VERSION := `"$Version`""
[IO.File]::WriteAllText("$root\scripts\updater.gd", $u, (New-Object Text.UTF8Encoding $false))
$p = Get-Content export_presets.cfg -Raw -Encoding UTF8
$p = $p -replace '(file_version|product_version)="[\d\.]+"', "`$1=`"$Version.0`""
[IO.File]::WriteAllText("$root\export_presets.cfg", $p, (New-Object Text.UTF8Encoding $false))

# 2) Dışa aktarma
New-Item -ItemType Directory -Force build | Out-Null
& $godot --headless --path . --export-release "Windows Desktop" build/KuldenDogan.exe
if (-not (Test-Path build\KuldenDogan.exe)) { throw "Dışa aktarma başarısız" }

# 3) Kurulum dosyası
& $iscc "/DAppVersion=$Version" installer\setup.iss
if ($LASTEXITCODE -ne 0) { throw "Inno Setup derlemesi başarısız" }

# 4) Commit, push ve GitHub Release
git add -A
git commit -m "Sürüm $Version"
git push
if ($LASTEXITCODE -ne 0) { throw "git push başarısız" }
gh release create "v$Version" "build\Kulden-Dogan-Setup.exe" --title "Külden Doğan v$Version" --notes "Külden Doğan: Arkon'un Öfkesi v$Version. Kurulu oyunlar bu sürüme otomatik güncellenir."
if ($LASTEXITCODE -ne 0) { throw "GitHub Release oluşturulamadı" }
Write-Host "Yayınlandı: v$Version"
