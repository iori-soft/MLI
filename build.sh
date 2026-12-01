#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Mac Legacy Inspector"
BUNDLE_ID="com.iorisoft.mac-legacy-inspector"
VERSION="1.6.2"
APP_DIR="${SCRIPT_DIR}/${APP_NAME}.app"

echo "Building ${APP_NAME}.app (v${VERSION})..."

rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources"

# Build native SwiftUI + scanner binary (macOS 14.0+, zero Python / Xcode CLT dependency)
swiftc \
  -O \
  -target arm64-apple-macos14.0 \
  -parse-as-library \
  -framework AppKit \
  -framework SwiftUI \
  -framework UniformTypeIdentifiers \
  "${SCRIPT_DIR}/MacLegacyInspectorApp.swift" \
  "${SCRIPT_DIR}/LegacyScannerEngine.swift" \
  -o "${APP_DIR}/Contents/MacOS/MacLegacyInspector"

# Bundle app icon
if [ -f "${SCRIPT_DIR}/AppIcon.icns" ]; then
  cp "${SCRIPT_DIR}/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
fi

# Generate Info.plist
cat > "${APP_DIR}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME} (MLI)</string>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}</string>
  <key>CFBundleVersion</key>
  <string>${VERSION}</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleExecutable</key>
  <string>MacLegacyInspector</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

# Ad-hoc code sign for local execution
codesign --force --deep --sign - "${APP_DIR}"

echo "Build complete: ${APP_DIR}"
