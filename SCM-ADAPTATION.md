# V1.7 theme adaptation

This is an independent adaptation of Mousecape, not the original SCM loader source.

Theme.cape and PNG artwork were copied from the user-supplied V1.7 Mac app into Mousecape/Mousecape/SCMTheme. Original pack: HappyCadogt; character: EverydayOneCat. The supplied pack permits non-commercial learning and modifications with attribution. Preserve the original Mousecape notices as well.

SCMThemeController implements a bundled-theme control window, apply/restore, 16–128 point sizing, and exit-time restoration. MainMenu and the original library remain accessible through the library button. It does not install a login helper or apply the theme on launch.

Native registration uses Mousecape APIs, preserving theme frame counts, duration and hotspots. A 1x/2x representation is generated from SCMSourceStrip when available. Original cursor data is retained before changes; failures attempt rollback. API failure during restoration keeps the entry pending for retry and prevents normal exit.

Verified: Debug build, window launch, apply at 32 pt, resize to 48 pt, restore (all registration calls successful). Visual parity with the reference window has not been verified because the UI tool denied access to SCM Cursor. Layout is reconstructed from supplied artwork, not guaranteed pixel-identical. Crash recovery, other macOS versions and login persistence are not verified.

## Cursor registration and slider fix

Theme changes now prepare all image representations before registering roles. The adaptation uses applyCapeForIdentifierDeferred (instantly=false) so each of the 41 roles is not individually shown during application or restoration; a single final cursor refresh follows. Existing Mousecape library callers retain their original API behavior.

SCMSizeSlider sends continuous actions for the upper px label while tracking. The controller skips registration until mouseDown tracking finishes, when one final commit is sent. Keyboard/accessibility changes commit directly. Reapplying an unchanged size is skipped; the lower px value updates only after successful application.

Verified Debug build, apply, accessibility size change to 48px, both committed labels, and restoration. High-speed cursor flicker and intermediate physical-drag frames cannot be reliably observed by the UI snapshot tool; manual visual confirmation remains needed.

## Settings and menu bar lifecycle

The theme-library button is replaced with Settings. Settings save immediately in NSUserDefaults: close action (quit or hide), integer default size 16–128 px (default 32). The native template SF Symbol cursorarrow is the status item. Left click reveals the main window; right click offers effects on/off, main window, Settings and Quit. Closing to the status bar switches to accessory activation; reopening switches to regular activation. All normal quit paths restore cursor snapshots before termination.

On macOS 13+, the login checkbox reads and updates SMAppService.mainAppService; registration failures are shown, and required system approval opens Login Items settings. macOS 12 displays the option disabled. Login Apple-event markers select hidden accessory startup and apply the saved default size. --background reproduces this path for testing. --verify-startup logs startup state and quits after one second, invoking the same restoration path.

Verified: native settings UI, preference persistence across restart, default-size startup at 48, upper-bound clamp from 999 to 128, hidden startup (visible=0, statusItem=1, appliedRoles=41, size=48), successful exit restoration, Debug build and diff whitespace checks. Test defaults reset to 32 and quit-on-close, login remains disabled. Actual login/reboot registration flow was not exercised; it depends on macOS permission and keeping the app bundle at its registered location.

## Single instance and settings location

Bundle and preferences suite: com.yanyangheng.Mousecape. macOS stores preferences under ~/Library/Preferences/com.yanyangheng.Mousecape.plist; use NSUserDefaults rather than directly editing the file. SCMDefaultSize and SCMCloseToStatusBar migrate once from the previous suite. Login-item state remains managed by SMAppService.

The process owns an exclusive flock on ~/Library/Application Support/com.yanyangheng.Mousecape/instance.lock before theme/controller initialization. The file is intentionally not unlinked, and the kernel releases ownership on process exit. Duplicate startup shows “程序已经打开了” with “重新打开” and “取消”. Reopen asks prior instances to terminate normally, allowing restoration; it waits up to ten seconds and never force-kills an instance that refuses termination. New cursor application is blocked until both old-process termination and lock acquisition succeed.

Settings order: login, close action, default size. Status item width 20pt; template symbol 14pt. Build and diff checks passed. Runtime lsof confirmed exclusive lock ownership; duplicate dialog branches were not fully UI-verified because the UI tool failed to resolve the new bundle ID while older builds remained running.

## Settings persistence fix (1.0.1)

Settings now use an explicit atomic plist at ~/Library/Application Support/com.yanyangheng.Mousecape/settings.plist. Missing files create login=false, close-to-status-bar=true, size=32. Old defaults suites no longer override first-run rules. Each edit saves immediately; settings-window close commits all controls and saves again. Write failures are reported. The main window explicitly routes performClose through the saved policy; closing settings never triggers main-window exit policy. Regression tests cover file creation and repeated save/reload of close action and size.
