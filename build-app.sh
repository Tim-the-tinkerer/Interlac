#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

LAUNCH=true
for arg in "$@"; do
    case "${arg}" in
        --no-launch) LAUNCH=false ;;
    esac
done

APP="Interlac.app"
BUNDLE_ID="com.interlac.translator"
VERSION="1.3.1"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

if [[ ! -f Assets/AppIcon.icns ]]; then
    echo "Generating app icon..."
    swift Scripts/GenerateAppIcon.swift
fi

echo "Building Interlac ${VERSION} (release)..."
swift build -c release

BIN=".build/release/Interlac"
if [[ ! -x "${BIN}" ]]; then
    echo "error: expected binary not found at ${BIN}" >&2
    exit 1
fi

echo "Running self-test..."
"${BIN}" --self-test

echo "Building Interlac font..."
if [[ ! -x .fontbuild/bin/python ]]; then
    python3 -m venv .fontbuild
    .fontbuild/bin/pip install -q fonttools
fi
export FONT_PYTHON="$(pwd)/.fontbuild/bin/python"
"${BIN}" --build-font --out Fonts
# Refresh the user-installed copy so Pages/Keynote pick up metric changes.
mkdir -p "${HOME}/Library/Fonts"
# TTF only in Font Book — TTF+OTF of the same face makes Pages hide the family.
rm -f "${HOME}/Library/Fonts/Interlac.otf" \
    "${HOME}/Library/Fonts/InterlacUnicode.otf" \
    "${HOME}/Library/Fonts/InterlacUP.ttf" \
    "${HOME}/Library/Fonts/InterlacUP.otf"
cp -f Fonts/Interlac.ttf Fonts/InterlacUnicode.ttf "${HOME}/Library/Fonts/"

echo "Assembling ${APP}..."
rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS"
mkdir -p "${APP}/Contents/Resources"
cp "${BIN}" "${APP}/Contents/MacOS/Interlac"
chmod +x "${APP}/Contents/MacOS/Interlac"
cp AppInfo.plist "${APP}/Contents/Info.plist"

if [[ -f Assets/AppIcon.icns ]]; then
    cp Assets/AppIcon.icns "${APP}/Contents/Resources/"
fi
for font in Fonts/Interlac.ttf Fonts/Interlac.otf Fonts/InterlacUnicode.ttf Fonts/InterlacUnicode.otf; do
    if [[ -f "${font}" ]]; then
        cp "${font}" "${APP}/Contents/Resources/"
    fi
done

echo "Signing ${APP}..."
xattr -cr "${APP}" 2>/dev/null || true
codesign --force --sign - --identifier "${BUNDLE_ID}" --timestamp=none "${APP}/Contents/MacOS/Interlac"
codesign --force --sign - --identifier "${BUNDLE_ID}" --timestamp=none "${APP}"

plutil -lint "${APP}/Contents/Info.plist" >/dev/null
codesign --verify --verbose=2 "${APP}" 2>/dev/null || codesign --verify "${APP}"

echo "Done: ${APP} (v${VERSION})"
if [[ "${LAUNCH}" == "true" ]]; then
    pkill -x Interlac 2>/dev/null || true
    sleep 0.2
    echo "Launching..."
    open "${APP}"
fi
