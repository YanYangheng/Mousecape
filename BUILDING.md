# Building this fork

Clone with submodules, then run `./scripts/build-local.sh` on a Mac with Xcode installed. The script applies the tracked Sparkle deployment-target patch and builds the Debug app in `build/DerivedData/Build/Products/Debug/Mousecape.app`. The patched submodule is expected to show local changes. This patch is necessary because a gitlink alone cannot preserve edits within a submodule.

Debug uses ad-hoc signing for local development. It is not a notarized distribution build. Release still has upstream signing settings and needs your own signing team and certificate. Sign all embedded frameworks and helpers with the same team and validate Hardened Runtime before notarization. Test both arm64 and x86_64 before advertising a universal build.

The current app uses private CoreGraphics APIs. Mac App Store distribution requires architectural changes to satisfy public-API and sandbox requirements. Outside-store distribution should use Developer ID Application signing, secure timestamps, Hardened Runtime and notarization. Package as a ZIP or DMG; a PKG is unnecessary for this app. Include LICENSE and SCMTheme/作者说明.txt with binary distributions. The upstream code and theme terms restrict commercial use.

Login startup uses SMAppService and should be tested from a stable installed application path. Moving a temporary build and adding friendly error messages do not prove registration works. Actual login and reboot behavior, Developer ID signing, notarization and cross-machine compatibility remain release checks.

To test default-size normalization, compile Tests/SCMSettingsDefaultsTests.m with Foundation, ARC, and the Mousecape/Mousecape include directory. It checks missing/invalid settings and valid boundary values without changing real application preferences.
