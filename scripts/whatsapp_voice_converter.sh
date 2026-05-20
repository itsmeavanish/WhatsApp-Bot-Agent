#!/bin/bash

# WhatsApp Voice Bubble Post-Processing Script
# Converts TTS audio output to native WhatsApp voice note format
# Usage: whatsapp_voice_converter.sh <input_file> [output_file]

INPUT_FILE="$1"
OUTPUT_FILE="${2:-output.ogg}"

# Validate input file exists
if [ ! -f "$INPUT_FILE" ]; then
    echo "Error: Input file '$INPUT_FILE' not found" >&2
    exit 1
fi

# Convert to WhatsApp voice note format using FFmpeg
# Requirements:
# - Codec: libopus
# - Bitrate: 64k
# - VBR: Enabled
# - Format: OGG container
ffmpeg -i "$INPUT_FILE" \
    -c:a libopus \
    -b:a 64k \
    -vbr on \
    -application voip \
    -frame_duration 20 \
    -packet_loss 0 \
    "$OUTPUT_FILE" \
    -y

# Check if conversion was successful
if [ $? -eq 0 ]; then
    echo "{\"success\": true, \"output_file\": \"$OUTPUT_FILE\", \"format\": \"ogg\", \"codec\": \"libopus\"}"
else
    echo "{\"success\": false, \"error\": \"FFmpeg conversion failed\"}" >&2
    exit 1
fi
