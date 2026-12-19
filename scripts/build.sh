#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="MacKeyThock"
BUILD_DIR="${ROOT_DIR}/build"
BUNDLE_DIR="${BUILD_DIR}/${APP_NAME}.app"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "${ROOT_DIR}/Info.plist")"

rm -rf "${BUILD_DIR}"
mkdir -p "${BUNDLE_DIR}/Contents/MacOS" "${BUNDLE_DIR}/Contents/Resources"

if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    echo "Building universal binary (arm64 + x86_64)..."
    swift build -c release --arch arm64 --arch x86_64
    BIN_PATH="${ROOT_DIR}/.build/apple/Products/Release/${APP_NAME}"
    if [[ ! -f "${BIN_PATH}" ]]; then
        BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/${APP_NAME}"
    fi
else
    echo "Building native release binary..."
    swift build -c release
    BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
fi

cp "${BIN_PATH}" "${BUNDLE_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${BUNDLE_DIR}/Contents/MacOS/${APP_NAME}"

echo "Copying SoundPacks, AppIcon, and notices..."
cp -R "${ROOT_DIR}/Resources/SoundPacks" "${BUNDLE_DIR}/Contents/Resources/SoundPacks"
cp "${ROOT_DIR}/Resources/AppIcon.icns" "${BUNDLE_DIR}/Contents/Resources/AppIcon.icns"
cp "${ROOT_DIR}/THIRD_PARTY_NOTICES.md" "${BUNDLE_DIR}/Contents/Resources/THIRD_PARTY_NOTICES.md"

for pack in eg-oreo topre-purple-hybrid-pbt eg-crystal-purple cherrymx-black-pbt cherrymx-blue-pbt; do
    if [[ ! -f "${BUNDLE_DIR}/Contents/Resources/SoundPacks/${pack}/config.json" || ! -f "${BUNDLE_DIR}/Contents/Resources/SoundPacks/${pack}/sound.flac" ]]; then
        echo "Error: Missing built-in sound pack files for ${pack}" >&2
        exit 1
    fi
done

cp "${ROOT_DIR}/Info.plist" "${BUNDLE_DIR}/Contents/Info.plist"
printf 'APPL????' > "${BUNDLE_DIR}/Contents/PkgInfo"

if [[ "$SIGN_IDENTITY" == "-" ]]; then
    codesign --force --deep --sign - "${BUNDLE_DIR}"
else
    codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "${BUNDLE_DIR}"
fi

codesign --verify --verbose "${BUNDLE_DIR}"
echo "Built: ${BUNDLE_DIR}"

if [[ "${CREATE_ZIP:-0}" == "1" ]]; then
    ZIP_NAME="${APP_NAME}-v${VERSION}.zip"
    ZIP_PATH="${BUILD_DIR}/${ZIP_NAME}"
    ditto -c -k --keepParent "${BUNDLE_DIR}" "${ZIP_PATH}"
    (cd "${BUILD_DIR}" && shasum -a 256 "${ZIP_NAME}" > "${ZIP_NAME}.sha256")
    echo "Created ZIP: ${ZIP_PATH}"
fi

if [[ "${CREATE_DMG:-0}" == "1" ]]; then
    DMG_NAME="${APP_NAME}-v${VERSION}.dmg"
    DMG_PATH="${BUILD_DIR}/${DMG_NAME}"
    DMG_STAGE="$(mktemp -d)"
    trap 'rm -rf "${DMG_STAGE}"' EXIT

    cp -R "${BUNDLE_DIR}" "${DMG_STAGE}/${APP_NAME}.app"
    ln -s /Applications "${DMG_STAGE}/Applications"

    hdiutil create \
        -volname "${APP_NAME}" \
        -srcfolder "${DMG_STAGE}" \
        -ov \
        -format UDZO \
        "${DMG_PATH}"

    (cd "${BUILD_DIR}" && shasum -a 256 "${DMG_NAME}" > "${DMG_NAME}.sha256")
    echo "Created DMG: ${DMG_PATH}"
fi
