#!/usr/bin/env sh
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo_root=$(CDPATH= cd -- "$script_dir/../.." && pwd)
samples_dir="$repo_root/docs/samples"
cube_path="$samples_dir/cube.stl"
generator_path="$samples_dir/generate-cube.js"
profile_path="$script_dir/profiles/default.ini"
output_dir="$script_dir/output"
gcode_path="$output_dir/cube.gcode"
image_name="meshslicer-slicer:poc"

if [ ! -f "$cube_path" ]; then
    node "$generator_path"
fi

mkdir -p "$output_dir"
docker build --tag "$image_name" --file "$script_dir/Dockerfile" "$script_dir"

docker run --rm \
    --mount "type=bind,source=$samples_dir,target=/data/input,readonly" \
    --mount "type=bind,source=$output_dir,target=/data/output" \
    --mount "type=bind,source=$profile_path,target=/profiles/default.ini,readonly" \
    "$image_name" \
    prusa-slicer --load /profiles/default.ini --export-gcode \
    --output /data/output/cube.gcode /data/input/cube.stl

if [ ! -f "$gcode_path" ]; then
    printf '%s\n' "No se generó cube.gcode." >&2
    exit 1
fi

filament=$(sed -nE 's/^; filament used \[g\] = *([0-9]+([.][0-9]+)?).*$/\1/p' "$gcode_path" | tail -n 1)
if [ -z "$filament" ]; then
    filament_volume=$(sed -nE 's/^; filament used \[cm3\] = *([0-9]+([.][0-9]+)?).*$/\1/p' "$gcode_path" | tail -n 1)
    filament_density=$(sed -nE 's/^filament_density = *([0-9]+([.][0-9]+)?).*$/\1/p' "$profile_path" | tail -n 1)
    if [ -n "$filament_volume" ] && [ -n "$filament_density" ]; then
        filament=$(LC_ALL=C awk -v volume="$filament_volume" -v density="$filament_density" \
            'BEGIN { if (density > 0) printf "%.2f", volume * density }')
    fi
fi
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
