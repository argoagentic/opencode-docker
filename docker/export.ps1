param(
  [string]$Output = "",
  [string]$Image = "opencode-docker:slim",
  [string]$Volume = "opencode-home",
  [string]$Container = "opencode",
  [switch]$Commit,
  [string]$CommitTag = "opencode-docker:snapshot"
)

$ErrorActionPreference = "Continue"

if (-not $Output) {
  $Output = Join-Path (Get-Location).Path ("opencode-backup-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
}

if ($Commit) {
  $containers = & docker ps -a --format "{{.Names}}" 2>$null
  if ($containers -notcontains $Container) {
    throw "Container '$Container' not found"
  }
  Write-Host "Committing container $Container to $CommitTag"
  & docker commit $Container $CommitTag | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw "docker commit failed"
  }
  $Image = $CommitTag
} else {
  & docker image inspect $Image 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw "Image '$Image' not found. Build it first with build.ps1"
  }
}

& docker volume inspect $Volume 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
  throw "Volume '$Volume' not found"
}

New-Item -ItemType Directory -Force -Path $Output | Out-Null
$outFull = (Resolve-Path -LiteralPath $Output).Path

Write-Host "Saving image $Image"
& docker save -o (Join-Path $outFull "image.tar") $Image
if ($LASTEXITCODE -ne 0) {
  throw "docker save failed"
}

Write-Host "Saving volume $Volume"
& docker run --rm --user 0:0 --entrypoint sh `
  -v "${Volume}:/data:ro" `
  -v "${outFull}:/backup" `
  $Image -c "tar -czf /backup/home.tar.gz -C /data ."
if ($LASTEXITCODE -ne 0) {
  throw "Volume export failed"
}

@(
  "image=$Image"
  "volume=$Volume"
  "created=$((Get-Date).ToString('o'))"
) | Set-Content -Encoding ASCII (Join-Path $outFull "manifest.txt")

Write-Host "Backup directory: $outFull"
