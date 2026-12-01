#!/usr/bin/env sh
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo_root=$(CDPATH= cd -- "$script_dir/../.." && pwd)
samples_dir="$repo_root/docs/samples"
cube_path="$samples_dir/cube.stl"
generator_path="$samples_dir/generate-cube.js"
overhang_generator_path="$samples_dir/generate-overhang.js"
profiles_dir="$script_dir/profiles"
output_dir="$script_dir/output"
gcode_path="$output_dir/cube.gcode"
staging_gcode_path="$output_dir/plate_1.gcode"
image_name="meshslicer-slicer:bambu-poc"

if [ ! -f "$cube_path" ]; then
    node "$generator_path"
fi

mkdir -p "$output_dir"
docker build --tag "$image_name" --file "$script_dir/Dockerfile" "$script_dir"

rm -f "$staging_gcode_path"
docker run --rm \
    --mount "type=bind,source=$samples_dir,target=/data/input,readonly" \
    --mount "type=bind,source=$output_dir,target=/data/output" \
    --mount "type=bind,source=$profiles_dir,target=/profiles,readonly" \
    "$image_name" \
    bambu-studio --slice=0 \
    --load-settings "/profiles/default-machine.json;/profiles/default-process.json" \
    --load-filaments /profiles/default-filament.json \
    --outputdir /data/output /data/input/cube.stl

if [ ! -f "$staging_gcode_path" ]; then
    printf '%s\n' "Bambu Studio no generó el archivo esperado plate_1.gcode." >&2
    exit 1
fi
mv "$staging_gcode_path" "$gcode_path"

for setting in \
    '^; skirt_loops = 0$' \
    '^; enable_support = 1$' \
    '^; support_type = tree\(auto\)$' \
    '^; support_threshold_angle = 30$'; do
    if ! grep -Eq "$setting" "$gcode_path"; then
        printf 'El G-code no contiene la configuración de laminado esperada: %s\n' "$setting" >&2
        exit 1
    fi
done

if grep -Eq '^;TYPE:Skirt/Brim$' "$gcode_path"; then
    printf '%s\n' "El G-code contiene una trayectoria de skirt/brim aunque skirt_loops esté desactivado." >&2
    exit 1
fi

support_validation_dir=$(mktemp -d "$output_dir/support-validation.XXXXXX")
trap 'rm -rf "$support_validation_dir"' EXIT HUP INT TERM
mkdir -p "$support_validation_dir/input" "$support_validation_dir/output"
node "$overhang_generator_path" "$support_validation_dir/input/overhang.stl"

docker run --rm \
    --mount "type=bind,source=$support_validation_dir/input,target=/data/input,readonly" \
    --mount "type=bind,source=$support_validation_dir/output,target=/data/output" \
    --mount "type=bind,source=$profiles_dir,target=/profiles,readonly" \
    "$image_name" \
    bambu-studio --slice=0 \
    --load-settings "/profiles/default-machine.json;/profiles/default-process.json" \
    --load-filaments /profiles/default-filament.json \
    --outputdir /data/output /data/input/overhang.stl

support_staging_gcode_path="$support_validation_dir/output/plate_1.gcode"
support_gcode_path="$support_validation_dir/output/overhang.gcode"
if [ ! -f "$support_staging_gcode_path" ]; then
    printf '%s\n' "Bambu Studio no generó el G-code esperado del modelo de validación de soportes." >&2
    exit 1
fi
mv "$support_staging_gcode_path" "$support_gcode_path"

if ! grep -Eiq '^; FEATURE:[[:space:]]*Support([[:space:]]|$)' "$support_gcode_path"; then
    printf '%s\n' "El voladizo de validación no produjo trayectorias de soporte." >&2
    exit 1
fi

if grep -Eq '^;TYPE:Skirt/Brim$' "$support_gcode_path"; then
    printf '%s\n' "El G-code de validación contiene una trayectoria de skirt/brim." >&2
    exit 1
fi

filament=$(sed -nE 's/^; total filament weight \[g\] : *([0-9]+([.][0-9]+)?).*$/\1/p' "$gcode_path" | tail -n 1)
estimated_time=$(sed -nE 's/^; estimated printing time( \([^)]*\))? = *(.*)$/\2/p' "$gcode_path" | tail -n 1)
if [ -z "$filament" ] || [ -z "$estimated_time" ]; then
    printf '%s\n' "No se pudo obtener el consumo de filamento o el tiempo estimado desde cube.gcode." >&2
    exit 1
fi

time_parts=$(printf '%s\n' "$estimated_time" | grep -Eo '[0-9]+[dhms]' || true)
if [ -z "$time_parts" ]; then
    printf '%s\n' "No se pudo interpretar el tiempo estimado de impresión." >&2
    exit 1
fi

total_seconds=0
for part in $time_parts; do
    value=${part%[dhms]}
    unit=${part#"$value"}
    case "$unit" in
        d) total_seconds=$((total_seconds + value * 86400)) ;;
        h) total_seconds=$((total_seconds + value * 3600)) ;;
        m) total_seconds=$((total_seconds + value * 60)) ;;
        s) total_seconds=$((total_seconds + value)) ;;
    esac
done

printf 'Filamento consumido: %s g\n' "$filament"
printf 'Tiempo estimado: %s segundos\n' "$total_seconds"
printf 'G-code: %s\n' "$gcode_path"
