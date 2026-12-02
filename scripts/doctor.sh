#!/usr/bin/env bash
# Печатает всё, что нужно для диагностики: систему, whisper.cpp, модель, привязку к профилю DSH.
set -uo pipefail

MODEL="${DSH_WHISPER_MODEL:-${XDG_DATA_HOME:-$HOME/.local/share}/whisper/ggml-large-v3-turbo.bin}"
PROFILE_DIR="${DSH_PROFILE_DIR:-$HOME/.dsh/profiles/desktop}"

echo "== Система"
uname -sm
sw_vers 2>/dev/null || true

echo
echo "== whisper.cpp"
WHISPER="$(command -v whisper-cli || true)"
if [ -z "$WHISPER" ]; then
  for candidate in /opt/homebrew/bin/whisper-cli /usr/local/bin/whisper-cli; do
    if [ -x "$candidate" ]; then WHISPER="$candidate"; break; fi
  done
fi
if [ -n "$WHISPER" ]; then
  echo "$WHISPER"
  brew list --versions whisper-cpp 2>/dev/null || true
else
  echo "не найден — запустите ./scripts/setup.sh"
fi

echo
echo "== Модель"
if [ -f "$MODEL" ]; then
  echo "$MODEL ($(du -h "$MODEL" | cut -f1))"
else
  echo "нет: $MODEL — запустите ./scripts/setup.sh"
fi

echo
echo "== Профиль DSH"
echo "$PROFILE_DIR"
if [ -f "$PROFILE_DIR/package.json" ]; then
  grep -n 'dsh-whisper-ru' "$PROFILE_DIR/package.json" || echo "плагин не прописан в зависимостях профиля"
  if [ -e "$PROFILE_DIR/node_modules/@local/dsh-whisper-ru" ]; then
    echo "установлен: $(readlink "$PROFILE_DIR/node_modules/@local/dsh-whisper-ru" 2>/dev/null || echo "копия в node_modules")"
  else
    echo "в node_modules отсутствует"
  fi
  VOICE_BUNDLE="$PROFILE_DIR/node_modules/@deepseek-ai/dsh-experimental-voice-input-bundle/package.json"
  if [ -f "$VOICE_BUNDLE" ]; then
    echo "voice-input-bundle: $(grep -o '"version": *"[^"]*"' "$VOICE_BUNDLE" | head -1 | cut -d'"' -f4)"
  else
    echo "voice-input-bundle: не установлен"
  fi
else
  echo "package.json профиля не найден"
fi
if [ -f "$PROFILE_DIR/cordis.patch.yml" ]; then
  echo "ui-voice-input:"
  grep -n -A2 '^- id: ui-voice-input' "$PROFILE_DIR/cordis.patch.yml" 2>/dev/null | sed 's/^/  /' || true
fi

echo
echo "== DSH"
if [ -f "/Applications/DeepSeek Harness.app/Contents/Info.plist" ]; then
  echo "приложение: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' '/Applications/DeepSeek Harness.app/Contents/Info.plist' 2>/dev/null)"
fi
echo "DSH_PROFILE=${DSH_PROFILE:-<не задан>}"
