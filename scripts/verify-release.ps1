$ErrorActionPreference = "Stop"

$RootDir = Split-Path -Parent $PSScriptRoot

function Invoke-Section {
  param(
    [Parameter(Mandatory = $true)]
    [string] $Title,
    [Parameter(Mandatory = $true)]
    [scriptblock] $Command
  )

  Write-Host ""
  Write-Host "==> $Title"
  & $Command
}

Invoke-Section "Simulator tests" {
  Push-Location (Join-Path $RootDir "simulator")
  try {
    python -m pytest
  } finally {
    Pop-Location
  }
}

Invoke-Section "Backend typecheck" {
  Push-Location (Join-Path $RootDir "backend")
  try {
    npm run typecheck
  } finally {
    Pop-Location
  }
}

Invoke-Section "Backend tests" {
  Push-Location (Join-Path $RootDir "backend")
  try {
    npm test
  } finally {
    Pop-Location
  }
}

Invoke-Section "Backend build" {
  Push-Location (Join-Path $RootDir "backend")
  try {
    npm run build
  } finally {
    Pop-Location
  }
}

Invoke-Section "Prisma validation" {
  Push-Location (Join-Path $RootDir "backend")
  try {
    npx prisma validate
  } finally {
    Pop-Location
  }
}

Invoke-Section "Flutter analyze" {
  Push-Location (Join-Path $RootDir "frontend")
  try {
    flutter analyze
  } finally {
    Pop-Location
  }
}

Invoke-Section "Flutter tests" {
  Push-Location (Join-Path $RootDir "frontend")
  try {
    flutter test
  } finally {
    Pop-Location
  }
}

Invoke-Section "Flutter Web build" {
  Push-Location (Join-Path $RootDir "frontend")
  try {
    flutter build web
  } finally {
    Pop-Location
  }
}

Write-Host ""
Write-Host "==> Release verification complete"
