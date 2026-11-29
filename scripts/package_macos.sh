#!/bin/zsh
# Local macOS application using the official Godot universal release template.
set -e
cd -- "${0:A:h:h}"
HOMEWARD_GODOT_BIN="${HOMEWARD_GODOT_BIN:-./.tools/Godot.app/Contents/MacOS/Godot}"
HOMEWARD_GAME_BIN="${HOMEWARD_GAME_BIN:-./.tools/export_templates/macos/macos_template.app/Contents/MacOS/godot_macos_release.universal}"
[[ -f "$HOMEWARD_GAME_BIN" ]] || { print '缺少官方 macOS release 导出模板。'; exit 1; }
mkdir -p builds
"$HOMEWARD_GODOT_BIN" --headless --log-file /tmp/homebound-export.log --path "$PWD" --export-pack macOS builds/homebound.pck
export HOMEWARD_GAME_BIN
python3 - <<'PY'
from pathlib import Path
import os,shutil,plistlib,re,subprocess
root=Path.cwd()
version=re.search(r'config/version="([0-9.]+)"',(root/'project.godot').read_text()).group(1)
label=version[:-2] if version.count('.')==2 and version.endswith('.0') else version
app=root/'builds/macOS'/f'余潮信标 {label}.app'
mac=app/'Contents/MacOS'; res=app/'Contents/Resources'
mac.mkdir(parents=True,exist_ok=True); res.mkdir(parents=True,exist_ok=True)
shutil.copy2(os.environ['HOMEWARD_GAME_BIN'],mac/'Godot')
shutil.copy2(root/'builds/homebound.pck',res/'homebound.pck')
for name in ['Aftertide.icns','Godot-LICENSE.txt','NotoSans-LICENSE.txt']: shutil.copy2(root/'assets'/name,res/name)
privacy=root/'.tools/export_templates/macos/macos_template.app/Contents/Resources/PrivacyInfo.xcprivacy'
if privacy.exists(): shutil.copy2(privacy,res/privacy.name)
info={'CFBundleExecutable':'Aftertide','CFBundleIdentifier':'games.homebound.fogshore.v40','LSApplicationCategoryType':'public.app-category.games','CFBundleName':f'余潮信标 {label}','CFBundleDisplayName':f'余潮信标 {label}','CFBundleShortVersionString':version,'CFBundleVersion':version.replace('.',''),'CFBundlePackageType':'APPL','NSHighResolutionCapable':True,'LSMinimumSystemVersion':'12.0','CFBundleIconFile':'Aftertide.icns','NSLocalNetworkUsageDescription':'合作搜打撤需要连接局域网队友或指定的中继服务器。'}
with (app/'Contents/Info.plist').open('wb') as f: plistlib.dump(info,f)
(mac/'Aftertide').write_text('#!/bin/zsh\nAPP_BIN="${0:A:h}"\nexec "$APP_BIN/Godot" --main-pack "$APP_BIN/../Resources/homebound.pck" "$@"\n')
os.chmod(mac/'Aftertide',0o755)
subprocess.run(['codesign','--force','--deep','--sign','-',str(app)],check=True)
print(f'已更新 {app.relative_to(root)}')
PY
