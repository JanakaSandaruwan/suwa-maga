#!/bin/sh
# Runs firebase_config.sh, the "Firebase Config" build phase, on made-up
# config files, and checks what it prints and what it leaves in the built app.
#
#   sh app/ios/firebase_config_test.sh
#   sh app/ios/firebase_config_test.sh <another copy of firebase_config.sh>
#
# The second form tests the copy named, which is how to see that a change
# that breaks the script makes a check here fail.
#
# It needs a Mac (PlistBuddy and plutil), so CI, which runs on Linux, cannot
# run it: run it by hand after changing firebase_config.sh. It prints every
# case with the first lines of the script's own output, then "All checks
# passed", with how many runs and checks, and status 0; or how many checks
# failed, and status 1.
#
# Every value here is made up and looks it. The files are written in a
# temporary folder that is removed at the end; nothing under ios/Runner/ is
# read or written, so no build picks one of them up.
#
# What each case expects is written out by hand, not worked out by the code
# under test. "Looks for" is the URL scheme the Google SDK would look for
# with that file in the app: the client id split at each ".", the parts in
# reverse order, in lower case (GoogleSignIn-iOS 10.1.0,
# GIDSignInCallbackSchemes.m:62-67).
#
# Every run is also checked for the values it was given: no piece of the
# case's config file, and no URL scheme the built app had before the run, may
# be in what the script prints.
set -u

buddy=/usr/libexec/PlistBuddy
if [ ! -x "$buddy" ] || [ ! -x /usr/bin/plutil ]; then
  echo "This test needs PlistBuddy and plutil, which only a Mac has."
  exit 1
fi

here="$(cd "$(dirname "$0")" && pwd)"
script="${1:-${here}/firebase_config.sh}"
if [ ! -f "$script" ]; then
  echo "No script to test at ${script}."
  exit 1
fi
# A space in the path, as a person's folder may have one.
work="$(mktemp -d "${TMPDIR:-/tmp}/firebase config test.XXXXXX")"
# Some cases take the write permission off a folder: give it back first.
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT

# Seconds one run of the script may take. A run takes well under one; a
# script that never ends is stopped here and fails its case.
limit=20

app_id='1:000:ios:made-up'
phone='app-1-000-ios-made-up'
client='123-abc.apps.example.test'
scheme='test.example.apps.123-abc'
other_client='456-def.apps.example.test'
other_scheme='test.example.apps.456-def'
# PlistBuddy prints a string of up to 4095 characters and an empty line for a
# longer one, so these two sit on either side of what it can read.
long_4095="$(printf '%04095d' 0)"
long_4096="$(printf '%04096d' 0)"
# For a client id no URL scheme can be made from: no scheme equals this.
no_scheme='(none can be registered)'

cases=0
checks=0
failed=0
dir=""
info=""
out=""
status=0

# A fresh build folder, with the built Info.plist a build has by the time the
# phase runs, and no config file.
new_build() {
  dir="${work}/build $((cases + 1))"
  mkdir -p "${dir}/src/Runner" "${dir}/build/Runner.app"
  info="${dir}/build/Runner.app/Info.plist"
  "$buddy" -c "Add :CFBundleIdentifier string lk.example.app" "$info" >/dev/null 2>&1
}

string() {
  printf '<key>%s</key><string>%s</string>' "$1" "$2"
}

# Writes the made-up config file from the entries given.
config() {
  {
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<plist version="1.0">' '<dict>'
    printf '%s\n' "$@"
    printf '%s\n' '</dict>' '</plist>'
  } >"${dir}/src/Runner/GoogleService-Info.plist"
}

no_config() {
  rm -f "${dir}/src/Runner/GoogleService-Info.plist"
}

# Turns the made-up config file into a binary plist, where it stands.
binary() {
  /usr/bin/plutil -convert binary1 "${dir}/src/Runner/GoogleService-Info.plist"
}

# The values a run could print and must not: those of the config file as it
# is now, and the URL schemes the built app has now. Cut at each ".", ":",
# space and line break, every piece of five characters or more, one a line.
# None of them is a word of the script's messages, so any of them in the
# output is a value from one of the two plists.
pieces() {
  made_up="${dir}/src/Runner/GoogleService-Info.plist"
  {
    if [ -f "$made_up" ]; then
      for key in GOOGLE_APP_ID CLIENT_ID REVERSED_CLIENT_ID; do
        /usr/bin/plutil -extract "$key" raw -o - "$made_up" 2>/dev/null
      done
    fi
    registered
    echo
  } | LC_ALL=C tr -d '\000' | LC_ALL=C tr '.: \t' '\n\n\n\n' | LC_ALL=C awk 'length($0) >= 5' | sort -u
}

# Every URL scheme of the built app, of every URL type, which is where the
# SDK looks (GIDSignInCallbackSchemes.m:35-46).
registered() {
  found=""
  t=0
  while "$buddy" -c "Print :CFBundleURLTypes:${t}" "$info" >/dev/null 2>&1; do
    s=0
    while one="$("$buddy" -c "Print :CFBundleURLTypes:${t}:CFBundleURLSchemes:${s}" "$info" 2>/dev/null)"; do
      found="${found}${found:+ }${one}"
      s=$((s + 1))
    done
    t=$((t + 1))
  done
  printf '%s' "$found"
}

in_app() {
  if [ -f "${dir}/build/Runner.app/GoogleService-Info.plist" ]; then
    printf yes
  else
    printf no
  fi
}

# The first 100 characters of a line that may be thousands long.
short() {
  if [ "${#1}" -gt 100 ]; then
    printf '%s... (%s characters)' "$(printf '%s' "$1" | cut -c1-100)" "${#1}"
  else
    printf '%s' "$1"
  fi
}

check() {
  checks=$((checks + 1))
  if [ "$2" != "$3" ]; then
    failed=$((failed + 1))
    echo "    FAILED: $1: expected \"$(short "$2")\", got \"$(short "$3")\""
  fi
}

says() {
  checks=$((checks + 1))
  case "$out" in
    *"$1"*) ;;
    *)
      failed=$((failed + 1))
      echo "    FAILED: the output does not say \"$1\""
      ;;
  esac
}

# Runs the build phase as Xcode does, with the four build settings it reads,
# in a UTF-8 locale, where a careless "[a-z]" lets an accented letter through.
#
#   expect NAME STATUS FIRST-WORD SCHEMES IN-APP LOOKS-FOR
#
# SCHEMES is every URL scheme the built app should have afterwards, IN-APP
# whether a config file should be in it, and LOOKS-FOR the scheme the SDK
# would look for with the case's file in the app: "" when the file has no
# client id, and $no_scheme when no scheme can be made from its client id, so
# that such a file in the app always fails the rule below.
expect() {
  cases=$((cases + 1))
  values="$(pieces)"
  env -i PATH=/usr/bin:/bin LC_ALL=en_US.UTF-8 \
    SRCROOT="${dir}/src" TARGET_BUILD_DIR="${dir}/build" \
    UNLOCALIZED_RESOURCES_FOLDER_PATH=Runner.app \
    INFOPLIST_PATH=Runner.app/Info.plist \
    /bin/sh "$script" >"${work}/output" 2>&1 &
  run=$!
  (
    sleep "$limit"
    kill -9 "$run"
  ) >/dev/null 2>&1 &
  watch=$!
  wait "$run" 2>/dev/null
  status=$?
  kill "$watch" >/dev/null 2>&1
  wait "$watch" 2>/dev/null
  out="$(cat "${work}/output")"
  lines="$(printf '%s' "$out" | grep -c '')"
  now="$(registered)"
  there="$(in_app)"

  echo "--- ${cases}. $1"
  echo "    exit status: ${status}"
  if [ -z "$out" ]; then
    echo "    output: none"
  else
    printf '%s\n' "$out" | sed -n '1,3p' | sed 's/^/    | /'
    if [ "$lines" -gt 3 ]; then
      echo "    | ... ($((lines - 3)) more lines)"
    fi
  fi
  echo "    URL schemes in the app: $(short "${now:-none}")"
  echo "    config file in the app: ${there}"

  check "exit status" "$2" "$status"
  check "lines of output" "$([ -z "$3" ] && echo 0 || echo 1)" "$lines"
  check "first word" "$3" "${out%% *}"
  check "URL schemes" "$4" "$now"
  check "config file in the app" "$5" "$there"

  # No value of the case's config file, and no URL scheme the app had, is in
  # the output, in any letter case.
  for piece in $values; do
    checks=$((checks + 1))
    if printf '%s' "$out" | grep -qiF -- "$piece"; then
      failed=$((failed + 1))
      echo "    FAILED: the output holds a value from a plist"
    fi
  done

  # The rule (#150), whatever else the case expects: a config file with a
  # client id is never in the app without the scheme the SDK looks for. The
  # SDK lower-cases the app's schemes before it compares (:42), so this does.
  if [ -n "$6" ]; then
    checks=$((checks + 1))
    if [ "$there" = yes ]; then
      case " $(printf '%s' "$now" | LC_ALL=C tr 'A-Z' 'a-z') " in
        *" $6 "*) ;;
        *)
          failed=$((failed + 1))
          echo "    FAILED: a client id is in the app and its URL scheme is not registered"
          ;;
      esac
    fi
  fi
}

# An error names the file and the two keys.
names_the_keys() {
  says "ios/Runner/GoogleService-Info.plist"
  says "CLIENT_ID"
  says "REVERSED_CLIENT_ID"
}

# What the issue's "Done when" lists.

new_build
expect "No config file" 0 "warning:" "" no ""
checks=$((checks + 1))
if "$buddy" -c "Print :CFBundleURLTypes" "$info" >/dev/null 2>&1; then
  failed=$((failed + 1))
  echo "    FAILED: the built Info.plist has a CFBundleURLTypes key"
fi

new_build
config "$(string GOOGLE_APP_ID "$app_id")"
expect "Neither CLIENT_ID nor REVERSED_CLIENT_ID" 0 "warning:" "$phone" yes ""
says "has no CLIENT_ID"
says '"not working right now" message and the app keeps running'
says "shown by unit tests, not on a phone"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "CLIENT_ID and a matching REVERSED_CLIENT_ID" 0 "" "$phone $scheme" yes "$scheme"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")"
expect "CLIENT_ID and no REVERSED_CLIENT_ID" 0 "note:" "$phone $scheme" yes "$scheme"
names_the_keys

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$other_scheme")"
expect "A REVERSED_CLIENT_ID that is not CLIENT_ID reversed" 1 "error:" "" no "$scheme"
names_the_keys
says "disagree"

# How the SDK works the scheme out and compares it.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID 123-ABC.Apps.Example.Test)" \
  "$(string REVERSED_CLIENT_ID Test.Example.Apps.123-ABC)"
expect "Capital letters in both keys: registered in lower case" 0 "" "$phone $scheme" yes "$scheme"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID 123-abc..example.)"
expect "Empty parts in CLIENT_ID stay empty parts" 0 "note:" "$phone .example..123-abc" yes ".example..123-abc"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "${scheme}.more")"
expect "A REVERSED_CLIENT_ID that only starts like CLIENT_ID reversed" 1 "error:" "" no "$scheme"
names_the_keys

# A client id no URL scheme can be made from. The app would still take each
# of these for a client id, so the build has to stop.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "${client}
")" "$(string REVERSED_CLIENT_ID "$scheme")"
expect "CLIENT_ID ends in a line break" 1 "error:" "" no "$no_scheme"
names_the_keys
says "CLIENT_ID has a character a URL scheme cannot have"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID " ${client}")"
expect "CLIENT_ID starts with a space" 1 "error:" "" no "$no_scheme"
says "CLIENT_ID has a character a URL scheme cannot have"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "123-abé.apps.example.test")"
expect "CLIENT_ID has an accented letter" 1 "error:" "" no "$no_scheme"
says "CLIENT_ID has a character a URL scheme cannot have"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" '<key>CLIENT_ID</key><integer>24680</integer>'
expect "CLIENT_ID is a number, not a string" 1 "error:" "" no ""
says "CLIENT_ID is not a string"

# A value the script's tools do not read whole. The app reads all of it, so a
# scheme made from the part that was read is not the one the SDK looks for.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$long_4095")"
expect "A CLIENT_ID of 4095 characters is read whole" 0 "note:" "$phone $long_4095" yes "$long_4095"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$long_4096")"
expect "A CLIENT_ID of 4096 characters is not: the build stops" 1 "error:" "" no "$long_4096"
says "CLIENT_ID could not be read whole"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "${client}&#0;")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "CLIENT_ID ends in a NUL character" 1 "error:" "" no "$no_scheme"
says "CLIENT_ID could not be read whole"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "&#0;${client}")"
expect "CLIENT_ID starts with a NUL character" 1 "error:" "" no "$no_scheme"
says "CLIENT_ID could not be read whole"

# The same from a binary plist, the other form a plist file can have.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
binary
expect "A binary plist with both keys" 0 "" "$phone $scheme" yes "$scheme"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "${client}&#0;")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
binary
expect "A binary plist whose CLIENT_ID ends in a NUL character" 1 "error:" "" no "$no_scheme"
says "CLIENT_ID could not be read whole"

# Files with one key of the two, or an empty one.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "")"
expect "An empty CLIENT_ID counts as none" 0 "warning:" "$phone" yes ""

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "   ")"
expect "A CLIENT_ID of spaces only" 1 "error:" "" no ""

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string REVERSED_CLIENT_ID "$scheme")"
expect "REVERSED_CLIENT_ID and no CLIENT_ID" 1 "error:" "" no ""
says "ios/Runner/GoogleService-Info.plist has a REVERSED_CLIENT_ID and no CLIENT_ID"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "REVERSED_CLIENT_ID and an empty CLIENT_ID" 1 "error:" "" no ""
says "ios/Runner/GoogleService-Info.plist has a REVERSED_CLIENT_ID and no CLIENT_ID"

# REVERSED_CLIENT_ID is checked as strictly as CLIENT_ID is.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID 24680)" \
  '<key>REVERSED_CLIENT_ID</key><integer>24680</integer>'
expect "REVERSED_CLIENT_ID is a number that reads like the scheme" 1 "error:" "" no "24680"
says "REVERSED_CLIENT_ID is not a string"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "${scheme}
")"
expect "REVERSED_CLIENT_ID is the scheme and a line break" 1 "error:" "" no "$scheme"
says "disagree"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "${scheme} ")"
expect "REVERSED_CLIENT_ID is the scheme and a space" 1 "error:" "" no "$scheme"
says "disagree"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "${scheme}&#0;")"
expect "REVERSED_CLIENT_ID is the scheme and a NUL character" 1 "error:" "" no "$scheme"
says "REVERSED_CLIENT_ID could not be read whole"

# The app id, which the phone sign-in scheme is made from.

new_build
config "$(string CLIENT_ID "$client")" "$(string REVERSED_CLIENT_ID "$scheme")"
expect "No GOOGLE_APP_ID" 1 "error:" "" no "$scheme"
says "has no GOOGLE_APP_ID"

new_build
config "$(string GOOGLE_APP_ID "1:000:ios:made-up twice")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "A GOOGLE_APP_ID with a space" 1 "error:" "" no "$scheme"
says "a URL scheme with a character a scheme cannot have"

new_build
config "$(string GOOGLE_APP_ID "${app_id}
")" "$(string CLIENT_ID "$client")" "$(string REVERSED_CLIENT_ID "$scheme")"
expect "GOOGLE_APP_ID ends in a line break" 1 "error:" "" no "$scheme"
says "a URL scheme with a character a scheme cannot have"

new_build
config '<key>GOOGLE_APP_ID</key><integer>13579</integer>' "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "GOOGLE_APP_ID is a number, not a string" 1 "error:" "" no "$scheme"
says "GOOGLE_APP_ID is not a string"

new_build
config "$(string GOOGLE_APP_ID "${app_id}&#0;")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "GOOGLE_APP_ID ends in a NUL character" 1 "error:" "" no "$scheme"
says "GOOGLE_APP_ID could not be read whole"

new_build
config "$(string GOOGLE_APP_ID "$long_4096")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "A GOOGLE_APP_ID of 4096 characters" 1 "error:" "" no "$scheme"
says "GOOGLE_APP_ID could not be read whole"

# Builds that follow one another in the same folder, as Xcode's do.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "A first build with both keys" 0 "" "$phone $scheme" yes "$scheme"
expect "The same build again: nothing is added twice" 0 "" "$phone $scheme" yes "$scheme"
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$other_client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "Then the keys disagree: the first build's file and schemes are gone" 1 "error:" "" no "$other_scheme"
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$other_client")"
expect "Then a new client id: its scheme, not the first one's" 0 "note:" "$phone $other_scheme" yes "$other_scheme"
no_config
expect "Then no config file: nothing is left" 0 "warning:" "" no ""

new_build
"$buddy" -c "Add :CFBundleURLTypes array" "$info"
"$buddy" -c "Add :CFBundleURLTypes:0 dict" "$info"
"$buddy" -c "Add :CFBundleURLTypes:0:CFBundleURLName string lk.example.other" "$info"
"$buddy" -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" "$info"
"$buddy" -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes: string other-scheme" "$info"
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "A URL type of the app's own is kept" 0 "" "$phone $scheme other-scheme" yes "$scheme"
no_config
expect "And is still there when the config file goes" 0 "warning:" "other-scheme" no ""

# A built app the script cannot write to. PlistBuddy reports success when it
# cannot save, so the script has to notice by reading back what it wrote.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
chmod 444 "$info"
expect "A built Info.plist that cannot be written: the build stops" 1 "error:" "" no "$scheme"
says "could not be written to the built Info.plist"
chmod 644 "$info"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "A good build first" 0 "" "$phone $scheme" yes "$scheme"
chmod 444 "$info"
expect "Then the Info.plist cannot be written: the run ends, and the file is out of the app" 1 "error:" "$phone $scheme" no "$scheme"
says "could not be taken out of the built Info.plist"
chmod 644 "$info"
expect "Then it can be written again: as the first build" 0 "" "$phone $scheme" yes "$scheme"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "A good build first" 0 "" "$phone $scheme" yes "$scheme"
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$other_client")"
chmod 555 "${dir}/build/Runner.app"
# What stays in the app is the first build's file, with the first build's
# schemes, so the scheme to look for here is the first client id's.
expect "Then the app folder cannot be written: the run stops before it changes anything" 1 "error:" "$phone $scheme" yes "$scheme"
says "could not be removed"
chmod 755 "${dir}/build/Runner.app"

# A first build into such a folder. PlistBuddy writes the Info.plist where it
# stands, so the schemes go in, and then the file cannot be put beside it.
new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
chmod 555 "${dir}/build/Runner.app"
expect "The file cannot be copied into the app: the build stops" 1 "error:" "$phone $scheme" no "$scheme"
says "could not be copied into the app"
chmod 755 "${dir}/build/Runner.app"

# The script goes through 100 URL types and no more, so that none of its
# loops can run for ever. Here the app has 100 of its own, and then one of
# the script's from an earlier build, which it would not get to: it stops.
new_build
{
  printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<plist version="1.0">' '<dict>'
  printf '%s\n' '<key>CFBundleIdentifier</key><string>lk.example.app</string>'
  printf '%s\n' '<key>CFBundleURLTypes</key>' '<array>'
  n=0
  while [ "$n" -lt 100 ]; do
    printf '%s\n' '<dict><key>CFBundleURLName</key><string>lk.example.other</string></dict>'
    n=$((n + 1))
  done
  printf '%s' '<dict><key>CFBundleURLName</key><string>lk.suwamaga.firebase-sign-in</string>'
  printf '%s\n' '<key>CFBundleURLSchemes</key><array><string>stale-scheme</string></array></dict>'
  printf '%s\n' '</array>' '</dict>' '</plist>'
} >"$info"
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "More URL types than the script goes through: the build stops" 1 "error:" "stale-scheme" no "$scheme"
says "100 URL types or more"

echo
if [ "$failed" -eq 0 ]; then
  echo "All checks passed: ${cases} runs of firebase_config.sh, ${checks} checks."
  exit 0
fi
echo "${failed} of ${checks} checks failed, in ${cases} runs of firebase_config.sh."
exit 1
