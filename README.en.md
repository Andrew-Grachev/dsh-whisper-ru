# dsh-whisper-ru

Local Russian speech recognition for [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness) (DSH), powered by **whisper.cpp**. Audio is transcribed on your own machine and never uploaded.

The bundle registers a DSH `speechToText` provider named `whisper-ru-local` (languages `ru`, `en`, `auto`). On every recording it runs `whisper-cli` against a local ggml model and returns plain text to the composer.

> Русская версия с подробностями: [README.md](README.md).

## Requirements

- macOS (Apple Silicon recommended) or Linux
- [whisper.cpp](https://github.com/ggerganov/whisper.cpp) (`whisper-cli` in `PATH` or under `/opt/homebrew/bin`)
- Homebrew on macOS
- DSH with `@deepseek-ai/dsh-experimental-voice-input-bundle`
- ~2 GB of disk (model is 1.6 GB)

## Install

```sh
git clone https://github.com/Andrew-Grachev/dsh-whisper-ru.git
cd dsh-whisper-ru
./scripts/setup.sh          # whisper.cpp + ggml-large-v3-turbo
./scripts/verify.sh         # transcribe a synthesized phrase
```

Connect the bundle to DSH:

1. **Plugins → Add plugin** → pick this directory, then restart DSH.
   Or, without keeping a local clone, add `"@local/dsh-whisper-ru": "github:Andrew-Grachev/dsh-whisper-ru"`
   to `~/.dsh/profiles/<profile>/package.json` (dependencies and `dsh.profile.bundles`) and run `pnpm install`.
2. Make sure the profile's `cordis.patch.yml` keeps `ui-voice-input` enabled:

   ```yaml
   - id: ui-voice-input
     disabled: false
   ```

3. Record a phrase; the provider appears as **“Whisper large-v3-turbo (русский, локально)”**.

## Configuration

| Variable | Default | Meaning |
|---|---|---|
| `DSH_WHISPER_BIN` | `/opt/homebrew/bin/whisper-cli`, `/usr/local/bin`, then `PATH` | binary path |
| `DSH_WHISPER_MODEL` | `${XDG_DATA_HOME:-~/.local/share}/whisper/ggml-large-v3-turbo.bin` | model path |
| `DSH_WHISPER_CONFIG` | `${XDG_CONFIG_HOME:-~/.config}/dsh-whisper-ru/config.json` | JSON overrides: `{"bin": "...", "model": "..."}` |

GUI-launched apps do not inherit shell environment variables; use the JSON config file there.

Language defaults to `ru` and is set by the bundle patch (`language: ru`); switch to `auto` for mixed speech.

## Other models

`ggml-medium.bin` is faster and slightly less accurate; `ggml-large-v3.bin` is slower and more accurate. Point `model` in the config file at any ggml model, then restart DSH.

## Troubleshooting

- `spawn whisper-cli ENOENT` → set `bin` in the config file or reinstall whisper.cpp.
- “Модель whisper не найдена” → run `./scripts/setup.sh` or set `model`.
- Voice button missing → `ui-voice-input` is disabled, or the voice-input bundle is not installed.
- Voice stopped working after a DSH update → align `dsh-experimental-voice-input-bundle` with the app version and `pnpm install` in the profile.
- Run `./scripts/doctor.sh` to print versions, paths and profile wiring.

## Updating

```sh
cd dsh-whisper-ru && git pull
```

Then reinstall the bundle from **Plugins** (or just restart DSH for a directory install). For the
GitHub dependency the profile's `pnpm-lock.yaml` pins a commit; run `pnpm update @local/dsh-whisper-ru`
in the profile directory to follow `main`, then restart DSH.

## Uninstall

Remove the bundle in **Plugins**, delete `~/.local/share/whisper`, and `brew uninstall whisper-cpp` if it is no longer needed.

## License

MIT. whisper.cpp is MIT (ggerganov); Whisper models are MIT (OpenAI).
