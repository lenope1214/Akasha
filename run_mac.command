#!/bin/bash
# Double-click to run Akasha with Godot 4.7 (brew install --cask godot, or Godot.app in /Applications).
cd "$(dirname "$0")"
GODOT="$(command -v godot || true)"
[ -z "$GODOT" ] && [ -x /opt/homebrew/bin/godot ] && GODOT=/opt/homebrew/bin/godot
[ -z "$GODOT" ] && [ -x /Applications/Godot.app/Contents/MacOS/Godot ] && GODOT=/Applications/Godot.app/Contents/MacOS/Godot
if [ -z "$GODOT" ]; then
  echo "Godot 4.7을 찾지 못했습니다. https://godotengine.org/download 에서 설치하거나 'brew install --cask godot' 후 다시 실행하세요."
  read -n 1 -s -r -p "아무 키나 누르면 닫힙니다"
  exit 1
fi
exec "$GODOT" --path .
