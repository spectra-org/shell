#!/usr/bin/env bash
# A fake Hyprland request socket for focus.sh, one request per
# connection (socat ... fork SYSTEM): logs the request to $HYPR_LOG and
# answers j/clients with two windows, a kitty and a "firefox" one whose pid
# is the fake player's ($PLAYER_PID_FILE), so only a pid match finds it.
req=""
IFS= read -r -t 0.3 -N 4096 req || true
printf '%s\n' "$req" >>"$HYPR_LOG"
case $req in
j/clients)
    pid=$(cat "$PLAYER_PID_FILE" 2>/dev/null || echo 0)
    printf '[{"address":"0x1001","pid":1,"class":"kitty","initialClass":"kitty","mapped":true,"hidden":false,"monitor":0,"workspace":{"id":1,"name":"1"},"focusHistoryID":0},'
    printf '{"address":"0xbeef","pid":%s,"class":"firefox","initialClass":"firefox","mapped":true,"hidden":false,"monitor":0,"workspace":{"id":3,"name":"3"},"focusHistoryID":1}]' "$pid"
    ;;
j/activeworkspace) printf '{"id":1,"name":"1"}' ;;
dispatch*) printf 'ok' ;;
*) printf '[]' ;;
esac
