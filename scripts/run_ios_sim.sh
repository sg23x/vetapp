#!/bin/bash
# Build + run the Pet Health App on the iOS Simulator.
#
# Root cause of the codesign failure on this machine (macOS 26 + Xcode 26):
# the project lives under ~/Desktop, which has iCloud "Desktop & Documents"
# sync enabled. iCloud's File Provider asynchronously stamps
# `com.apple.FinderInfo` onto directories it manages. When Flutter codesigns
# its engine framework, codesign inspects the *bundle directory*, sees the
# FinderInfo, and aborts with "resource fork, Finder information, or similar
# detritus not allowed". (The binary itself is fine — provenance-only signs OK.)
#
# Fix: build into /private/tmp, which iCloud does NOT manage, so the framework
# directory never gets a FinderInfo stamp. A codesign shim additionally strips
# FinderInfo right before signing, as belt-and-suspenders. Simulator builds
# don't need real signing, so all of this is safe.
#
# Usage:  bash scripts/run_ios_sim.sh
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
export PATH="$HOME/development/flutter/bin:$HOME/.pub-cache/bin:$PATH"
export COPYFILE_DISABLE=1

# Build output goes OUTSIDE the iCloud-synced ~/Desktop tree (the actual fix).
BUILD_DIR="/private/tmp/petapp_ios_build"

echo "==> [1/5] Firebase emulators (local backend)"
if ! curl -s http://127.0.0.1:4000 >/dev/null 2>&1; then
  if [ -d /opt/homebrew/opt/openjdk@21 ]; then
    export JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home
    export PATH="$JAVA_HOME/bin:$PATH"
  fi
  ( firebase emulators:start --project demo-petapp --only auth,firestore \
      >/tmp/petapp_emu.log 2>&1 & )
  echo "    waiting for emulators..."
  until grep -q "All emulators ready" /tmp/petapp_emu.log 2>/dev/null; do sleep 2; done
  FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
  FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
  GCLOUD_PROJECT=demo-petapp node functions/seed.emulator.js || true
else
  echo "    already running."
fi

echo "==> [2/5] codesign shim (strips iCloud FinderInfo before signing)"
CSBIN="$ROOT/.tooling/csbin"
mkdir -p "$CSBIN"
cat > "$CSBIN/codesign" <<'EOF'
#!/bin/bash
# Strip com.apple.FinderInfo from the codesign target and its enclosing bundle
# dir(s) — that stamp (added by iCloud's File Provider) is what codesign rejects
# as "detritus". xattr -d is a no-op if the attr is absent. Then delegate.
args=("$@"); n=${#args[@]}
if [ "$n" -gt 0 ]; then
  f="${args[$((n-1))]}"
  d1="$(dirname "$f")"; d2="$(dirname "$d1")"
  for p in "$f" "$d1" "$d2"; do
    [ -e "$p" ] && /usr/bin/xattr -d com.apple.FinderInfo "$p" 2>/dev/null
  done
fi
exec /usr/bin/codesign "$@"
EOF
chmod +x "$CSBIN/codesign"
export PATH="$CSBIN:$PATH"

echo "==> [3/5] Flutter config + Firebase-requires-iOS-15 fix"
flutter build ios --config-only --simulator --debug --dart-define=USE_EMULATOR=true
PKG="ios/Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage/Package.swift"
[ -f "$PKG" ] && sed -i '' 's/\.iOS("13\.0")/.iOS("15.0")/' "$PKG" || true

# Flutter also signs its engine framework from a scheme PreAction that runs with
# a sanitized PATH, so make sure the shim's dir is on PATH there too. Idempotent.
SCHEME="ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme"
if [ -f "$SCHEME" ] && ! grep -q "\.tooling/csbin" "$SCHEME"; then
  sed -i '' 's|scriptText = "/bin/sh|scriptText = "export PATH=\&quot;'"$CSBIN"':$PATH\&quot;\&#10;/bin/sh|' "$SCHEME"
  echo "    re-injected codesign shim into scheme PreAction"
fi

echo "==> [4/5] Xcode build (signing disabled — simulator, output in /private/tmp)"
rm -rf "$BUILD_DIR"
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$BUILD_DIR" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build
APP="$(find "$BUILD_DIR/Build/Products" -name 'Runner.app' | head -1)"
[ -z "$APP" ] && { echo "Build produced no .app"; exit 1; }
echo "    built: $APP"

echo "==> [5/5] Install + launch on the simulator"
xcrun simctl bootstatus "iPhone 17 Pro" -b 2>/dev/null || xcrun simctl boot "iPhone 17 Pro" 2>/dev/null || true
open -a Simulator
xcrun simctl install booted "$APP"
xcrun simctl launch booted com.soumyagupta.petapp || true

echo
echo "Done. The app is running in the Simulator."
echo "  Owner login : phone  +91 99999 99999   (OTP shown at http://127.0.0.1:4000  → Auth tab)"
echo "  Vet panel   : run 'flutter run -d chrome' → clinic@example.com / changeme123"
