#!/usr/bin/env bash
# Store screenshots of Contacts, run on an emulator by .github/workflows/screenshots.yml:
#   bash scripts/screenshots.sh path/to/app.apk
# Adds made-up contacts to the phone (555-01xx numbers, which are reserved for fiction, and
# example.com addresses), some of them favorites, a few with birthdays in the coming weeks and
# one saved twice, then walks through the main screens and saves each one as a PNG in
# $RUNNER_TEMP/shots. Steps that don't work are skipped with a warning.
set -u
APK=$1
OUT=${RUNNER_TEMP:-/tmp}/shots
mkdir -p "$OUT"
DUMP=/sdcard/ui.xml
N=0

# Prints the centre of an on-screen element as "x y". Ways to name it:
#   find_node TEXT                    text or description is exactly TEXT (the first one)
#   find_node containing TEXT         text contains TEXT
#   find_node last TEXT               the last element that is exactly TEXT
#   find_node below ANCHOR TEXT       the first TEXT lower on screen than ANCHOR
# A screen that is still animating can make the dump fail, so it tries three times.
find_node() {
  local try
  for try in 1 2 3; do
    if adb shell uiautomator dump "$DUMP" > /dev/null 2>&1 && adb exec-out cat "$DUMP" > "$OUT/ui.xml" 2> /dev/null; then
      python3 - "$OUT/ui.xml" "$@" <<'PY' && return 0
import re, sys, xml.etree.ElementTree as ET
args = sys.argv[2:]
mode = args[0] if args[0] in ("containing", "last", "below") and len(args) > 1 else "exact"
if mode != "exact":
    args = args[1:]
try:
    nodes = list(ET.parse(sys.argv[1]).iter("node"))
except ET.ParseError:
    sys.exit(1)
def box(n):
    m = re.findall(r"\d+", n.get("bounds", ""))
    return tuple(map(int, m)) if len(m) == 4 else None
def named(n, t):
    return t in (n.get("text"), n.get("content-desc"))
hits = []
floor = -1
if mode == "below":
    anchor = next((box(n) for n in nodes if named(n, args[0]) and box(n)), None)
    if anchor is None:
        sys.exit(1)
    floor, args = anchor[3], args[1:]
for n in nodes:
    b = box(n)
    if not b or b[1] < floor:
        continue
    if (args[0] in (n.get("text") or "")) if mode == "containing" else named(n, args[0]):
        hits.append(b)
if not hits:
    sys.exit(1)
x1, y1, x2, y2 = hits[-1] if mode == "last" else hits[0]
print((x1 + x2) // 2, (y1 + y2) // 2)
PY
    fi
    sleep 1
  done
  return 1
}

# Scrolls down until find_node's arguments are on screen (up to eight swipes).
scroll_to() {
  local i
  for i in 1 2 3 4 5 6 7 8; do
    find_node "$@" > /dev/null && return 0
    adb shell input swipe 540 1700 540 900 400
    sleep 1
  done
  echo "::warning title=Screenshots::Couldn't find \"$*\" after scrolling."
  return 1
}

# Taps what find_node finds; says so either way.
tap() {
  local at
  if at=$(find_node "$@"); then
    adb shell input tap $at
    echo "Tapped: $*"
    return 0
  fi
  echo "::warning title=Screenshots::Couldn't find \"$*\" on screen; skipped that step."
  return 1
}

# Saves the screen as the next numbered picture, named after what it shows.
shot() {
  demo_mode # again each time: once at the start doesn't always stick
  sleep 1
  N=$((N + 1))
  local file
  file=$(printf '%s/%02d-%s.png' "$OUT" "$N" "$1")
  adb exec-out screencap -p > "$file"
  echo "Saved $(basename "$file")"
}

# A tidy status bar, as in store pictures: full battery and signal, no notification icons. The
# clock is left real, so it agrees with any time the app shows.
demo_mode() {
  adb shell settings put global sysui_demo_allowed 1
  adb shell am broadcast -a com.android.systemui.demo -e command enter > /dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false > /dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command network -e wifi show -e level 4 > /dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command network -e mobile show -e datatype none -e level 4 > /dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false > /dev/null
}

# Grants every runtime permission the app asks for, so no permission prompts get in the way.
grant_all() {
  for p in $(adb shell dumpsys package "$1" | sed -n '/requested permissions:/,/install permissions:/p' | grep -o 'android\.permission\.[A-Z_]*\|com\.android\.voicemail\.permission\.[A-Z_]*' | sort -u); do
    adb shell pm grant "$1" "$p" > /dev/null 2>&1 || true
  done
}

# Presses keys in order, each found by the label it shows (the last match, since a display above
# the keys can show the same text).
press() {
  local k
  for k in "$@"; do tap last "$k" > /dev/null || echo "::warning title=Screenshots::No key \"$k\"."; done
}
PKG=app.people.contacts

adb install "$APK" || { echo "::error::Couldn't install the APK."; exit 1; }
grant_all "$PKG"

# One made-up contact, saved on the phone: name, number, starred (1 for a favorite), then
# optionally email, company, job title and birthday (YYYY-MM-DD).
add_contact() {
  adb shell "content insert --uri content://com.android.contacts/raw_contacts --bind account_type:n: --bind account_name:n: --bind starred:i:$3"
  local id
  id=$(adb shell "content query --uri content://com.android.contacts/raw_contacts --projection _id --sort '_id DESC'" | head -1 | sed 's/.*_id=//' | tr -d '\r ')
  local data="content insert --uri content://com.android.contacts/data --bind raw_contact_id:i:$id"
  adb shell "$data --bind mimetype:s:vnd.android.cursor.item/name --bind data1:s:'$1'"
  adb shell "$data --bind mimetype:s:vnd.android.cursor.item/phone_v2 --bind data1:s:$2 --bind data2:i:2"
  [ -n "${4:-}" ] && adb shell "$data --bind mimetype:s:vnd.android.cursor.item/email_v2 --bind data1:s:$4 --bind data2:i:1"
  [ -n "${5:-}" ] && adb shell "$data --bind mimetype:s:vnd.android.cursor.item/organization --bind data1:s:'$5' --bind data4:s:'${6:-}'"
  [ -n "${7:-}" ] && adb shell "$data --bind mimetype:s:vnd.android.cursor.item/contact_event --bind data1:s:$7 --bind data2:i:3"
  return 0
}
# Birthdays a few days and weeks from now, so Highlights has some coming up.
bday() { echo "$1-$(date -d "+$2 days" +%m-%d)"; }
add_contact "Maya Chen" "+12025550142" 1 maya.chen@example.com "Northwind Studio" "Designer" "$(bday 1991 4)"
add_contact "Sam Rivera" "+12025550117" 1 sam@example.com "" "" ""
add_contact "Priya Patel" "+12025550188" 1 priya.patel@example.com "Lakeside Clinic" "Pediatrician" "$(bday 1988 19)"
add_contact "Mom" "+12025550101" 1 "" "" "" "$(bday 1962 11)"
add_contact "Jordan Lee" "+12025550156" 0 jordan.lee@example.com "Harbor Bikes" "Owner"
add_contact "Alex Morgan" "+12025550123" 0 alex.m@example.com
add_contact "Grace Kim" "+12025550164" 0 grace.kim@example.com "City Library" "Librarian"
add_contact "Theo Brooks" "+12025550179" 0
add_contact "Nina Alvarez" "+12025550135" 0 nina@example.com "" "" "$(bday 1995 26)"
add_contact "Dr. Owen Hart" "+12025550193" 0 "" "Hart Family Dental" "Dentist"
add_contact "Ben Carter" "+12025550148" 0 ben.carter@example.com
add_contact "Elena Rossi" "+12025550171" 0 elena@example.com "Rossi & Co." "Architect"
add_contact "Hannah Wu" "+12025550129" 0
add_contact "Leo Martin" "+12025550186" 0 leo.martin@example.com
add_contact "Olivia Grant" "+12025550152" 0 olivia.grant@example.com "Bright Path School" "Teacher"
# Saved twice, as happens, so Merge duplicates has something to show.
add_contact "Sam Rivera" "(202) 555-0117" 0 "" "" ""

adb shell am start -W -n "$PKG/.MainActivity" > /dev/null
sleep 8
shot contacts

if tap Highlights; then sleep 3; shot highlights; fi
if tap Organize; then sleep 3; shot organize
  if tap "Merge duplicates"; then sleep 3; shot merge; adb shell input keyevent KEYCODE_BACK; sleep 2; fi
fi

tap Contacts && sleep 2
if tap "Maya Chen"; then
  sleep 3
  shot contact
  if tap "Edit contact"; then
    sleep 3
    shot edit
    adb shell input keyevent KEYCODE_BACK
    sleep 2
  fi
  adb shell input keyevent KEYCODE_BACK
  sleep 2
fi

if tap "Search contacts"; then
  sleep 2
  adb shell input text "ri"
  sleep 3
  adb shell input keyevent KEYCODE_BACK   # the keyboard
  sleep 1
  shot search
  adb shell input keyevent KEYCODE_BACK
  sleep 2
fi

adb shell cmd uimode night yes
sleep 3
adb shell am force-stop "$PKG"
adb shell am start -W -n "$PKG/.MainActivity" > /dev/null
sleep 3
tap Contacts && sleep 3
shot contacts-dark
adb shell cmd uimode night no

ls -la "$OUT"/*.png
