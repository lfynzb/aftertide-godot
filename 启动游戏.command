#!/bin/zsh
cd -- "${0:A:h}"
if [[ -x './.tools/Godot.app/Contents/MacOS/Godot' ]]; then
  exec './.tools/Godot.app/Contents/MacOS/Godot' --path "$PWD"
elif [[ -x '/Applications/Godot.app/Contents/MacOS/Godot' ]]; then
  exec '/Applications/Godot.app/Contents/MacOS/Godot' --path "$PWD"
elif command -v godot >/dev/null; then
  exec godot --path "$PWD"
else
  print '请用 Godot 4.5.1 或兼容版本打开 project.godot。'
  read 'reply?按回车退出'
fi
