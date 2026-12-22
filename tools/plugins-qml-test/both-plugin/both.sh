#!/bin/sh
# Sends its data ("d0"); each message from its look counts up ("d1", ...).
echo '{"type":"hello","name":"both","version":"0.1.0","api":"1.1"}'
n=0
echo '{"type":"state","data":{"label":"d0"}}'
while read -r message; do
    case $message in
    *'"type":"message"'*)
        echo "got $message" >&2
        n=$((n + 1))
        echo "{\"type\":\"state\",\"data\":{\"label\":\"d$n\"}}"
        ;;
    esac
done
