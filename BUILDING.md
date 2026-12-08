# Building this fork

Clone with submodules, then run `./scripts/build-local.sh` on a Mac with Xcode installed. The script applies the tracked Sparkle deployment-target patch and builds the Debug app in `build/DerivedData/Build/Products/Debug/Mousecape.app`. The patched submodule is expected to show local changes. This patch is necessary because a gitlink alone cannot preserve edits within a submodule.

Debug uses ad-hoc signing for local development. It is not a notarized distribution build. Release still has upstream signing settings and needs your own signing team and certificate. Sign all embedded frameworks and helpers with the same team and validate Hardened Runtime before notarization. Test both arm64 and x86_64 before advertising a universal build.

The current app uses private CoreGraphics APIs. Mac App Store distribution requires architectural changes to satisfy public-API and sandbox requirements. Outside-store distribution should use Developer ID Application signing, secure timestamps, Hardened Runtime and notarization. Package as a ZIP or DMG; a PKG is unnecessary for this app. Include LICENSE and SCMTheme/作者说明.txt with binary distributions. The upstream code and theme terms restrict commercial use.

Login startup uses SMAppService and should be tested from a stable installed application path. Moving a temporary build and adding friendly error messages do not prove registration works. Actual login and reboot behavior, Developer ID signing, notarization and cross-machine compatibility remain release checks.

To test default-size normalization, compile Tests/SCMSettingsDefaultsTests.m with Foundation, ARC, and the Mousecape/Mousecape include directory. It checks missing/invalid settings and valid boundary values without changing real application preferences.

## ARM64 release preparation

The custom icon is SCMIcon.appiconset, generated from Artwork/AppIcon-source.png without changing aspect ratio. Version is 1.0.0 (build 1). Upstream automatic update checks and feed metadata are disabled for this fork.

Release build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Mousecape/Mousecape.xcodeproj -scheme Mousecape -configuration Release -derivedDataPath build/Release ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO MACOSX_DEPLOYMENT_TARGET=12.0 build`. This creates a not-yet-Developer-ID-signed app, not a notarized release.

`SIGN_IDENTITY='Developer ID Application: Your Name (TEAMID)' NOTARY_PROFILE='your-keychain-profile' ./scripts/notarize-release.sh` signs embedded Mach-O files and bundles from the inside out, submits and staples the app, generates ZIP/DMG, notarizes the DMG and checks the resulting tickets. Credentials must already be configured locally; the script contains no private keys or passwords. Default input is dist/unsigned/Mousecape.app. Do not publish files marked 待签名 as notarized software. The signing/notarization path has not been run because no signing identities were present.
