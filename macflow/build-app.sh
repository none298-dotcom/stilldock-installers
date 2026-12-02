#!/bin/bash
# Test build of the integrated Mac app (direct package, local channel): same swiftc line as build.sh, no App Intents metadata, ad-hoc signed.
set -euo pipefail
cd "$SRC"
APP="$OUTD/Still Dock.app"; BIN="Still Dock"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Still Dock</string>
<key>CFBundleIdentifier</key><string>com.stilldock.mac</string>
<key>CFBundleName</key><string>Still Dock</string>
<key>CFBundleDisplayName</key><string>Still Dock</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.33</string>
<key>CFBundleVersion</key><string>58</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>com.stilldock.mac</string><key>CFBundleURLSchemes</key><array><string>stilldock</string></array></dict></array>
<key>StillDockPackage</key><string>local</string>
<key>SUFeedURL</key><string>https://stilldock.com/appcast.xml</string>
<key>SUPublicEDKey</key><string>OEdMeY2iUkfhvgx1Gm8EcboKa0KGiMfyy1FVzZjIx2w=</string>
<key>SUEnableAutomaticChecks</key><false/>
</dict></plist>
PLIST
# test-copy workaround for Swift 6.3 (owner builds with 6.4): the closure must return Void
sed -i.bak "s/MainActor.assumeIsolated { self?.showMenuIcon() }/MainActor.assumeIsolated { _ = self?.showMenuIcon() }/" Sources/DockExtras.swift
sed -i.bak2 "s/    private func navigationFailed/    func navigationFailed/" Sources/CheckoutWindow.swift
sed -i.bak3 "s/    private var originalRequest/    var originalRequest/" Sources/CheckoutWindow.swift
cp $HARN/macflow/FlowDriver.swift Sources/FlowDriver.swift
python3 $HARN/macflow/patch.py
cp -R Vendor/Sparkle.framework "$APP/Contents/Frameworks/"
swiftc -O -wmo -module-name main -target arm64-apple-macos13.0 Sources/*.swift -o "$APP/Contents/MacOS/$BIN" \
  -framework AppKit -framework AppIntents -framework WidgetKit -framework WebKit \
  -F Vendor -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks > $OUTD/build.log 2>&1 || { grep -E 'error' -A3 $OUTD/build.log | head -80; echo BUILD FAILED; exit 1; }
[ -x "$APP/Contents/MacOS/$BIN" ] || { echo BUILD FAILED; exit 1; }
cp AppIcon.icns "$APP/Contents/Resources/"
for f in welcome-video.mp4 widget-clip.mp4 lee-founder.jpg dock-pill.png w-large.png w-medium.png w-small-locked.png w-small-unlocked.png; do [ -f Resources/$f ] && cp Resources/$f "$APP/Contents/Resources/"; done
for l in Resources/*.lproj; do [ -d "$l" ] && cp -R "$l" "$APP/Contents/Resources/"; done
for d in dock-apps lock-icons lock-clips lock-pictures; do [ -d Resources/$d ] && cp -R Resources/$d "$APP/Contents/Resources/"; done
codesign --force --deep --sign - "$APP" 2>&1 | tail -3
echo BUILD OK
