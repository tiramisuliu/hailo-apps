#!/usr/bin/env bash
# batch_detect.sh — Run object detection on all images/videos in subfolders.
#
# Usage:
#   batch_detect.sh <input_folder> [output_folder]
#
# Arguments:
#   input_folder   Path to a folder whose immediate subfolders each contain
#                  images and/or videos to process.
#   output_folder  (Optional) Destination for results. Defaults to ./output/
#                  relative to the directory where this script is executed.
#
# Each subfolder gets a matching subdirectory inside the output folder so that
# results from different batches stay separate.

set -euo pipefail

# Absolute path to the object detection script (resolved from this file's location)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OBJECT_DETECTION_SCRIPT="$SCRIPT_DIR/object_detection.py"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

usage() {
    echo "Usage: $(basename "$0") <input_folder> [output_folder]"
    echo ""
    echo "  input_folder   Folder containing subfolders of images/videos"
    echo "  output_folder  Optional output folder (default: ./output/)"
    exit 1
}

is_image() {
    local ext
    ext="${1##*.}"
    ext="${ext,,}"  # to lowercase
    case "$ext" in
        jpg|jpeg|png|bmp|tiff|tif|webp) return 0 ;;
        *) return 1 ;;
    esac
}

is_video() {
    local ext
    ext="${1##*.}"
    ext="${ext,,}"  # to lowercase
    case "$ext" in
        mp4|avi|mov|mkv|wmv|flv|webm|m4v) return 0 ;;
        *) return 1 ;;
    esac
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------

if [[ $# -lt 1 ]]; then
    usage
fi

INPUT_FOLDER="$(realpath "$1")"
if [[ ! -d "$INPUT_FOLDER" ]]; then
    echo "Error: input folder '$INPUT_FOLDER' does not exist or is not a directory." >&2
    exit 1
fi

# Output folder: use provided path (resolved to absolute) or fall back to
# ./output/ relative to the caller's current working directory.
if [[ $# -ge 2 ]]; then
    OUTPUT_FOLDER="$(realpath -m "$2")"
else
    OUTPUT_FOLDER="$(realpath -m "$(pwd)/output")"
fi

mkdir -p "$OUTPUT_FOLDER"

echo "Input folder:  $INPUT_FOLDER"
echo "Output folder: $OUTPUT_FOLDER"
echo ""

# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

subfolder_count=0
file_count=0

while IFS= read -r -d '' subfolder; do
    subfolder_name="$(basename "$subfolder")"
    subfolder_output="$OUTPUT_FOLDER/$subfolder_name"
    mkdir -p "$subfolder_output"

    echo "==> Subfolder: $subfolder_name"
    subfolder_count=$(( subfolder_count + 1 ))
    found_in_subfolder=0

    while IFS= read -r -d '' file; do
        filename="$(basename "$file")"

        if is_image "$file" || is_video "$file"; then
            echo "    Processing: $filename"
            found_in_subfolder=$(( found_in_subfolder + 1 ))
            file_count=$(( file_count + 1 ))

            "$OBJECT_DETECTION_SCRIPT" \
                --input         "$file" \
                --output-dir    "$subfolder_output" \
                --json-output \
                --headless \
                --save-output \
                --track \
                --draw-trail \
                --retain-original-file-name
        fi
    done < <(find "$subfolder" -maxdepth 1 -type f -print0 | sort -z)

    if [[ $found_in_subfolder -eq 0 ]]; then
        echo "    (no supported images or videos found)"
    else
        echo "    Processed $found_in_subfolder file(s) -> $subfolder_output"
    fi
    echo ""

done < <(find "$INPUT_FOLDER" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)

if [[ $subfolder_count -eq 0 ]]; then
    echo "No subfolders found in '$INPUT_FOLDER'."
else
    echo "Done. Processed $file_count file(s) across $subfolder_count subfolder(s)."
    echo "Results saved to: $OUTPUT_FOLDER"
fi
