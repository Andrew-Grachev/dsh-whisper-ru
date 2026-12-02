# dsh-whisper-ru

Локальное распознавание русской речи для [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness) (DSH) на базе **whisper.cpp**.

Плагин регистрирует в DSH провайдера `whisper-ru-local`: запись из интерфейса чата уходит на `whisper-cli`, аудио не покидает машину, интернет нужен только для первой загрузки модели.

- модели: `ggml-large-v3-turbo` (по умолчанию), `ggml-medium`, `ggml-large-v3`;
- языки: `ru`, `en`, `auto`;
- скорость на Apple Silicon: примерно 1 секунда распознавания на 1 секунду речи.

## Требования

| Что | Зачем |
|---|---|
| macOS (Apple Silicon рекомендуется) или Linux | хост, на котором работает DSH |
| [whisper.cpp](https://github.com/ggerganov/whisper.cpp) → `whisper-cli` | распознавание |
| Homebrew (macOS) | установка `whisper-cpp` одной командой |
| DSH с бандлом `@deepseek-ai/dsh-experimental-voice-input-bundle` | интерфейс записи и сервис распознавания |
| ≈ 2 ГБ диска | бинарник + модель 1,6 ГБ |

## Установка

### 1. whisper.cpp и модель

```sh
git clone https://github.com/Andrew-Grachev/dsh-whisper-ru.git
cd dsh-whisper-ru
./scripts/setup.sh
```

`setup.sh` идемпотентен: ставит `whisper-cpp` через Homebrew, если его нет, и скачивает модель в
`${XDG_DATA_HOME:-~/.local/share}/whisper/`. Повторный запуск ничего не ломает.

Можно и вручную:

```sh
brew install whisper-cpp
mkdir -p ~/.local/share/whisper
curl -L -o ~/.local/share/whisper/ggml-large-v3-turbo.bin \
  https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin
```

### 2. Подключить плагин к DSH

**Вариант А — каталог (просто и наглядно).** DSH → **Plugins** → **Add plugin** → выбрать каталог клона.
DSH запомнит путь, поэтому клон нельзя удалять или переносить, пока он используется.

**Вариант Б — прямо из GitHub, без локальной папки.** В `~/.dsh/profiles/<профиль>/package.json`:

```json
{
  "dependencies": {
    "@local/dsh-whisper-ru": "github:Andrew-Grachev/dsh-whisper-ru"
  }
}
```

и затем `pnpm install` в каталоге профиля. Пакет попадёт в `node_modules` из pnpm-хранилища, отдельный клон не нужен.

Чтобы DSH применил бандл, добавьте `@local/dsh-whisper-ru` в `dsh.profile.bundles` того же `package.json` и перезапустите приложение.

### 3. Включить голосовой ввод в профиле

Голосовой ввод в DSH включается построчно. В `~/.dsh/profiles/<профиль>/cordis.patch.yml`
строка интерфейса записи должна быть активна (этот слой применяется последним и перекрывает остальные):

```yaml
- id: ui-voice-input
  disabled: false
```

Провайдер по умолчанию и язык задаёт патч самого бандла (`cordis.patch.yml` этого репозитория):
`defaultProvider: whisper-ru-local`, `language: ru`.

### 4. Перезапустить DSH и проверить

Запишите фразу: в списке источников распознавания должен появиться
**«Whisper large-v3-turbo (русский, локально)»**.

Быстрая проверка самого распознавания, без DSH:

```sh
./scripts/verify.sh
```

Скрипт синтезирует фразу системным голосом (`say`), конвертирует её в WAV 16 кГц и запускает `whisper-cli` — вы увидите распознанный текст в терминале.

## Как это работает

```
кнопка записи в DSH → браузер пишет WAV 16 кГц моно
   → api-speech-to-text (транспорт браузер → хост)
   → сервис speechToText → провайдер whisper-ru-local (index.js)
   → whisper-cli -m <модель> -f <временный wav> -l ru
   → текст обратно в поле ввода
```

`index.js` на каждую запись создаёт временный каталог, пишет туда WAV, запускает `whisper-cli`
и удаляет каталог в `finally`. Отмена записи убивает процесс (`SIGKILL`) и возвращает ошибку
`transcription cancelled`.

## Настройка

Переменные окружения (читаются при загрузке плагина, то есть после перезапуска DSH):

| Переменная | По умолчанию | Назначение |
|---|---|---|
| `DSH_WHISPER_BIN` | `/opt/homebrew/bin/whisper-cli`, затем `/usr/local/bin`, затем `whisper-cli` из `PATH` | путь к бинарнику |
| `DSH_WHISPER_MODEL` | `${XDG_DATA_HOME:-~/.local/share}/whisper/ggml-large-v3-turbo.bin` | путь к файлу модели |
| `DSH_WHISPER_CONFIG` | `${XDG_CONFIG_HOME:-~/.config}/dsh-whisper-ru/config.json` | JSON-файл с теми же настройками |

Приложение, запущенное из Finder, не наследует переменные окружения терминала. Для него удобнее
конфиг-файл:

```json
{ "bin": "/opt/homebrew/bin/whisper-cli", "model": "/Users/you/.local/share/whisper/ggml-medium.bin" }
```

Язык по умолчанию — `ru`; его можно поменять в `cordis.patch.yml` бандла (`language: auto`) или
выбрать вручную в интерфейсе записи.

### Другая модель

Положите ggml-файл рядом с текущей моделью, укажите путь в конфиг-файле и перезапустите DSH:

```json
{ "model": "/Users/you/.local/share/whisper/ggml-medium.bin" }
```

`ggml-medium.bin` — быстрее и чуть менее точно; `ggml-large-v3.bin` — точнее, но медленнее в 2–3 раза.

## Перенос на другую машину

1. `xcode-select --install` и Homebrew (если их нет).
2. `git clone https://github.com/Andrew-Grachev/dsh-whisper-ru.git && cd dsh-whisper-ru && ./scripts/setup.sh`.
3. DSH → **Plugins** → **Add plugin** → каталог клона (или вариант Б из шага 2 установки).
4. Проверить, что в профиле `ui-voice-input` → `disabled: false`.
5. Проверить, что версия `dsh-experimental-voice-input-bundle` совпадает с версией приложения —
   `./scripts/doctor.sh` печатает обе. Если не совпадает, поднять версию бандла в `package.json`
   профиля и выполнить `pnpm install`.
6. Перезапустить DSH и прогнать `./scripts/verify.sh`.

`./scripts/doctor.sh` печатает всё, что нужно для диагностики: версии, пути, наличие модели и то,
куда смотрит профиль.

## Если что-то не работает

| Симптом | Причина | Что делать |
|---|---|---|
| Кнопки записи нет | строка `ui-voice-input` выключена или бандл голосового ввода не установлен | включить строку в `cordis.patch.yml`, проверить `dsh-experimental-voice-input-bundle`, перезапустить DSH |
| `spawn whisper-cli ENOENT` | GUI-приложения не видят `/opt/homebrew/bin` | указать `DSH_WHISPER_BIN` или переустановить whisper.cpp |
| `Модель не найдена` | модель не скачана или лежит в другом месте | `./scripts/setup.sh` или `DSH_WHISPER_MODEL` |
| Распознаёт, но медленно | выбран `large-v3` или слабый CPU | перейти на `ggml-medium.bin` |
| Текст с мусором на тишине | запись без речи | нормально: whisper пытается «услышать» что-то в шуме |
| После обновления DSH голос пропал | версии бандла и приложения разошлись | выровнять версии и `pnpm install` |
| `transcription cancelled` | запись отменена во время распознавания | ожидаемо |

## Обновление

```sh
cd dsh-whisper-ru
git pull
```

Дальше DSH → **Plugins** → переустановить бандл (при установке из каталога достаточно перезапуска).
Если плагин подключён из GitHub, `pnpm-lock.yaml` профиля фиксирует конкретный коммит: чтобы
подтянуть свежий `main`, обновите зависимость в каталоге профиля (`pnpm update @local/dsh-whisper-ru`)
и перезапустите DSH.

## Удаление

1. DSH → **Plugins** → удалить бандл (или убрать зависимость из `package.json` профиля и выполнить `pnpm install`).
2. `rm -rf ~/.dsh/profiles/<профиль>/node_modules/@local/dsh-whisper-ru ~/.local/share/whisper` — если модель больше не нужна.
3. `brew uninstall whisper-cpp` — если не нужен сам whisper.cpp.

## Лицензия

Код — [MIT](LICENSE). `whisper.cpp` — MIT (ggerganov), модели Whisper — MIT (OpenAI), ggml-конвертации — MIT (ggerganov).
