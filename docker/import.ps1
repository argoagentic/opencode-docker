param(
  [Parameter(Mandatory = $true)]
  [string]$Backup,
  [string]$Volume = "",
  [switch]$Force
)

$ErrorActionPreference = "Continue"
$inFull = (Resolve-Path -LiteralPath $Backup).Path
$imageTar = Join-Path $inFull "image.tar"
$homeTar = Join-Path $inFull "home.tar.gz"
$manifestFile = Join-Path $inFull "manifest.txt"

foreach ($file in @($imageTar, $homeTar)) {
  if (-not (Test-Path -LiteralPath $file)) {
    throw "Backup is missing $(Split-Path -Leaf $file): $inFull"
  }
}

$manifest = @{}
if (Test-Path -LiteralPath $manifestFile) {
  Get-Content -LiteralPath $manifestFile | ForEach-Object {
    $index = $_.IndexOf("=")
    if ($index -gt 0) {
      $manifest[$_.Substring(0, $index)] = $_.Substring($index + 1)
    }
  }
}

if (-not $Volume) {
  $Volume = if ($manifest.ContainsKey("volume")) { $manifest["volume"] } else { "opencode-home" }
}

$image = $manifest["image"]
if (-not $image) {
  throw "manifest.txt does not name the image"
}

Write-Host "Loading image from $imageTar"
$loaded = & docker load -i $imageTar 2>&1
if ($LASTEXITCODE -ne 0) {
  throw "docker load failed: $loaded"
}
$loaded | ForEach-Object { Write-Host $_ }

& docker image inspect $image 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
  $match = ($loaded | Select-String -Pattern "Loaded image:\s*(\S+)" | Select-Object -Last 1)
  if ($match) {
    $image = $match.Matches[0].Groups[1].Value
  } else {
    throw "Loaded image '$image' is not available"
  }
}

& docker volume inspect $Volume 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) {
  if (-not $Force) {
    throw "Volume '$Volume' already exists. Pass -Force to replace it."
  }
  & docker volume rm $Volume | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw "Could not remove volume '$Volume'. Is a container using it?"
  }
}

& docker volume create $Volume | Out-Null
if ($LASTEXITCODE -ne 0) {
  throw "Could not create volume '$Volume'"
}

Write-Host "Restoring data into volume $Volume"
& docker run --rm --user 0:0 --entrypoint sh `
  -v "${Volume}:/data" `
  -v "${inFull}:/backup:ro" `
  $image -c "tar -xzf /backup/home.tar.gz -C /data && chown -R 1000:1000 /data"
if ($LASTEXITCODE -ne 0) {
  throw "Volume restore failed"
}

Write-Host "Restored image $image and volume $Volume"
Write-Host "Start it with: .\run.ps1 -Image $image"
