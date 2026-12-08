#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${IOS_CERTIFICATE_BASE64:-}${IOS_CERTIFICATE_PASSWORD:-}${IOS_PROVISIONING_PROFILE_BASE64:-}" ]]; then
  echo 'enabled=false' >> "$GITHUB_OUTPUT"
  exit 0
fi

: "${IOS_CERTIFICATE_BASE64:?Missing IOS_CERTIFICATE_BASE64}"
: "${IOS_CERTIFICATE_PASSWORD:?Missing IOS_CERTIFICATE_PASSWORD}"
: "${IOS_PROVISIONING_PROFILE_BASE64:?Missing IOS_PROVISIONING_PROFILE_BASE64}"

case "$IOS_EXPORT_METHOD" in
  release-testing|app-store-connect) signing_identity='Apple Distribution' ;;
  debugging) signing_identity='Apple Development' ;;
  *) echo 'IOS_EXPORT_METHOD must be release-testing, app-store-connect or debugging.' >&2; exit 1 ;;
esac

umask 077
signing_dir=$(mktemp -d "$RUNNER_TEMP/playmate-signing.XXXXXXXX")
certificate="$signing_dir/signing.p12"
profile="$signing_dir/signing.mobileprovision"
profile_plist="$signing_dir/profile.plist"
keychain="$signing_dir/signing.keychain-db"
keychain_password=$(openssl rand -hex 24)
echo "::add-mask::$keychain_password"
trap 'rm -f "$certificate" "$profile" "$profile_plist"' EXIT

printf '%s' "$IOS_CERTIFICATE_BASE64" | base64 -D > "$certificate"
printf '%s' "$IOS_PROVISIONING_PROFILE_BASE64" | base64 -D > "$profile"
security cms -D -i "$profile" > "$profile_plist"

profile_id=$(/usr/libexec/PlistBuddy -c 'Print :UUID' "$profile_plist")
team_id=$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' "$profile_plist")
app_id=$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$profile_plist")
bundle_id=com.crab2.playmatemobile
if [[ "${app_id#*.}" != "$bundle_id" ]]; then
  echo "The provisioning profile must be issued for $bundle_id." >&2
  exit 1
fi

security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 21600 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$certificate" -P "$IOS_CERTIFICATE_PASSWORD" -t agg -f pkcs12 -k "$keychain" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain"
security list-keychains -d user -s "$keychain"

profiles_dir="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profiles_dir"
cp "$profile" "$profiles_dir/$profile_id.mobileprovision"

cat > ios/Flutter/Signing.xcconfig <<EOF
CODE_SIGN_STYLE = Manual
DEVELOPMENT_TEAM = $team_id
CODE_SIGN_IDENTITY[sdk=iphoneos*] = $signing_identity
PROVISIONING_PROFILE_SPECIFIER[sdk=iphoneos*] = $profile_id
EOF

python3 - "$RUNNER_TEMP/PlaymateExportOptions.plist" "$IOS_EXPORT_METHOD" "$team_id" \
  "$signing_identity" "$bundle_id" "$profile_id" <<'PY'
import plistlib
import sys

path, method, team, certificate, bundle_id, profile_id = sys.argv[1:]
with open(path, 'wb') as output:
    plistlib.dump({
        'destination': 'export',
        'method': method,
        'teamID': team,
        'signingStyle': 'manual',
        'signingCertificate': certificate,
        'provisioningProfiles': {bundle_id: profile_id},
        'manageAppVersionAndBuildNumber': False,
    }, output)
PY

echo 'enabled=true' >> "$GITHUB_OUTPUT"
