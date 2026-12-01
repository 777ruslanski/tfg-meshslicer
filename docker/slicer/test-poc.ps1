$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$samplesPath = Join-Path $repoRoot "docs\samples"
$cubePath = Join-Path $samplesPath "cube.stl"
$generatorPath = Join-Path $samplesPath "generate-cube.js"
$overhangGeneratorPath = Join-Path $samplesPath "generate-overhang.js"
$profilesPath = Join-Path $PSScriptRoot "profiles"
$outputPath = Join-Path $PSScriptRoot "output"
$gcodePath = Join-Path $outputPath "cube.gcode"
$stagingGcodePath = Join-Path $outputPath "plate_1.gcode"
$imageName = "meshslicer-slicer:bambu-poc"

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
$profilesMount = "type=bind,source=$($profilesPath.Replace('\', '/')),target=/profiles,readonly"

if (Test-Path $stagingGcodePath) {
    Remove-Item -LiteralPath $stagingGcodePath -Force
}

& docker run --rm --mount $samplesMount --mount $outputMount --mount $profilesMount $imageName `
    bambu-studio --slice=0 `
    --load-settings "/profiles/default-machine.json;/profiles/default-process.json" `
    --load-filaments /profiles/default-filament.json `
    --outputdir /data/output /data/input/cube.stl
if ($LASTEXITCODE -ne 0) {
    throw "Bambu Studio no pudo generar cube.gcode."
}

if (-not (Test-Path $stagingGcodePath)) {
    throw "Bambu Studio no generó el archivo esperado plate_1.gcode."
}
Move-Item -LiteralPath $stagingGcodePath -Destination $gcodePath -Force

$gcode = Get-Content -Raw $gcodePath
$requiredSettings = @(
    '^; skirt_loops = 0\s*$',
    '^; enable_support = 1\s*$',
    '^; support_type = tree\(auto\)\s*$',
    '^; support_threshold_angle = 30\s*$'
)
foreach ($setting in $requiredSettings) {
    if ($gcode -notmatch "(?m)$setting") {
        throw "El G-code no contiene la configuración de laminado esperada: $setting"
    }
}

$skirtMatch = [regex]::Match($gcode, '(?m)^;TYPE:Skirt/Brim\s*$')
if ($skirtMatch.Success) {
    throw "El G-code contiene una trayectoria de skirt/brim aunque skirt_loops esté desactivado."
}

$supportValidationDirectory = Join-Path $outputPath ("support-validation-" + [guid]::NewGuid().ToString("N"))
$supportInputDirectory = Join-Path $supportValidationDirectory "input"
$supportOutputDirectory = Join-Path $supportValidationDirectory "output"
New-Item -ItemType Directory -Force -Path $supportInputDirectory, $supportOutputDirectory | Out-Null
$supportStlPath = Join-Path $supportInputDirectory "overhang.stl"
$supportStagingGcodePath = Join-Path $supportOutputDirectory "plate_1.gcode"
$supportGcodePath = Join-Path $supportOutputDirectory "overhang.gcode"

try {
    & node $overhangGeneratorPath $supportStlPath
    if ($LASTEXITCODE -ne 0) {
        throw "No se pudo generar el modelo de validación de soportes."
    }

    $supportInputMount = "type=bind,source=$($supportInputDirectory.Replace('\', '/')),target=/data/input,readonly"
    $supportOutputMount = "type=bind,source=$($supportOutputDirectory.Replace('\', '/')),target=/data/output"
    & docker run --rm --mount $supportInputMount --mount $supportOutputMount --mount $profilesMount $imageName `
        bambu-studio --slice=0 `
        --load-settings "/profiles/default-machine.json;/profiles/default-process.json" `
        --load-filaments /profiles/default-filament.json `
        --outputdir /data/output /data/input/overhang.stl
    if ($LASTEXITCODE -ne 0) {
        throw "Bambu Studio no pudo laminar el modelo de validación de soportes."
    }

    if (-not (Test-Path $supportStagingGcodePath)) {
        throw "Bambu Studio no generó el G-code esperado para el modelo de validación de soportes."
    }
    Move-Item -LiteralPath $supportStagingGcodePath -Destination $supportGcodePath

    $supportGcode = Get-Content -Raw $supportGcodePath
    if ($supportGcode -notmatch '(?im)^; FEATURE:\s*Support(?:\s|$)') {
        throw "El voladizo de validación no produjo trayectorias de soporte."
    }

    if ($supportGcode -match '(?m)^;TYPE:Skirt/Brim\s*$') {
        throw "El G-code de validación contiene una trayectoria de skirt/brim."
    }
}
finally {
    Remove-Item -LiteralPath $supportValidationDirectory -Recurse -Force
}

$filamentMatch = [regex]::Match($gcode, '(?m)^; total filament weight \[g\] :\s*([0-9]+(?:\.[0-9]+)?)\s*$')
if (-not $filamentMatch.Success) {
    throw "Bambu Studio no incluyó el peso total de filamento en cube.gcode."
}
$filamentGrams = [double]::Parse(
    $filamentMatch.Groups[1].Value,
    [System.Globalization.CultureInfo]::InvariantCulture
)

$timeMatch = [regex]::Match($gcode, '(?m)^; estimated printing time(?: \([^)]*\))? =\s*(.+?)\s*$')
if (-not $timeMatch.Success) {
    throw "Bambu Studio no incluyó el tiempo estimado en cube.gcode."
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
