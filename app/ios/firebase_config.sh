#!/bin/sh
# The "Firebase Config" build phase of the Runner target runs this on every
# build. It puts this machine's GoogleService-Info.plist into the app and
# registers the URL schemes sign-in needs, which it works out from that file.
#
# The file holds an API key and identifies the Firebase project, so it is
# git-ignored, every machine supplies its own copy, and nothing from it is
# written in the repo (docs/architecture.md, One-time setup). Without it the
# app still builds and runs, with Firebase not started: no sign-in and no
# typed or spoken answers, while the 1990 button, the emergency card, the
# tips and button-only assessments work (E1, E2, Q3).
#
# iOS comes back to the app from a sign-in page through a URL scheme, and the
# SDK that opens the page ends the app if the scheme it needs is not
# registered:
#   - phone sign-in, when Firebase Auth shows its reCAPTCHA page: the app id
#     as a scheme, "app-" and then GOOGLE_APP_ID with each ":" turned into
#     "-";
#   - Google sign-in: CLIENT_ID with its dot-separated parts in reverse order,
#     in lower case. The Google SDK works that scheme out from the client id
#     itself (GoogleSignIn-iOS 10.1.0, GIDSignInCallbackSchemes.m:62-67),
#     looks for it among the app's URL schemes, lower-cased too (35-46,
#     78-83), and when it is not there raises an exception that nothing in
#     the app can catch (GIDSignIn.m:791-801). It never reads
#     REVERSED_CLIENT_ID, which is that same scheme written out in the file.
#
# So for Google sign-in this script keeps one rule (E1, #150): it does not
# leave a file that has a CLIENT_ID in the app without that scheme registered.
#   - With a CLIENT_ID, it registers the scheme it works out from CLIENT_ID,
#     the way the SDK does. REVERSED_CLIENT_ID is only checked against it. If
#     it is there and is not that scheme, the file's two keys disagree, one
#     of them is wrong, and the build stops. If it is not there, the build
#     goes on and says so.
#   - With no CLIENT_ID, it registers nothing for Google and prints a
#     warning. The sign-in screen still offers Google, and a tap on it shows
#     the "not working right now" message while the app keeps running: the
#     app looks for the client id before it calls the SDK (#142, PR #151).
#     That is shown by unit tests, not on a phone. A REVERSED_CLIENT_ID with
#     no CLIENT_ID is not a file as the console is expected to write it, and
#     stops the build.
#   - The Firebase console is expected to write both keys once Google sign-in
#     is on and neither before, so a newer copy of the file is all that is
#     needed then. Nobody has confirmed that, and nothing here relies on it.
#
# Three things make the rule hold for a run that goes wrong, and they hold
# for the phone scheme as well:
#   - The file comes out of the app first and goes back in last, after its
#     schemes. A run that stops on the way, whatever stops it, leaves the app
#     without the file. If the file cannot be taken out, the run stops there,
#     and the app is as the build before left it.
#   - PlistBuddy reports success when it cannot save a file. So no change to
#     the built Info.plist is taken on trust: each is read back from the
#     file, and the build stops when it is not there.
#   - PlistBuddy does not print every value whole: it prints nothing for a
#     string of 4096 characters or more, and stops at a NUL character. The
#     app reads all of the value, so a scheme made from the part that was
#     printed is not the one the SDK looks for. Each value read is measured
#     against what plutil gives for it, and the build stops when they differ.
# What it does not cover: anything that changes the app after this phase,
# and a phone, where none of this has been run.
#
# firebase_config_test.sh, beside this file, runs this script on made-up
# files. Run it on a Mac after any change here: CI runs on Linux, where
# there is no PlistBuddy, so nothing else runs it.
set -eu

# Patterns, lengths and letter case by byte, whatever locale the build runs
# in. In a UTF-8 locale "[a-z]" also matches accented letters, which a URL
# scheme cannot have and which the SDK would lower-case differently from tr.
LC_ALL=C
export LC_ALL

config="${SRCROOT}/Runner/GoogleService-Info.plist"
app="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}"
info="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"
in_app="${app}/GoogleService-Info.plist"
# Marks the URL type this script adds, so it never touches another one.
url_type="lk.suwamaga.firebase-sign-in"
# Far more URL types than an app has. No loop below goes past it, so none
# can run for ever, whatever PlistBuddy answers.
most_url_types=100
newline='
'

# Reads from a plist. For a read, PlistBuddy's exit status can be trusted: it
# is not 0 when the entry is not there.
plist() {
  /usr/libexec/PlistBuddy -c "$1" "$2"
}

# Changes the built Info.plist. Neither PlistBuddy's exit status nor its
# output is used: it exits 0 when it cannot save, and what it prints names
# the entry. Whether the change is in the file is found by reading the file.
change() {
  /usr/libexec/PlistBuddy -c "$1" "$info" >/dev/null 2>&1 || true
}

# From here on, never print a value from either plist: build logs get pasted.

# Sets $found to whether key $1 is in the config, and $value to the string
# there, whole, or to nothing when the key is not there. Whole means with a
# line break it ends in, which "$(...)" alone would drop: the SDKs read the
# value as it is, so a scheme made from a trimmed one is not the scheme they
# look for. Stops the build when the value is not a string: the Google
# Sign-In plugin takes such a client id for none
# (GoogleSignInPlugin.swift:327-333). Stops it too when PlistBuddy did not
# print the whole value (see the top of this file).
read_string() {
  found=no
  value=""
  plist "Print :$1" "$config" >/dev/null 2>&1 || return 0
  found=yes
  if [ "$(/usr/bin/plutil -type "$1" "$config" 2>/dev/null || true)" != "string" ]; then
    echo "error: ios/Runner/GoogleService-Info.plist: $1 is not a string, so this is not a config file as the Firebase console writes it. Get the file again (docs/architecture.md, One-time setup)."
    exit 1
  fi
  value="$(plist "Print :$1" "$config" 2>/dev/null && printf x)" || value=""
  value="${value%x}"
  value="${value%"$newline"}"
  # plutil prints the value and a line break, and it prints all of the value.
  read_bytes="$(printf '%s\n' "$value" | wc -c)"
  whole_bytes="$(/usr/bin/plutil -extract "$1" raw -o - "$config" 2>/dev/null | wc -c)"
  if [ "$((read_bytes))" -ne "$((whole_bytes))" ]; then
    echo "error: ios/Runner/GoogleService-Info.plist: $1 could not be read whole: it has 4096 characters or more, or a character that ends a string for the tool that reads it. A URL scheme made from the part that was read would not be the one sign-in looks for, so the file is not put into the app. Get the file again (docs/architecture.md, One-time setup)."
    exit 1
  fi
}

lower_case() {
  printf '%s' "$1" | tr 'A-Z' 'a-z'
}

keys_disagree() {
  echo "error: ios/Runner/GoogleService-Info.plist: CLIENT_ID and REVERSED_CLIENT_ID disagree. REVERSED_CLIENT_ID has to be CLIENT_ID with its dot-separated parts in reverse order, and it is not, so one of the two is wrong and the file is not put into the app. Get the file again (docs/architecture.md, One-time setup)."
  exit 1
}

# Sets $count to how many URL types the built Info.plist has, and $ours to
# how many of them this script added.
count_url_types() {
  count=0
  ours=0
  while [ "$count" -lt "$most_url_types" ] &&
    plist "Print :CFBundleURLTypes:${count}" "$info" >/dev/null 2>&1; do
    name="$(plist "Print :CFBundleURLTypes:${count}:CFBundleURLName" "$info" 2>/dev/null || true)"
    if [ "$name" = "$url_type" ]; then
      ours=$((ours + 1))
    fi
    count=$((count + 1))
  done
}

# Whether entry $1 of the URL type this script adds is $2 in the built
# Info.plist.
is_written() {
  [ "$(plist "Print :CFBundleURLTypes:0:$1" "$info" 2>/dev/null || true)" = "$2" ]
}

# Take out what an earlier build put in. Xcode writes the built Info.plist
# again only when its source changes, so a second build finds the first
# one's URL type still there, and the config may have gone or changed since.
# The file goes first and comes back last (below), so a run that stops on the
# way leaves the app without it.
if ! rm -f "$in_app" 2>/dev/null || [ -e "$in_app" ]; then
  echo "error: the GoogleService-Info.plist an earlier build put into the app could not be removed, so the build stops before it changes anything there. Check that the build folder can be written, or clean the build."
  exit 1
fi
count_url_types
if [ "$count" -ge "$most_url_types" ]; then
  echo "error: the built Info.plist has ${most_url_types} URL types or more, and ios/firebase_config.sh goes through fewer, so it stops rather than miss one of its own."
  exit 1
fi
if [ "$ours" -gt 0 ]; then
  # From the last one down, so that taking one out moves none still to come.
  index="$count"
  while [ "$index" -gt 0 ]; do
    index=$((index - 1))
    name="$(plist "Print :CFBundleURLTypes:${index}:CFBundleURLName" "$info" 2>/dev/null || true)"
    if [ "$name" = "$url_type" ]; then
      change "Delete :CFBundleURLTypes:${index}"
    fi
  done
  count_url_types
  if [ "$ours" -gt 0 ]; then
    echo "error: the URL schemes an earlier build registered could not be taken out of the built Info.plist, so the build stops, with no GoogleService-Info.plist in the app. Check that the build folder can be written, or clean the build."
    exit 1
  fi
fi
# An empty list left behind does no harm, so this one is not read back.
if [ "$count" -eq 0 ] && plist "Print :CFBundleURLTypes" "$info" >/dev/null 2>&1; then
  change "Delete :CFBundleURLTypes"
fi

if [ ! -f "$config" ]; then
  echo "warning: no ios/Runner/GoogleService-Info.plist, so this build has no Firebase. docs/architecture.md, One-time setup, says how to get the file."
  exit 0
fi

read_string GOOGLE_APP_ID
if [ "$found" = no ]; then
  echo "error: ios/Runner/GoogleService-Info.plist has no GOOGLE_APP_ID, so it is not a Firebase config file. docs/architecture.md, One-time setup, says how to get one."
  exit 1
fi
# Checked before the scheme is made, on the value as it was read: "$(...)"
# below would drop a line break the value ends in, and Firebase would not.
case "$value" in
  *[!A-Za-z0-9.+:-]*)
    echo "error: ios/Runner/GoogleService-Info.plist gives a URL scheme with a character a scheme cannot have. Get the file again (docs/architecture.md, One-time setup)."
    exit 1
    ;;
esac
phone_scheme="app-$(printf '%s' "$value" | tr ':' '-')"

read_string CLIENT_ID
client_id="$value"
read_string REVERSED_CLIENT_ID
reversed_client_id="$value"

# An empty CLIENT_ID counts as none, as it does for the app
# (firebase_auth_service.dart, _hasGoogleClientId).
if [ -z "$client_id" ] && [ -n "$reversed_client_id" ]; then
  echo "error: ios/Runner/GoogleService-Info.plist has a REVERSED_CLIENT_ID and no CLIENT_ID (or an empty one). The Firebase console is expected to write both keys or neither, so this is not a file as it writes one, and it is not put into the app. Get the file again (docs/architecture.md, One-time setup)."
  exit 1
fi

# The scheme the Google SDK will look for: CLIENT_ID split at each ".", the
# parts in reverse order, joined with "." again, in lower case
# (GIDSignInCallbackSchemes.m:62-67). An empty part stays an empty part, as
# it does there.
google_scheme=""
if [ -n "$client_id" ]; then
  case "$client_id" in
    *[!A-Za-z0-9.+-]*)
      echo "error: ios/Runner/GoogleService-Info.plist: CLIENT_ID has a character a URL scheme cannot have (a space or a line break counts), so the scheme Google sign-in looks for, which REVERSED_CLIENT_ID is meant to hold, cannot be registered. Get the file again (docs/architecture.md, One-time setup)."
      exit 1
      ;;
  esac
  rest="$client_id"
  while :; do
    case "$rest" in
      *.*)
        google_scheme=".${rest%%.*}${google_scheme}"
        rest="${rest#*.}"
        ;;
      *)
        google_scheme="${rest}${google_scheme}"
        break
        ;;
    esac
  done
  google_scheme="$(lower_case "$google_scheme")"
fi

# REVERSED_CLIENT_ID, when it is there, has to be that scheme. Letter case
# aside, as the SDK compares schemes (GIDSignInCallbackSchemes.m:42, 66).
case "$reversed_client_id" in
  "") ;;
  *[!A-Za-z0-9.+-]*) keys_disagree ;;
  *) [ "$(lower_case "$reversed_client_id")" = "$google_scheme" ] || keys_disagree ;;
esac

plist "Print :CFBundleURLTypes" "$info" >/dev/null 2>&1 ||
  change "Add :CFBundleURLTypes array"
change "Add :CFBundleURLTypes:0 dict"
change "Add :CFBundleURLTypes:0:CFBundleURLName string ${url_type}"
change "Add :CFBundleURLTypes:0:CFBundleTypeRole string Editor"
change "Add :CFBundleURLTypes:0:CFBundleURLSchemes array"
for scheme in "$phone_scheme" "$google_scheme"; do
  if [ -n "$scheme" ]; then
    change "Add :CFBundleURLTypes:0:CFBundleURLSchemes: string ${scheme}"
  fi
done

# Read back what was just written, from the file: the URL type, each scheme
# in its place, and no scheme after them.
written=yes
is_written CFBundleURLName "$url_type" || written=no
index=0
for scheme in "$phone_scheme" "$google_scheme"; do
  if [ -n "$scheme" ]; then
    is_written "CFBundleURLSchemes:${index}" "$scheme" || written=no
    index=$((index + 1))
  fi
done
if plist "Print :CFBundleURLTypes:0:CFBundleURLSchemes:${index}" "$info" >/dev/null 2>&1; then
  written=no
fi
if [ "$written" = no ]; then
  echo "error: the URL schemes sign-in needs could not be written to the built Info.plist, so ios/Runner/GoogleService-Info.plist is not put into the app and the build stops. Check that the build folder can be written, or clean the build."
  exit 1
fi

# Last, once its schemes are in the built Info.plist: see "Take out" above.
if ! cp "$config" "$in_app" 2>/dev/null; then
  rm -f "$in_app" 2>/dev/null || true
  echo "error: ios/Runner/GoogleService-Info.plist could not be copied into the app, so the build stops. Check that the build folder can be written, or clean the build."
  exit 1
fi

if [ -z "$google_scheme" ]; then
  echo 'warning: ios/Runner/GoogleService-Info.plist has no CLIENT_ID, so this build has no Google sign-in. Its sign-in screen still offers Google: a tap on it shows the "not working right now" message and the app keeps running (#142; shown by unit tests, not on a phone). Sign in by mobile number. Once Google sign-in is on in the Firebase console, get the file again (docs/architecture.md, One-time setup).'
elif [ -z "$reversed_client_id" ]; then
  echo "note: ios/Runner/GoogleService-Info.plist has a CLIENT_ID and no REVERSED_CLIENT_ID. The URL scheme Google sign-in looks for was worked out from CLIENT_ID, the way the Google SDK works it out, and is registered, so the build goes on."
fi
