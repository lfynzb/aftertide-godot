#!/usr/bin/env python3
"""Package the official Godot 4.5.1 Windows x64 runner and the tested PCK."""
from pathlib import Path
import shutil
import struct
import re
import sys

ROOT = Path(__file__).resolve().parent.parent
if '--with-windows' not in sys.argv:
    raise SystemExit('默认仅交付 macOS；用户明确要求 Windows 时使用 --with-windows。')
PROJECT = (ROOT / 'project.godot').read_text()
VERSION = re.search(r'config/version="([0-9.]+)"', PROJECT).group(1)
if VERSION.count('.')==2 and VERSION.endswith('.0'): VERSION=VERSION[:-2]
RUNNER = ROOT / '.tools/export_templates/windows_release_x86_64.exe'
PACK = ROOT / 'builds/homebound.pck'
OUT = ROOT / 'builds/Windows'/f'余潮信标 {VERSION}'
SAVE_SUBDIRECTORY = re.search(r'config/custom_user_dir_name="([^"]+)"', PROJECT).group(1).replace('/', '\\')
if not RUNNER.is_file() or not PACK.is_file():
    raise SystemExit('Missing official Windows runner or tested homebound.pck')
data = RUNNER.read_bytes()
pe = struct.unpack_from('<I', data, 0x3C)[0]
assert data[:2] == b'MZ' and data[pe:pe+4] == b'PE\0\0'
assert struct.unpack_from('<H', data, pe+4)[0] == 0x8664, 'Expected Windows AMD64'
OUT.mkdir(parents=True, exist_ok=True)
shutil.copy2(RUNNER, OUT / 'Aftertide.exe')
shutil.copy2(PACK, OUT / 'Aftertide.pck')
for name in ['Godot-LICENSE.txt', 'NotoSans-LICENSE.txt']:
    shutil.copy2(ROOT / 'assets' / name, OUT / name)
(OUT / '开始游戏.txt').write_text(
    f'余潮信标  ·  AFTERTIDE  ·  正式版 {VERSION}  ·  Windows x64\n\n'
    '完整解压后双击 Aftertide.exe，和 Aftertide.pck 放在同一目录。\n'
    '从主界面进入搜打撤并选择存档。大厅的行动入口先配装，再选战区和昼夜。无人生还档位各地图独立解锁。\n'
    '新建存档时可参加训练，也可从大厅的设置重开。训练使用独立物资。\n'
    'WASD 移动，Shift 冲刺，鼠标左键射击，右键瞄准，R 装弹。\n'
    'Tab 查看附近的包并切换，F 拿取鼠标指向的物品。空格释放技能，Esc 暂停。\n'
    '装备极昼光剑时，按数字 0 循环切换白、红、蓝、绿、紫五种姿态。\n'
    '任务和港口车库从大厅下方进入。「养成 → 元素觉醒」可给 +100 武器使用核心。「商店 → 黑市」可兑换地区限定弹或自选口径彩弹。\n'
    f'{VERSION} 存档保存在 %APPDATA%\\{SAVE_SUBDIRECTORY}。退出旧版后进入搜打撤，可将 0.2.6 起的旧版旅程复制到对应空槽。\n', encoding='utf-8-sig')
print(f'WINDOWS_PACKAGE_OK: {OUT}')
