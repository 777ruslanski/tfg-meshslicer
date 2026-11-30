$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$samplesPath = Join-Path $repoRoot "docs\samples"
$cubePath = Join-Path $samplesPath "cube.stl"
$generatorPath = Join-Path $samplesPath "generate-cube.js"
$profilePath = Join-Path $PSScriptRoot "profiles\default.ini"
$outputPath = Join-Path $PSScriptRoot "output"
$gcodePath = Join-Path $outputPath "cube.gcode"
$imageName = "meshslicer-slicer:poc"

if (-not (Test-Path $cubePath)) {
    & node $generatorPath
    if ($LASTEXITCODE -ne 0) {
        throw "No se pudo generar cube.stl."
    }
}

New-Item -ItemType Directory -Force -Path $outputPath | Out-Null

& docker build --tag $imageName --file (Join-Path $PSScriptRoot "Dockerfile") $PSScriptRoot
if ($LASTEXITCODE -ne 0) {
    throw "No se pudo construir la imagen Docker."
}

$samplesMount = "type=bind,source=$($samplesPath.Replace('\', '/')),target=/data/input,readonly"
$outputMount = "type=bind,source=$($outputPath.Replace('\', '/')),target=/data/output"
$profileMount = "type=bind,source=$($profilePath.Replace('\', '/')),target=/profiles/default.ini,readonly"

& docker run --rm --mount $samplesMount --mount $outputMount --mount $profileMount $imageName `
    prusa-slicer --load /profiles/default.ini --export-gcode --output /data/output/cube.gcode /data/input/cube.stl
if ($LASTEXITCODE -ne 0) {
    throw "PrusaSlicer no pudo generar cube.gcode."
}

$gcode = Get-Content -Raw $gcodePath
$filamentMatch = [regex]::Match($gcode, '(?m)^; filament used \[g\] =\s*([0-9]+(?:\.[0-9]+)?)\s*$')
$filamentGrams = $null
if ($filamentMatch.Success) {
    $filamentGrams = [double]::Parse(
        $filamentMatch.Groups[1].Value,
        [System.Globalization.CultureInfo]::InvariantCulture
    )
}
else {
    $volumeMatch = [regex]::Match($gcode, '(?m)^; filament used \[cm3\] =\s*([0-9]+(?:\.[0-9]+)?)\s*$')
    $densityMatch = [regex]::Match(
        (Get-Content -Raw $profilePath),
        '(?m)^filament_density\s*=\s*([0-9]+(?:\.[0-9]+)?)\s*$'
    )
    if ($volumeMatch.Success -and $densityMatch.Success) {
        $volume = [double]::Parse(
            $volumeMatch.Groups[1].Value,
            [System.Globalization.CultureInfo]::InvariantCulture
        )
        $density = [double]::Parse(
            $densityMatch.Groups[1].Value,
            [System.Globalization.CultureInfo]::InvariantCulture
        )
        if ($density -gt 0) {
            $filamentGrams = $volume * $density
        }
    }
}

$timeMatch = [regex]::Match($gcode, '(?m)^; estimated printing time(?: \([^)]*\))? =\s*(.+?)\s*$')
if ($null -eq $filamentGrams -or -not $timeMatch.Success) {
    throw "No se pudo obtener el consumo de filamento o el tiempo estimado desde cube.gcode."
}

$timeParts = [regex]::Matches(
    $timeMatch.Groups[1].Value,
    '([0-9]+)\s*([dhms])',
    [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
)
if ($timeParts.Count -eq 0) {
    throw "No se pudo interpretar el tiempo estimado de impresión."
}

$totalSeconds = 0
foreach ($match in $timeParts) {
    $value = [int]$match.Groups[1].Value
    switch ($match.Groups[2].Value.ToLowerInvariant()) {
        "d" { $totalSeconds += $value * 86400 }
        "h" { $totalSeconds += $value * 3600 }
        "m" { $totalSeconds += $value * 60 }
        "s" { $totalSeconds += $value }
    }
}

$filamentDisplay = $filamentGrams.ToString(
    "0.##",
    [System.Globalization.CultureInfo]::InvariantCulture
)
Write-Host ("Filamento consumido: {0} g" -f $filamentDisplay)
Write-Host ("Tiempo estimado: {0} segundos" -f $totalSeconds)
Write-Host ("G-code: {0}" -f $gcodePath)
