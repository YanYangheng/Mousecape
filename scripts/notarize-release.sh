#!/bin/bash
# Uses an existing Developer ID Application identity and Keychain notary profile.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${SIGN_IDENTITY:?Set SIGN_IDENTITY to your Developer ID Application identity}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool Keychain profile}"
case "$SIGN_IDENTITY" in
  'Developer ID Application:'*) ;;
  *) echo 'A Developer ID Application identity is required.' >&2; exit 1;;
esac
source_app="${1:-dist/unsigned/Mousecape.app}"
[ -d "$source_app" ] || { echo "Missing app: $source_app" >&2; exit 1; }
[ "$(lipo -archs "$source_app/Contents/MacOS/Mousecape")" = arm64 ] || { echo 'Expected arm64-only app.' >&2; exit 1; }
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
release_dir="$(mktemp -d "$PWD/dist/release-XXXXXX")"
app="$release_dir/Mousecape.app"
ditto "$source_app" "$app"
export SCM_RELEASE_APP="$app"
python3 <<'PY'
import os, pathlib, subprocess
root=pathlib.Path(os.environ['SCM_RELEASE_APP'])
identity=os.environ['SIGN_IDENTITY']
def sign(path):
    subprocess.run(['codesign','--force','--options','runtime','--timestamp','--sign',identity,str(path)],check=True)
magic={b'\xcf\xfa\xed\xfe',b'\xce\xfa\xed\xfe',b'\xca\xfe\xba\xbe',b'\xbe\xba\xfe\xca'}
for path in sorted(root.rglob('*'),key=lambda p:len(p.parts),reverse=True):
    if path.is_file() and not path.is_symlink():
        with path.open('rb') as f: header=f.read(4)
        if header in magic: sign(path)
for path in sorted(root.rglob('*'),key=lambda p:len(p.parts),reverse=True):
    if path.is_dir() and not path.is_symlink() and path.suffix in {'.app','.framework','.xpc'}:
        sign(path)
sign(root)
PY
codesign --verify --deep --strict --verbose=2 "$app"
# Submit the signed app, staple its ticket, then recreate its distributable ZIP.
ditto -c -k --keepParent "$app" "$release_dir/submission.zip"
xcrun notarytool submit "$release_dir/submission.zip" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose=2 "$app"
ditto -c -k --keepParent "$app" "$release_dir/Mousecape-arm64.zip"
stage="$release_dir/DMG"
mkdir "$stage"
ditto "$app" "$stage/Mousecape.app"
cp LICENSE "$stage/LICENSE.txt"
cp Mousecape/Mousecape/SCMTheme/作者说明.txt "$stage/主题作者说明.txt"
ln -s /Applications "$stage/Applications"
hdiutil create -volname Mousecape -srcfolder "$stage" -format UDZO "$release_dir/Mousecape-arm64.dmg"
codesign --timestamp --sign "$SIGN_IDENTITY" "$release_dir/Mousecape-arm64.dmg"
xcrun notarytool submit "$release_dir/Mousecape-arm64.dmg" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$release_dir/Mousecape-arm64.dmg"
xcrun stapler validate "$release_dir/Mousecape-arm64.dmg"
shasum -a 256 "$release_dir/Mousecape-arm64.zip" "$release_dir/Mousecape-arm64.dmg" > "$release_dir/SHA256SUMS.txt"
echo "Signed and notarized artifacts: $release_dir"
