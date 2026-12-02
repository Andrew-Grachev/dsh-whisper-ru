#!/usr/bin/env bash
# Готовит локальное распознавание речи для DSH: whisper.cpp + модель ggml.
# Идемпотентен: повторный запуск ничего не ломает и не перекачивает модель.
set -euo pipefail

MODEL_DIR="${DSH_WHISPER_MODEL_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/whisper}"
MODEL="${DSH_WHISPER_MODEL:-$MODEL_DIR/ggml-large-v3-turbo.bin}"
PRIMARY_URL="${DSH_WHISPER_MODEL_URL:-https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin}"
MIRROR_URL="${DSH_WHISPER_MODEL_MIRROR:-https://hf-mirror.com/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin}"

step() { printf '\n==> %s\n' "$*"; }

WHISPER="$(command -v whisper-cli || true)"
if [ -z "$WHISPER" ]; then
  for candidate in /opt/homebrew/bin/whisper-cli /usr/local/bin/whisper-cli; do
    if [ -x "$candidate" ]; then WHISPER="$candidate"; break; fi
  done
fi

if [ -n "$WHISPER" ]; then
  step "whisper.cpp уже установлен: $WHISPER"
else
  case "$(uname -s)" in
    Darwin)
      if ! command -v brew >/dev/null 2>&1; then
        echo "Homebrew не найден. Установите его: https://brew.sh" >&2
        exit 1
      fi
      step "ставлю whisper.cpp через Homebrew"
      brew install whisper-cpp
      WHISPER="$(command -v whisper-cli || true)"
      if [ -z "$WHISPER" ]; then WHISPER="/opt/homebrew/bin/whisper-cli"; fi
      ;;
    Linux)
      cat >&2 <<'EOF'
Установите whisper.cpp вручную и положите whisper-cli в PATH:
  https://github.com/ggerganov/whisper.cpp#quick-start
Например: cmake -B build && cmake --build build -j --config Release
Затем: sudo cp build/bin/whisper-cli /usr/local/bin/
EOF
      exit 1
      ;;
    *)
      echo "Неподдерживаемая платформа: $(uname -s). Нужен whisper-cli в PATH." >&2
      exit 1
      ;;
  esac
fi

mkdir -p "$(dirname "$MODEL")"

if [ -f "$MODEL" ] && [ "$(wc -c < "$MODEL" | tr -d ' ')" -gt 1000000000 ]; then
  step "модель на месте: $MODEL ($(du -h "$MODEL" | cut -f1))"
else
  step "скачиваю модель ggml-large-v3-turbo (≈1,6 ГБ) в $MODEL"
  tmp="$MODEL.part"
  URL="$PRIMARY_URL"
  if ! curl -fL --retry 3 --retry-delay 2 -o "$tmp" "$URL"; then
    echo "Основное зеркало недоступно, пробую $MIRROR_URL" >&2
    curl -fL --retry 5 --retry-delay 2 -o "$tmp" "$MIRROR_URL"
  fi
  mv "$tmp" "$MODEL"
  step "модель скачана: $(du -h "$MODEL" | cut -f1)"
fi

step "готово"
cat <<EOF
Бинарник : $WHISPER
Модель   : $MODEL

Дальше в DSH:
  1. Plugins → Add plugin → каталог этого репозитория
     (или зависимость "@local/dsh-whisper-ru": "github:Andrew-Grachev/dsh-whisper-ru" в package.json профиля)
  2. Проверить, что в cordis.patch.yml профиля ui-voice-input → disabled: false
  3. Перезапустить DSH

Проверка распознавания без DSH:
  ./scripts/verify.sh
EOF
