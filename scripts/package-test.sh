#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source_app="${1:-dist/unsigned/Mousecape.app}"
[ "$(lipo -archs "$source_app/Contents/MacOS/Mousecape")" = arm64 ]
mkdir -p dist
out="$(mktemp -d "$PWD/dist/release-arm64-XXXXXX")"
stage="$out/Mousecape"
mkdir "$stage"
ditto "$source_app" "$stage/Mousecape.app"
cp LICENSE "$stage/LICENSE.txt"
cp Mousecape/Mousecape/SCMTheme/作者说明.txt "$stage/主题作者说明.txt"
cat > "$stage/安装说明.txt" <<'TEXT'
Mousecape 1.0.1 · Apple 芯片版

本版本采用临时签名，未经过 Apple 公证。仅支持 Apple 芯片 Mac。
系统最低 macOS 12；登录启动功能需要 macOS 13 或以上，尚未完成跨机器验证。

安装：将 Mousecape.app 复制到“应用程序”文件夹，然后打开。
若系统提示无法验证开发者，确认文件由你信任的朋友提供后，前往
“系统设置 → 隐私与安全性”选择“仍要打开”。受管理的电脑可能不允许此操作。
不要关闭系统全局安全保护，也不需要安装任何根证书。

正常退出会尝试恢复之前的鼠标指针。先退出其他指针工具，避免互相覆盖。
若退出时提示恢复失败，请重试恢复。强制退出和崩溃不保证执行恢复逻辑。
请保留许可证和主题作者说明，不得商用。
TEXT
export SCM_TEST_APP="$stage/Mousecape.app"
python3 <<'PY'
import os,pathlib,subprocess
root=pathlib.Path(os.environ['SCM_TEST_APP'])
def sign(p):
 subprocess.run(['codesign','--force','--sign','-','--timestamp=none','--options','0',str(p)],check=True)
magic={b'\xcf\xfa\xed\xfe',b'\xce\xfa\xed\xfe',b'\xca\xfe\xba\xbe',b'\xbe\xba\xfe\xca'}
for p in sorted(root.rglob('*'),key=lambda p:len(p.parts),reverse=True):
 if p.is_file() and not p.is_symlink():
  with p.open('rb') as f: header=f.read(4)
  if header in magic:
   assert subprocess.check_output(['lipo','-archs',str(p)],text=True).strip()=='arm64',str(p)
   sign(p)
for p in sorted(root.rglob('*'),key=lambda p:len(p.parts),reverse=True):
 if p.is_dir() and not p.is_symlink() and p.suffix in {'.app','.framework','.xpc'}: sign(p)
sign(root)
PY
codesign --verify --deep --strict --verbose=2 "$stage/Mousecape.app"
ditto -c -k --keepParent "$stage" "$out/Mousecape-1.0.1-arm64.zip"
# The DMG root contains only the app, installation guide, and Applications link.
# Attribution and license remain within the app's Resources directory.
dmg_stage="$out/DMG"
mkdir "$dmg_stage"
ditto "$stage/Mousecape.app" "$dmg_stage/Mousecape.app"
cp "$stage/安装说明.txt" "$dmg_stage/安装说明.txt"
ln -s /Applications "$dmg_stage/Applications"
hdiutil create -volname 'Mousecape' -srcfolder "$dmg_stage" -format UDZO "$out/Mousecape-1.0.1-arm64.dmg"
hdiutil verify "$out/Mousecape-1.0.1-arm64.dmg"
(cd "$out" && shasum -a 256 ./*.zip ./*.dmg > SHA256SUMS.txt)
printf '%s\n' "$out" > dist/latest-test-path.txt
printf '\nPackages: %s\n' "$out"
