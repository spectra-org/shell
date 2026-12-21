#!/bin/sh
# The popout check's process plugin: one menu row; picking it turns the
# entry's text from "off" to "on" (and says so in its log).
echo '{"type":"hello","name":"pp","version":"0.1.0","api":"1"}'
echo '{"type":"state","text":"off"}'
echo '{"type":"menu","rows":[{"id":"on","label":"Turn on"}]}'
while read -r message; do
    case $message in
    *'"type":"open"'*) echo "opened" >&2 ;;
    *'"type":"pick"'*)
        echo "picked" >&2
        echo '{"type":"state","text":"on"}'
        ;;
    esac
done
