#!/bin/sh
# Runs firebase_config.sh, the "Firebase Config" build phase, on made-up
# config files, and checks what it prints and what it leaves in the built app.
#
#   sh app/ios/firebase_config_test.sh
#
# It needs a Mac (PlistBuddy and plutil), so CI, which runs on Linux, cannot
# run it: run it by hand after changing firebase_config.sh. It prints every
# case with the script's own output, then "All checks passed." with status 0,
# or how many checks failed with status 1.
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
set -u

buddy=/usr/libexec/PlistBuddy
if [ ! -x "$buddy" ] || [ ! -x /usr/bin/plutil ]; then
  echo "This test needs PlistBuddy and plutil, which only a Mac has."
  exit 1
fi

here="$(cd "$(dirname "$0")" && pwd)"
script="${here}/firebase_config.sh"
# A space in the path, as a person's folder may have one.
work="$(mktemp -d "${TMPDIR:-/tmp}/firebase config test.XXXXXX")"
trap 'rm -rf "$work"' EXIT

app_id='1:000:ios:made-up'
phone='app-1-000-ios-made-up'
client='123-abc.apps.example.test'
scheme='test.example.apps.123-abc'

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
  "$buddy" -c "Add :CFBundleIdentifier string lk.example.made-up" "$info" >/dev/null 2>&1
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

check() {
  checks=$((checks + 1))
  if [ "$2" != "$3" ]; then
    failed=$((failed + 1))
    echo "    FAILED: $1: expected \"$2\", got \"$3\""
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

# The output must hold none of these: values of the case's config file.
never_prints() {
  for secret in "$@"; do
    checks=$((checks + 1))
    if printf '%s' "$out" | grep -qiF -- "$secret"; then
      failed=$((failed + 1))
      echo "    FAILED: the output holds a value from the config file"
    fi
  done
}

# Runs the build phase as Xcode does, with the four build settings it reads,
# in a UTF-8 locale, where a careless "[a-z]" lets an accented letter through.
#
#   expect NAME STATUS FIRST-WORD SCHEMES IN-APP LOOKS-FOR
#
# SCHEMES is every URL scheme the built app should have afterwards, IN-APP
# whether the config file should be in it, and LOOKS-FOR the scheme the SDK
# would look for with that file: "" when the file has no client id, and
# words no scheme can equal when no scheme can be made from its client id,
# so that such a file in the app always fails the rule below.
expect() {
  cases=$((cases + 1))
  out="$(env -i PATH=/usr/bin:/bin LC_ALL=en_US.UTF-8 \
    SRCROOT="${dir}/src" TARGET_BUILD_DIR="${dir}/build" \
    UNLOCALIZED_RESOURCES_FOLDER_PATH=Runner.app \
    INFOPLIST_PATH=Runner.app/Info.plist \
    /bin/sh "$script" 2>&1)"
  status=$?
  now="$(registered)"
  there="$(in_app)"

  echo "--- ${cases}. $1"
  echo "    exit status: ${status}"
  if [ -z "$out" ]; then
    echo "    output: none"
  else
    printf '%s\n' "$out" | sed 's/^/    | /'
  fi
  echo "    URL schemes in the app: ${now:-none}"
  echo "    config file in the app: ${there}"

  check "exit status" "$2" "$status"
  check "lines of output" "$([ -z "$3" ] && echo 0 || echo 1)" "$(printf '%s' "$out" | grep -c '')"
  check "first word" "$3" "${out%% *}"
  check "URL schemes" "$4" "$now"
  check "config file in the app" "$5" "$there"
  never_prints "$app_id" "$phone"

  # The rule (#150), whatever else the case expects: a config file with a
  # client id is never in the app without the scheme the SDK looks for. The
  # SDK lower-cases the app's schemes before it compares (:42), so this does.
  checks=$((checks + 1))
  if [ "$there" = yes ] && [ -n "$6" ]; then
    case " $(printf '%s' "$now" | LC_ALL=C tr 'A-Z' 'a-z') " in
      *" $6 "*) ;;
      *)
        failed=$((failed + 1))
        echo "    FAILED: a client id is in the app and its URL scheme is not registered"
        ;;
    esac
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
never_prints "$client" "$scheme"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID test.example.apps.456-def)"
expect "A REVERSED_CLIENT_ID that is not CLIENT_ID reversed" 1 "error:" "" no "$scheme"
names_the_keys
never_prints "$client" "$scheme" "456-def"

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
expect "CLIENT_ID ends in a line break" 1 "error:" "" no "(none can be registered)"
names_the_keys
never_prints "$client" "$scheme"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID " ${client}")"
expect "CLIENT_ID starts with a space" 1 "error:" "" no "(none can be registered)"
never_prints "$client" "$scheme"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "123-abé.apps.example.test")"
expect "CLIENT_ID has an accented letter" 1 "error:" "" no "(none can be registered)"
never_prints "123-ab" "apps.example"

new_build
config "$(string GOOGLE_APP_ID "$app_id")" '<key>CLIENT_ID</key><integer>123</integer>'
expect "CLIENT_ID is a number, not a string" 1 "error:" "" no ""
says "CLIENT_ID is not a string"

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
names_the_keys
never_prints "$scheme"

# Builds that follow one another in the same folder, as Xcode's do.

new_build
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "A first build with both keys" 0 "" "$phone $scheme" yes "$scheme"
expect "The same build again: nothing is added twice" 0 "" "$phone $scheme" yes "$scheme"
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID 456-def.apps.example.test)" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "Then the keys disagree: the first build's file and schemes are gone" 1 "error:" "" no "test.example.apps.456-def"
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID 456-def.apps.example.test)"
expect "Then a new client id: its scheme, not the first one's" 0 "note:" "$phone test.example.apps.456-def" yes "test.example.apps.456-def"
no_config
expect "Then no config file: nothing is left" 0 "warning:" "" no ""

new_build
"$buddy" -c "Add :CFBundleURLTypes array" "$info"
"$buddy" -c "Add :CFBundleURLTypes:0 dict" "$info"
"$buddy" -c "Add :CFBundleURLTypes:0:CFBundleURLName string lk.example.other" "$info"
"$buddy" -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" "$info"
"$buddy" -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes: string made-up-other" "$info"
config "$(string GOOGLE_APP_ID "$app_id")" "$(string CLIENT_ID "$client")" \
  "$(string REVERSED_CLIENT_ID "$scheme")"
expect "A URL type of the app's own is kept" 0 "" "$phone $scheme made-up-other" yes "$scheme"
no_config
expect "And is still there when the config file goes" 0 "warning:" "made-up-other" no ""

echo
if [ "$failed" -eq 0 ]; then
  echo "All checks passed: ${cases} runs of firebase_config.sh, ${checks} checks."
  exit 0
fi
echo "${failed} of ${checks} checks failed, in ${cases} runs of firebase_config.sh."
exit 1
