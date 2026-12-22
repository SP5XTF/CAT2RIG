#!/bin/bash
# Buduje CAT2RIG.app (wymaga Xcode albo Command Line Tools: xcode-select --install)
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${VERSION:-1.10.1}"   # w CI nadpisywane numerem z tagu (v1.2 -> 1.2)

# Hamlib (LGPL) – biblioteka dołączana do aplikacji. SKIP_HAMLIB=1 buduje bez niej.
if [ "${SKIP_HAMLIB:-0}" != "1" ]; then
    bash scripts/build_hamlib.sh || echo "UWAGA: nie udało się zbudować Hamlib – aplikacja będzie bez sterownika Hamlib."
fi

# tylko Apple Silicon (arm64)
swift build -c release --arch arm64
BIN="$(swift build -c release --arch arm64 --show-bin-path)/CAT2RIG"

APP="CAT2RIG.app"
rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "${BIN}" "${APP}/Contents/MacOS/CAT2RIG"

# Hamlib: biblioteka w Frameworks, licencja i informacja o źródłach w Resources/Hamlib
if [ "${SKIP_HAMLIB:-0}" != "1" ] && [ -f vendor/hamlib/lib/libhamlib.4.dylib ]; then
    mkdir -p "${APP}/Contents/Frameworks" "${APP}/Contents/Resources/Hamlib"
    cp vendor/hamlib/lib/libhamlib.4.dylib "${APP}/Contents/Frameworks/"
    cp vendor/hamlib/COPYING.LIB vendor/hamlib/SOURCE.txt "${APP}/Contents/Resources/Hamlib/"
    codesign --force --sign - "${APP}/Contents/Frameworks/libhamlib.4.dylib"
    echo "Dołączono Hamlib $(cat vendor/hamlib/VERSION)"
fi

# ikona
cp Resources/AppIcon.icns "${APP}/Contents/Resources/AppIcon.icns"

# tłumaczenia (pl = język bazowy, en = angielski)
for lang in pl en; do
    mkdir -p "${APP}/Contents/Resources/${lang}.lproj"
    plutil -lint "Resources/${lang}.lproj/Localizable.strings" >/dev/null
    plutil -convert binary1 -o "${APP}/Contents/Resources/${lang}.lproj/Localizable.strings" \
        "Resources/${lang}.lproj/Localizable.strings"
done

cat > "${APP}/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>        <string>CAT2RIG</string>
    <key>CFBundleIdentifier</key>        <string>pl.hamradio.cat2rig</string>
    <key>CFBundleName</key>              <string>CAT2RIG</string>
    <key>CFBundleDisplayName</key>       <string>CAT2RIG</string>
    <key>CFBundleIconFile</key>          <string>AppIcon</string>
    <key>CFBundlePackageType</key>       <string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key>           <string>${VERSION}</string>
    <key>CFBundleDevelopmentRegion</key> <string>pl</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>pl</string>
        <string>en</string>
    </array>
    <key>NSHumanReadableCopyright</key>  <string>© 2026 Tomasz SP5XTF · github.com/SP5XTF/CAT2RIG · MIT</string>
    <key>LSApplicationCategoryType</key> <string>public.app-category.utilities</string>
    <key>LSArchitecturePriority</key>
    <array>
        <string>arm64</string>
    </array>
    <key>LSMinimumSystemVersion</key>    <string>13.0</string>
    <key>NSHighResolutionCapable</key>   <true/>
    <key>NSAppSleepDisabled</key>        <true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>CAT2RIG shares radio control with programs on the local network (Hamlib rigctl).</string>
</dict>
</plist>
PLIST

# Ikona w nowym formacie (Icon Composer) dla macOS 26+: kompilowana do Assets.car.
# Bez niej macOS 26/27 wkłada klasyczną ikonę do białej ramki i ją pomniejsza.
# Wymaga Xcode 26 lub nowszego; gdy się nie uda – zostaje klasyczna AppIcon.icns.
if [ -d Resources/AppIcon.icon ] && xcrun --find actool >/dev/null 2>&1; then
    mkdir -p build
    if xcrun actool Resources/AppIcon.icon \
            --compile "${APP}/Contents/Resources" \
            --output-partial-info-plist build/icon-partial.plist \
            --app-icon AppIcon --include-all-app-icons \
            --platform macosx --target-device mac \
            --minimum-deployment-target 13.0 \
            --errors --warnings --output-format human-readable-text > build/actool.log 2>&1 \
       && [ -f "${APP}/Contents/Resources/Assets.car" ]; then
        /usr/libexec/PlistBuddy -c "Add :CFBundleIconName string AppIcon" "${APP}/Contents/Info.plist" 2>/dev/null \
            || /usr/libexec/PlistBuddy -c "Set :CFBundleIconName AppIcon" "${APP}/Contents/Info.plist"
        # klasyczna ikona dla macOS 13–15 (actool mógł ją nadpisać)
        cp Resources/AppIcon.icns "${APP}/Contents/Resources/AppIcon.icns"
        echo "Ikona macOS 26+: Assets.car (Icon Composer)"
    else
        echo "UWAGA: nie udało się skompilować Resources/AppIcon.icon (szczegóły: build/actool.log)."
        echo "       Aplikacja dostaje klasyczną ikonę – w macOS 26+ będzie w białej ramce."
        rm -f "${APP}/Contents/Resources/Assets.car"
    fi
else
    echo "UWAGA: brak actool (Xcode 26+) – tylko klasyczna ikona."
fi

codesign --force --sign - "${APP}"
# odśwież pamięć ikon Findera dla nowej wersji
touch "${APP}"
echo "Gotowe: $(pwd)/${APP}"
echo "Uruchom: open ${APP}   (albo przeciągnij do /Applications)"
