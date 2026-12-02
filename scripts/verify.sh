#!/usr/bin/env bash
# Проверяет распознавание речи без DSH: синтезирует фразу и прогоняет её через whisper-cli.
# Использование: ./scripts/verify.sh [путь к wav] [язык, по умолчанию ru]
set -euo pipefail

LANG_CODE="${2:-ru}"
MODEL="${DSH_WHISPER_MODEL:-${XDG_DATA_HOME:-$HOME/.local/share}/whisper/ggml-large-v3-turbo.bin}"

WHISPER="$(command -v whisper-cli || true)"
if [ -z "$WHISPER" ]; then
  for candidate in /opt/homebrew/bin/whisper-cli /usr/local/bin/whisper-cli; do
    if [ -x "$candidate" ]; then WHISPER="$candidate"; break; fi
  done
fi
if [ -z "$WHISPER" ]; then
  echo "whisper-cli не найден. Запустите ./scripts/setup.sh" >&2
  exit 1
fi
if [ ! -f "$MODEL" ]; then
  echo "Модель не найдена: $MODEL. Запустите ./scripts/setup.sh" >&2
  exit 1
fi

WAV="${1:-}"
CLEANUP=""
if [ -z "$WAV" ]; then
  if ! command -v say >/dev/null 2>&1; then
    echo "Нужен путь к WAV-файлу (16 кГц, моно, 16 бит): ./scripts/verify.sh /path/to/audio.wav" >&2
    exit 1
  fi
  tmpdir="$(mktemp -d)"
  CLEANUP="$tmpdir"
  trap 'rm -rf "$CLEANUP"' EXIT
  say -v Milena -o "$tmpdir/test.aiff" "Проверка распознавания русского голоса" 2>/dev/null \
    || say -o "$tmpdir/test.aiff" "Проверка распознавания русского голоса"
  if command -v afconvert >/dev/null 2>&1; then
    afconvert -f WAVE -d LEI16@16000 -c 1 "$tmpdir/test.aiff" "$tmpdir/test.wav"
  elif command -v ffmpeg >/dev/null 2>&1; then
    ffmpeg -loglevel error -y -i "$tmpdir/test.aiff" -ar 16000 -ac 1 -c:a pcm_s16le "$tmpdir/test.wav"
  else
    echo "Нужен afconvert (macOS) или ffmpeg для конвертации в WAV 16 кГц." >&2
    exit 1
  fi
  WAV="$tmpdir/test.wav"
fi

echo "==> whisper-cli: $WHISPER"
echo "==> модель:     $MODEL"
echo "==> файл:       $WAV"
echo
"$WHISPER" -m "$MODEL" -f "$WAV" -l "$LANG_CODE" -nt -np
