#!/bin/sh
# Starts the program that holds the model, and downloads Qwen the first time, checked and only put in place once whole.
set -eu
MODEL=/data/$MODEL_FILE

fetch() {
    until curl -fL --no-progress-meter --retry 5 -C - -o "$MODEL.part" "$MODEL_URL"; do
        # A download already whole cannot be resumed: its sum decides.
        if echo "$MODEL_SHA256  $MODEL.part" | sha256sum -c -s 2>/dev/null; then break; fi
        echo "The download of the model stopped. Trying again in 10 seconds."
        sleep 10
    done
}

get_model() {
    echo "Downloading the model, $MODEL_FILE. This happens once."
    while true; do
        fetch
        if echo "$MODEL_SHA256  $MODEL.part" | sha256sum -c -s; then
            mv "$MODEL.part" "$MODEL"
            echo "The model is downloaded."
            return
        fi
        echo "The file received is not the expected one. Starting again in 60 seconds."
        rm -f "$MODEL.part"
        sleep 60
    done
}

[ -f "$MODEL" ] || get_model &
exec ai "$MODEL" /data/readings --listen 0.0.0.0
