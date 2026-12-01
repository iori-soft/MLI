#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "${SCRIPT_DIR}"

echo "=== Mac Legacy Inspector (MLI) Release Check ==="

# 1. Check for personal paths, private IPs, or secrets in tracked files (including .py if any)
echo "[1/4] Checking tracked files for hardcoded paths/IPs/secrets..."
if git grep -nE '/Users/[a-zA-Z0-9_-]+|192\.168\.|10\.[0-9]+\.[0-9]+\.|@hotmail|@gmail|NAS829|m70q|sk-[A-Za-z0-9]{10,}|ghp_[A-Za-z0-9]{10,}|AIza[A-Za-z0-9_-]{10,}' -- '*.swift' '*.sh' '*.py' '*.md' '*.txt' ':!release-check.sh' >/dev/null 2>&1; then
  echo "ERROR: Potential personal path, IP, or secret detected:"
  git grep -nE '/Users/[a-zA-Z0-9_-]+|192\.168\.|10\.[0-9]+\.[0-9]+\.|@hotmail|@gmail|NAS829|m70q|sk-[A-Za-z0-9]{10,}|ghp_[A-Za-z0-9]{10,}|AIza[A-Za-z0-9_-]{10,}' -- '*.swift' '*.sh' '*.py' '*.md' '*.txt' ':!release-check.sh'
  exit 1
fi
echo "  OK: Clean"

# 2. Verify built app exists, is signed, and has no embedded Python scripts
APP_DIR="${SCRIPT_DIR}/Mac Legacy Inspector.app"
echo "[2/4] Verifying app bundle & code signature..."
if [ ! -d "${APP_DIR}" ]; then
  echo "ERROR: ${APP_DIR} not found. Run ./build.sh first."
  exit 1
fi
codesign --verify --deep --strict "${APP_DIR}"
if find "${APP_DIR}/Contents/Resources" -name "*.py" | grep -q .; then
  echo "ERROR: Unexpected Python script inside native app bundle!"
  exit 1
fi
echo "  OK: Signature valid & 100% native"

# 3. Verify deployment target (minos 14.0 == Info.plist LSMinimumSystemVersion)
echo "[3/4] Verifying minimum macOS target..."
MINOS="$(otool -l "${APP_DIR}/Contents/MacOS/MacLegacyInspector" | awk '/minos/{print $2; exit}')"
PLIST_MINOS="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "${APP_DIR}/Contents/Info.plist")"
if [ "${MINOS}" != "14.0" ] || [ "${PLIST_MINOS}" != "14.0" ]; then
  echo "ERROR: Expected minos=14.0 and LSMinimumSystemVersion=14.0, got minos='${MINOS}', Info.plist='${PLIST_MINOS}'"
  exit 1
fi
echo "  OK: minos=${MINOS}, Info.plist=${PLIST_MINOS}"

# 4. Verify Info.plist & icon
echo "[4/4] Verifying Info.plist & AppIcon.icns..."
plutil -lint "${APP_DIR}/Contents/Info.plist" >/dev/null
if [ ! -f "${APP_DIR}/Contents/Resources/AppIcon.icns" ]; then
  echo "ERROR: AppIcon.icns missing from app bundle!"
  exit 1
fi
echo "  OK: Info.plist & AppIcon.icns valid"

echo "=== ALL RELEASE CHECKS PASSED ==="
