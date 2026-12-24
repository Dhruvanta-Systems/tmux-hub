#!/usr/bin/env bash
# Regression test: a forged mouse report must never execute code (bash arithmetic injection).
# Feeds read_action() from the script under test a report whose row is PIPESTATUS[$(touch PLANT)0] (a set array, so it fires even under set -u), then
# evaluates it the way the menu does. Control: the same test against a copy with the row check
# removed MUST fire, or this test proves nothing.   Usage: forged-click.sh path/to/tmux-hub
set -uo pipefail
SCRIPT="${1:?usage: forged-click.sh path/to/tmux-hub}"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
# shellcheck disable=SC1090,SC2034  # sourcing the function under test is the point
probe() {  # $1 = file holding read_action(); prints the CLICK it produced; plant appears if code ran
  ( cd "$W" && source "$1" && NAMES=(a b) &&
    read_action 1 < <(printf '\033[<0;1;PIPESTATUS[$(touch plant)0]M') &&
    { [ -z "$CLICK" ] || : $(( CLICK - 7 + 1 )); }; printf '%s' "$CLICK" ) 2>/dev/null
}
sed -n '/^read_action() {/,/^}/p' "$SCRIPT" > "$W/fixed.sh"
grep -q 'read_action' "$W/fixed.sh" || { echo "FAIL: read_action() not found in $SCRIPT"; exit 1; }
sed 's/ \&\& \[\[ "\$y" =~ ^\[0-9\]{1,4}\$ \]\]//; s/CLICK=\$((10#\$y))/CLICK="$y"/' "$W/fixed.sh" > "$W/planted.sh"
cmp -s "$W/fixed.sh" "$W/planted.sh" && { echo "FAIL: could not plant (row check not found)"; exit 1; }
rm -f "$W/plant"; probe "$W/planted.sh" >/dev/null
[ -e "$W/plant" ] || { echo "FAIL: control did not fire, so the test cannot see the defect"; exit 1; }
rm -f "$W/plant"; got=$(probe "$W/fixed.sh")
[ -e "$W/plant" ] && { echo "FAIL: forged report executed code"; exit 1; }
[ -z "$got" ] || { echo "FAIL: forged report produced CLICK=$got"; exit 1; }
ok=$( cd "$W" && source "$W/fixed.sh" && read_action 1 < <(printf '\033[<0;5;7M') && printf '%s' "$CLICK" )
[ "$ok" = 7 ] || { echo "FAIL: a real click on row 7 gave CLICK=$ok"; exit 1; }
echo "PASS: control fired, forged report refused, real click read as row 7"
