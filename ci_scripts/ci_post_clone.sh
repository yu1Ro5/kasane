#!/bin/zsh

set -euo pipefail

echo "=== Xcode Cloud post-clone ==="

cd "$CI_PRIMARY_REPOSITORY_PATH"

echo "Repository: $PWD"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Installing XcodeGen..."
  brew install xcodegen
fi

echo "XcodeGen version:"
xcodegen --version

spec=project.yml
if [[ "${CI_XCODEBUILD_ACTION:-}" == archive && "${KASANE_ADMOB_VERIFICATION:-}" == 1 ]]; then
  if [[ "${CI_XCODE_CLOUD:-}" != TRUE || "${CI_BRANCH:-}" != main || "${CI_XCODE_SCHEME:-}" != KASANE ]]; then
    echo "AdMobVerification requires a KASANE archive on main in Xcode Cloud." >&2
    exit 1
  fi
  spec=project-admob-verification.yml
fi

echo "Generating KASANE.xcodeproj ($spec)..."
xcodegen generate --spec "$spec" --project "$PWD"

test -d KASANE.xcodeproj

# Restore the committed SwiftPM lockfile if XcodeGen rewrites project contents.
# Xcode Cloud disables automatic package resolution and requires this exact path.
resolved="KASANE.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
echo "Restoring committed Package.resolved..."
git restore -- "$resolved"
test -s "$resolved"

echo "Generated project:"
xcodebuild -project KASANE.xcodeproj -list
