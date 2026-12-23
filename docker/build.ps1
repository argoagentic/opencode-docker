param(
  [ValidateSet("slim", "full", "all")]
  [string]$Target = "all",
  [string]$Version = "latest",
  [string]$Image = "opencode-docker"
)

$ErrorActionPreference = "Stop"
$context = $PSScriptRoot

function Resolve-OpenCodeVersion([string]$requested) {
  if ($requested -ne "latest") {
    return $requested.TrimStart("v")
  }
  $headers = @{ "User-Agent" = "opencode-docker-build" }
  $release = Invoke-RestMethod -Uri "https://api.github.com/repos/anomalyco/opencode/releases/latest" -Headers $headers
  if (-not $release.tag_name) {
    throw "Could not determine the latest OpenCode release"
  }
  return $release.tag_name.TrimStart("v")
}

$resolved = Resolve-OpenCodeVersion $Version
Write-Host "Building OpenCode $resolved"

$targets = if ($Target -eq "all") { @("slim", "full") } else { @($Target) }

foreach ($name in $targets) {
  $tags = @("-t", "${Image}:${name}")
  if ($name -eq "slim") {
    $tags += @("-t", "${Image}:latest")
  }
  Write-Host "Building ${Image}:${name}"
  & docker build `
    --progress=plain `
    --build-arg "OPENCODE_VERSION=$resolved" `
    --target $name `
    @tags `
    -f (Join-Path $context "Dockerfile") `
    $context
  if ($LASTEXITCODE -ne 0) {
    throw "docker build failed for ${name}"
  }
}
