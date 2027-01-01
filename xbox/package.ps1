# Build a signed Xbox Dev Mode .msix from the UWP engine and game.pck.
# The certificate is created in the current user store for this job only.
param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$Pck,
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string]$Out
)

$ErrorActionPreference = "Stop"
$Publisher = "CN=XboxSnakeTest"

New-Item -ItemType Directory -Force -Path $Out | Out-Null
$layout = Join-Path $Out "layout"
if (Test-Path $layout) { Remove-Item -Recurse -Force $layout }
New-Item -ItemType Directory -Force -Path $layout | Out-Null

Copy-Item $Exe (Join-Path $layout "game.exe") -Force
Copy-Item $Pck (Join-Path $layout "game.pck") -Force
python xbox/make_assets.py (Join-Path $layout "Assets")
if ($LASTEXITCODE) { throw "asset generation failed" }

[xml]$manifest = Get-Content -Raw xbox/AppxManifest.xml
$manifest.Package.Identity.Version = $Version
$manifest.Package.Identity.Publisher = $Publisher
$manifest.Save((Join-Path $layout "AppxManifest.xml"))

$cert = New-SelfSignedCertificate -Type Custom -Subject $Publisher -KeyUsage DigitalSignature `
    -FriendlyName "Xbox Snake CI test" -CertStoreLocation "Cert:\CurrentUser\My" `
    -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3", "2.5.29.19={text}")

$kit = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\makeappx.exe" |
    Sort-Object FullName | Select-Object -Last 1
if (-not $kit) { throw "makeappx.exe not found" }
$bin = $kit.DirectoryName

$msix = Join-Path $Out "XboxSnake_${Version}_x64.msix"
& (Join-Path $bin "makeappx.exe") pack /o /d $layout /p $msix
if ($LASTEXITCODE) { throw "makeappx failed" }
& (Join-Path $bin "signtool.exe") sign /fd SHA256 /sha1 $cert.Thumbprint $msix
if ($LASTEXITCODE) { throw "signtool failed" }

Export-Certificate -Cert $cert -FilePath (Join-Path $Out "XboxSnake.cer") | Out-Null

# Prefer the official UWP VCLibs package. The historical aka.ms shortcut for the
# non-Desktop package currently redirects away; fall back to the Windows SDK copy
# that ships on the GitHub windows-2022 image.
$vclibsOut = Join-Path $Out "Microsoft.VCLibs.x64.14.00.appx"
$downloaded = $false
try {
    Invoke-WebRequest -Uri "https://aka.ms/Microsoft.VCLibs.x64.14.00.appx" -OutFile $vclibsOut -MaximumRedirection 5
    $bytes = [System.IO.File]::ReadAllBytes($vclibsOut)
    if ($bytes.Length -gt 1000 -and $bytes[0] -eq 0x50 -and $bytes[1] -eq 0x4B) {
        $downloaded = $true
        Write-Host "Downloaded VCLibs from aka.ms"
    }
} catch {
    Write-Warning "aka.ms VCLibs download failed: $_"
}

if (-not $downloaded) {
    $sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Microsoft SDKs\Windows Kits\10\ExtensionSDKs\Microsoft.VCLibs\14.0\Appx\Retail\x64\*.appx" -ErrorAction SilentlyContinue
    if (-not $sdk) { throw "Microsoft.VCLibs.140.00 x64 package not found" }
    Copy-Item $sdk[0].FullName $vclibsOut -Force
    Write-Host "Using VCLibs from the Windows SDK: $($sdk[0].FullName)"
}

Get-ChildItem $Out -File | Select-Object Name, Length
