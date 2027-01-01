# shellcheck shell=bash
# The shell as a whole: the nodes no command goes to, views@1, no absent need,
# the bar's config warnings and no QML or router error.

check_shell() {
    local vw bad
    running shell probe weather privacy
    live views@1 privacy@1
    check '.absent == []' "a need is absent"
    vw=$(first views@1 || true)
    echo "views@1: $(jq -c "[.state.views | keys[]]" <<<"$vw" 2>&1 || echo "$vw")"
    jq -e '.state.views.clock.fits == ["bar"]' >/dev/null <<<"$vw" || flunk "views@1 does not list the clock's view"
    jq -e '.state.views.workspaces.fits == ["bar"]' >/dev/null <<<"$vw" || flunk "views@1 does not list the workspaces view"
    grep -q 'bar: nothing fills the entry "nothing-here"' <<<"$log" || flunk "no warning for the bar entry nothing fills"
    grep -q "designs.minimal.layout.bar replaces bar.entries" <<<"$log" || flunk "no config warning for the layout over bar.entries"
    bad=$(grep -E '\.(qml|js)(:[0-9]+(:[0-9]+)?:|\[[0-9]+:)|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|router: ' <<<"$log" | grep -v 'fonts\|FontLoader\|nothing fills the entry "nothing-here"' || true)
    [ -z "$bad" ] || {
        flunk "QML or router errors:"
        printf '%s\n' "$bad" >&2
    }
}
