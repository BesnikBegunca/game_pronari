#!/bin/bash
# Përgatit projektin iOS të Pronarit. Ekzekutoje një herë në Mac (me Flutter dhe Xcode):
#   cd app && bash setup_ios.sh
set -e
cd "$(dirname "$0")"

echo "1/5 · Krijoj dosjen ios/ ..."
flutter create --platforms=ios --org com.besnikbegunca --project-name pronari .
rm -f test/widget_test.dart

echo "2/5 · Shtoj lejet në Info.plist (Bluetooth, rrjeti lokal) ..."
PLIST=ios/Runner/Info.plist
PB=/usr/libexec/PlistBuddy
$PB -c "Delete :NSBonjourServices" "$PLIST" 2>/dev/null || true
$PB -c "Add :NSBonjourServices array" "$PLIST"
$PB -c "Add :NSBonjourServices:0 string _pronari._tcp" "$PLIST"
$PB -c "Add :NSBonjourServices:1 string _pronari._udp" "$PLIST"
$PB -c "Delete :NSLocalNetworkUsageDescription" "$PLIST" 2>/dev/null || true
$PB -c "Add :NSLocalNetworkUsageDescription string Pronari përdor rrjetin lokal për të luajtur me shokët afër pa internet." "$PLIST"
$PB -c "Delete :NSBluetoothAlwaysUsageDescription" "$PLIST" 2>/dev/null || true
$PB -c "Add :NSBluetoothAlwaysUsageDescription string Pronari përdor Bluetooth-in për të luajtur me shokët afër pa internet." "$PLIST"
$PB -c "Delete :ITSAppUsesNonExemptEncryption" "$PLIST" 2>/dev/null || true
$PB -c "Add :ITSAppUsesNonExemptEncryption bool false" "$PLIST"
$PB -c "Set :CFBundleDisplayName Pronari" "$PLIST" 2>/dev/null || $PB -c "Add :CFBundleDisplayName string Pronari" "$PLIST"
# Vetëm portret
$PB -c "Delete :UISupportedInterfaceOrientations" "$PLIST" 2>/dev/null || true
$PB -c "Add :UISupportedInterfaceOrientations array" "$PLIST"
$PB -c "Add :UISupportedInterfaceOrientations:0 string UIInterfaceOrientationPortrait" "$PLIST"

# Vetëm iPhone (pa iPad): s'duhen screenshot-e për iPad në App Store.
sed -i '' 's/TARGETED_DEVICE_FAMILY = "1,2";/TARGETED_DEVICE_FAMILY = 1;/g' ios/Runner.xcodeproj/project.pbxproj

echo "3/5 · Shkarkoj paketat ..."
flutter pub get

echo "4/5 · Krijoj ikonën e app-it nga logoja ..."
dart run flutter_launcher_icons

echo "5/5 · Konfigurimi i Xcode dhe CocoaPods ..."
flutter build ios --config-only --no-codesign
if [ -f ios/Podfile ]; then
  sed -i '' "s/^# platform :ios.*/platform :ios, '13.0'/" ios/Podfile
  # Të gjitha pod-et me iOS 13 si minimum (disa paketa të vjetra deklarojnë iOS 8).
  if ! grep -q "IPHONEOS_DEPLOYMENT_TARGET" ios/Podfile; then
    sed -i '' "s/    flutter_additional_ios_build_settings(target)/    flutter_additional_ios_build_settings(target)\\
    target.build_configurations.each { |c| c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '13.0' }/" ios/Podfile
  fi
  echo "--- Podfile ---"; cat ios/Podfile
  (cd ios && pod install)
fi

echo ""
echo "Gati! Hap ios/Runner.xcworkspace në Xcode, zgjidh Team-in tënd te Signing & Capabilities,"
echo "lidh iPhone-in dhe shtyp Run. Ose: flutter run --release"
