#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "${SCRIPT_DIR}"

APP_NAME="Mac Legacy Inspector"
PKG_PREFIX="Mac-Legacy-Inspector"
VERSION="$(grep '^VERSION=' "${SCRIPT_DIR}/build.sh" | head -n 1 | cut -d'"' -f2)"
DIST_DIR="${SCRIPT_DIR}/dist"
STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "${STAGE_DIR}"' EXIT

echo "=== Packaging ${APP_NAME} v${VERSION} ==="

# 1. Build fresh native binary
./build.sh

# 2. Run release checks
./release-check.sh

mkdir -p "${DIST_DIR}"

# 3. Create ZIP archive
ZIP_VER="${DIST_DIR}/${PKG_PREFIX}-v${VERSION}.zip"
ZIP_LATEST="${DIST_DIR}/${PKG_PREFIX}.zip"
rm -f "${ZIP_VER}" "${ZIP_LATEST}"
ditto -c -k --sequesterRsrc --keepParent "${APP_NAME}.app" "${ZIP_VER}"
cp "${ZIP_VER}" "${ZIP_LATEST}"

# 4. Create DMG with Applications symlink
DMG_VER="${DIST_DIR}/${PKG_PREFIX}-v${VERSION}.dmg"
DMG_LATEST="${DIST_DIR}/${PKG_PREFIX}.dmg"
rm -f "${DMG_VER}" "${DMG_LATEST}"

cp -R "${APP_NAME}.app" "${STAGE_DIR}/${APP_NAME}.app"
ln -s /Applications "${STAGE_DIR}/Applications"

hdiutil create \
  -volname "${APP_NAME} v${VERSION}" \
  -srcfolder "${STAGE_DIR}" \
  -ov \
  -format UDZO \
  "${DMG_VER}" >/dev/null

cp "${DMG_VER}" "${DMG_LATEST}"

# 5. Generate SHA-256 checksums
(
  cd "${DIST_DIR}"
  shasum -a 256 \
    "${PKG_PREFIX}-v${VERSION}.dmg" \
    "${PKG_PREFIX}-v${VERSION}.zip" \
    > SHA256SUMS.txt
)

echo ""
echo "=== Packaging Complete ==="
ls -lh "${DIST_DIR}"
cat "${DIST_DIR}/SHA256SUMS.txt"
