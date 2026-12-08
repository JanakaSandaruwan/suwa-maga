#!/bin/sh
# The "Firebase Config" build phase of the Runner target runs this on every
# build. It puts this machine's GoogleService-Info.plist into the app and
# registers the URL schemes sign-in needs, which it reads from that file.
#
# The file holds an API key and identifies the Firebase project, so it is
# git-ignored, every machine supplies its own copy, and nothing from it is
# written in the repo (docs/architecture.md, One-time setup). Without it the
# app still builds and runs, with Firebase not started: no sign-in and no
# typed or spoken answers, while the 1990 button, the emergency card, the
# tips and button-only assessments work (E1, E2, Q3).
#
# iOS comes back to the app from a sign-in page through a URL scheme, and
# Firebase Auth stops the app if the scheme it needs is not registered:
#   - phone sign-in, when it shows its reCAPTCHA page: the app id as a scheme,
#     "app-" and then GOOGLE_APP_ID with each ":" turned into "-";
#   - Google sign-in: REVERSED_CLIENT_ID. The file has it only once Google
#     sign-in is on in the Firebase console, so a newer copy of the file is
#     all that is needed then. Until then this prints a warning: the app
#     still offers Google on its sign-in screen, and tapping it is expected
#     to end the app (#142).
set -eu

config="${SRCROOT}/Runner/GoogleService-Info.plist"
app="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}"
info="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"
# Marks the URL type this script adds, so it never touches another one.
url_type="lk.suwamaga.firebase-sign-in"

plist() {
  /usr/libexec/PlistBuddy -c "$1" "$2"
}

# Take out what an earlier build put in. Xcode writes the built Info.plist
# again only when its source changes, so a second build finds the first
# one's URL type still there, and the config may have gone or changed since.
index=0
while plist "Print :CFBundleURLTypes:${index}" "$info" >/dev/null 2>&1; do
  name="$(plist "Print :CFBundleURLTypes:${index}:CFBundleURLName" "$info" 2>/dev/null || true)"
  if [ "$name" = "$url_type" ]; then
    plist "Delete :CFBundleURLTypes:${index}" "$info"
  else
    index=$((index + 1))
  fi
done
if [ "$index" -eq 0 ] && plist "Print :CFBundleURLTypes" "$info" >/dev/null 2>&1; then
  plist "Delete :CFBundleURLTypes" "$info"
fi
rm -f "${app}/GoogleService-Info.plist"

if [ ! -f "$config" ]; then
  echo "warning: no ios/Runner/GoogleService-Info.plist, so this build has no Firebase. docs/architecture.md, One-time setup, says how to get the file."
  exit 0
fi

# From here on, never print a value from the file: build logs get pasted.
if ! app_id="$(plist "Print :GOOGLE_APP_ID" "$config" 2>/dev/null)"; then
  echo "error: ios/Runner/GoogleService-Info.plist has no GOOGLE_APP_ID, so it is not a Firebase config file. docs/architecture.md, One-time setup, says how to get one."
  exit 1
fi
phone_scheme="app-$(printf '%s' "$app_id" | tr ':' '-')"
google_scheme="$(plist "Print :REVERSED_CLIENT_ID" "$config" 2>/dev/null || true)"

for scheme in "$phone_scheme" "$google_scheme"; do
  case "$scheme" in
    *[!A-Za-z0-9.+-]*)
      echo "error: ios/Runner/GoogleService-Info.plist gives a URL scheme with a character a scheme cannot have. Get the file again (docs/architecture.md, One-time setup)."
      exit 1
      ;;
  esac
done

if [ -z "$google_scheme" ]; then
  echo "warning: ios/Runner/GoogleService-Info.plist has no REVERSED_CLIENT_ID, so Google sign-in is not on for this Firebase project yet. Do not tap Google on the sign-in screen of this build: it is expected to end the app (#142). Once Google sign-in is on, get the file again (docs/architecture.md, One-time setup)."
fi

cp "$config" "${app}/GoogleService-Info.plist"

plist "Print :CFBundleURLTypes" "$info" >/dev/null 2>&1 ||
  plist "Add :CFBundleURLTypes array" "$info"
plist "Add :CFBundleURLTypes:0 dict" "$info"
plist "Add :CFBundleURLTypes:0:CFBundleURLName string ${url_type}" "$info"
plist "Add :CFBundleURLTypes:0:CFBundleTypeRole string Editor" "$info"
plist "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" "$info"
for scheme in "$phone_scheme" "$google_scheme"; do
  if [ -n "$scheme" ]; then
    plist "Add :CFBundleURLTypes:0:CFBundleURLSchemes: string ${scheme}" "$info"
  fi
done
