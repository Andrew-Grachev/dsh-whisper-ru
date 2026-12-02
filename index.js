/**
 * Local Russian-capable speech recognition for DeepSeek Harness (DSH).
 *
 * Registers a `speechToText` provider that runs whisper.cpp (`whisper-cli`) on
 * the host, so recordings never leave the machine.
 *
 * Paths can be overridden by environment variables (DSH_WHISPER_BIN,
 * DSH_WHISPER_MODEL, DSH_WHISPER_CONFIG) or by a small JSON config file.
 */
import { spawn } from 'node:child_process'
import { existsSync, readFileSync } from 'node:fs'
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises'
import { homedir, tmpdir } from 'node:os'
import { join } from 'node:path'

export const name = 'whisper-ru'
export const inject = ['speechToText']

const HOME = homedir()
const CONFIG_PATH =
  process.env.DSH_WHISPER_CONFIG ||
  join(process.env.XDG_CONFIG_HOME || join(HOME, '.config'), 'dsh-whisper-ru', 'config.json')

/** Optional overrides: { "bin": "/path/to/whisper-cli", "model": "/path/to/ggml.bin" } */
function readConfig() {
  try {
    const parsed = JSON.parse(readFileSync(CONFIG_PATH, 'utf8'))
    return parsed && typeof parsed === 'object' ? parsed : {}
  } catch {
    return {}
  }
}

const config = readConfig()

const BIN_CANDIDATES = [
  process.env.DSH_WHISPER_BIN,
  config.bin,
  '/opt/homebrew/bin/whisper-cli',
  '/usr/local/bin/whisper-cli',
  '/opt/local/bin/whisper-cli',
].filter((candidate) => typeof candidate === 'string' && candidate.length > 0)

const dataHome = process.env.XDG_DATA_HOME || join(HOME, '.local', 'share')
const BIN = BIN_CANDIDATES.find((candidate) => existsSync(candidate)) ?? 'whisper-cli'
const MODEL =
  process.env.DSH_WHISPER_MODEL ||
  config.model ||
  join(dataHome, 'whisper', 'ggml-large-v3-turbo.bin')

function run(args, signal) {
  return new Promise((resolve, reject) => {
    const child = spawn(BIN, args, { stdio: ['ignore', 'pipe', 'pipe'] })
    let out = ''
    let err = ''
    child.stdout.on('data', (chunk) => { out += chunk })
    child.stderr.on('data', (chunk) => { err += chunk })
    const onAbort = () => child.kill('SIGKILL')
    signal?.addEventListener('abort', onAbort, { once: true })
    child.on('error', (error) => {
      signal?.removeEventListener('abort', onAbort)
      reject(
        error.code === 'ENOENT'
          ? new Error(
              `whisper-cli не найден: ${BIN}. Установите whisper.cpp (brew install whisper-cpp) ` +
                'или задайте путь в DSH_WHISPER_BIN.',
            )
          : error,
      )
    })
    child.on('close', (code) => {
      signal?.removeEventListener('abort', onAbort)
      if (signal?.aborted) return reject(new Error('transcription cancelled'))
      if (code === 0) return resolve(out)
      reject(new Error(`whisper-cli exited with ${code}: ${err.slice(-400)}`))
    })
  })
}

export function apply(ctx) {
  ctx.effect(() => {
    const unregister = ctx.speechToText.register({
      info: {
        id: 'whisper-ru-local',
        name: 'Whisper large-v3-turbo (русский, локально)',
        location: 'host-local',
        languages: ['ru', 'en', 'auto'],
        setupEstimate: {
          recommendedDiskBytes: 1700000000,
          expectedMemoryBytes: 2000000000,
          minimumMinutes: 0,
          maximumMinutes: 1,
        },
      },
      async transcribe(input, signal) {
        if (!existsSync(MODEL)) {
          throw new Error(
            `Модель whisper не найдена: ${MODEL}. Запустите scripts/setup.sh ` +
              `или задайте путь в ${CONFIG_PATH}.`,
          )
        }
        const started = Date.now()
        const dir = await mkdtemp(join(tmpdir(), 'whisper-ru-'))
        const wav = join(dir, 'audio.wav')
        const prefix = join(dir, 'out')
        try {
          await writeFile(wav, input.audio)
          const language = !input.language || input.language === 'auto' ? 'auto' : input.language
          await run(['-m', MODEL, '-f', wav, '-l', language, '-otxt', '-of', prefix, '-nt', '-np'], signal)
          const raw = await readFile(`${prefix}.txt`, 'utf8')
          const text = raw.replace(/\[[^\]]*\]/g, ' ').replace(/\s+/g, ' ').trim()
          const audioSeconds = input.audio.byteLength / 32000
          return { text, audioSeconds, inferenceSeconds: (Date.now() - started) / 1000 }
        } finally {
          await rm(dir, { recursive: true, force: true })
        }
      },
    })
    return async () => { await unregister() }
  })
}
