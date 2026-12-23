[CmdletBinding(PositionalBinding = $false)]
param(
  [ValidateSet("slim", "full")]
  [string]$Tag = "slim",
  [string]$Image = "",
  [string]$WorkDir = (Get-Location).Path,
  [switch]$Serve,
  [int]$Port = 4096,
  [switch]$NoBuild,
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$ExtraArgs
)

$ErrorActionPreference = "Continue"
$dockerDir = $PSScriptRoot
$work = (Resolve-Path -LiteralPath $WorkDir).Path

if (-not $Image) {
  $candidates = @("opencode-docker:$Tag")
  if ($Tag -eq "slim") {
    $candidates += @(
      "ghcr.io/argoagentic/opencode-docker:latest",
      "ghcr.io/argoagentic/opencode-docker:slim"
    )
  } else {
    $candidates += @("ghcr.io/argoagentic/opencode-docker:full")
  }
  foreach ($candidate in $candidates) {
    & docker image inspect $candidate 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) {
      $Image = $candidate
      break
    }
  }
  if (-not $Image) {
    $Image = "opencode-docker:$Tag"
  }
}

$imagePresent = $false
& docker image inspect $Image 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) {
  $imagePresent = $true
}

if (-not $imagePresent) {
  $archives = @(
    (Join-Path $dockerDir "image.tar"),
    (Join-Path (Get-Location).Path "image.tar"),
    (Join-Path $work "image.tar")
  ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -Unique
  foreach ($archive in $archives) {
    Write-Host "Loading image from $archive"
    $loaded = & docker load -i $archive 2>&1
    $loaded | ForEach-Object { Write-Host $_ }
    if ($LASTEXITCODE -ne 0) {
      throw "docker load failed: $archive"
    }
    & docker image inspect $Image 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
      $match = ($loaded | Select-String -Pattern "Loaded image:\s*(\S+)" | Select-Object -Last 1)
      if ($match) {
        $Image = $match.Matches[0].Groups[1].Value
      }
    }
    & docker image inspect $Image 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) {
      $imagePresent = $true
      break
    }
  }
}

if (-not $imagePresent) {
  if ($NoBuild) {
    throw "Image '$Image' not found. Load image.tar or run build.ps1 first."
  }
  & (Join-Path $dockerDir "build.ps1") -Target $Tag -Image "opencode-docker"
  if ($LASTEXITCODE -ne 0) {
    throw "Could not build image '$Image'"
  }
}

$volume = "opencode-home"
& docker volume inspect $volume 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
  & docker volume create $volume | Out-Null
}

$name = if ($Serve) { "opencode-server" } else { "opencode" }
$mode = if ($Serve) { "server" } else { "tui" }

& docker container inspect $name 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) {
  $running = (& docker inspect -f "{{.State.Running}}" $name 2>$null)
  if ($running -eq "true") {
    throw "Container '$name' is already running. Stop it first: docker stop $name"
  }
  & docker rm $name | Out-Null
}

$runArgs = @(
  "run", "--rm",
  "--name", $name,
  "--hostname", "opencode",
  "--add-host", "host.docker.internal:host-gateway",
  "-e", "OPENCODE_MODE=$mode",
  "-e", "OPENCODE_HOST=0.0.0.0",
  "-e", "OPENCODE_PORT=4096",
  "-v", "${volume}:/home/opencode",
  "-v", "${work}:/workspace",
  "-w", "/workspace"
)

if (-not $Serve -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
  $runArgs += @("-it")
}

if ($env:TERM) {
  $runArgs += @("-e", "TERM=$($env:TERM)")
} else {
  $runArgs += @("-e", "TERM=xterm-256color")
}
if ($env:COLORTERM) {
  $runArgs += @("-e", "COLORTERM=$($env:COLORTERM)")
}

[System.IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | ForEach-Object {
  $root = $_.RootDirectory.FullName
  $letter = $root.Substring(0, 1).ToLowerInvariant()
  $runArgs += @("-v", "${root}:/host/${letter}")
}

if ($env:USERPROFILE -and (Test-Path -LiteralPath $env:USERPROFILE)) {
  $runArgs += @("-v", "${env:USERPROFILE}:/host/home")
}

if ($Serve) {
  $runArgs += @("-p", "127.0.0.1:${Port}:4096")
  Write-Host "Web UI: http://127.0.0.1:${Port}"
  $runArgs += @($Image, "serve", "--hostname", "0.0.0.0", "--port", "4096")
} else {
  $runArgs += @($Image)
}

if ($ExtraArgs) {
  $runArgs += $ExtraArgs
}

Write-Host "Workspace: $work -> /workspace"
Write-Host "State: volume $volume -> /home/opencode"

& docker @runArgs
exit $LASTEXITCODE
