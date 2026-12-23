// Live preview of a .md or .typ file in a terminal pane: typst renders PNGs, kitty graphics shows them.
// Usage: node preview.mjs FILE [--card]. Updates on save (of the file or anything it includes).
// --card: FILE is generated from a PR (gh-dash/pr-card.sh), so its image paths aren't local files,
//   a new version starts at the top, and one that won't compile is shown as plain text.
// Keys: j/k, arrows or wheel; d/u or space half a page; g/G top/bottom; q quits.
import { execFile } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { stripVTControlCharacters } from 'node:util'

const file = fs.realpathSync(process.argv[2])
const card = process.argv[3] === '--card'
const typ = file.endsWith('.typ')
const template = path.join(import.meta.dirname, 'github.typ')
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'preview-'))
const COLUMN = 1012 // CSS px: widest a portrait page gets, like GitHub's column
const ANSI = ['red', 'green', 'yellow', 'blue', 'magenta', 'cyan'] // palette 1-6
const MAX_PX = 8000 // Ghostty rejects images over 10000px on a side

let root = path.dirname(file)
for (let d = root; ; d = path.dirname(d)) {
  if (fs.existsSync(path.join(d, '.git'))) { root = d; break }
  if (d === path.dirname(d)) break
}

let pane = null // { w, h } in px
let cell = null
const colors = {} // name -> hex, as the terminal reports them
let partial = '' // escape sequence cut off at the end of a read
let pages = [] // { id, data, w, h, top, sent }
let scroll = 0
let error = null
let nextId = 1
let typPpi = 144
let watched = new Map() // path -> mtime
let running = false
let dirty = false // error text is on screen
let again = false

const out = (s) => process.stdout.write(s)
const mtime = (p) => fs.statSync(p, { throwIfNoEntry: false })?.mtimeMs

function typst(args) {
  return new Promise((resolve) =>
    execFile('typst', ['compile', '--diagnostic-format', 'short', ...args], { cwd: root }, (err, _, stderr) =>
      resolve(err ? stderr || err.message : null)))
}

// Device px per CSS px, so body text is about the size of the terminal's.
const pxScale = () => cell.h / 18

async function compile() {
  const dir = fs.mkdtempSync(path.join(tmp, 'out-'))
  const deps = path.join(dir, 'deps.json')
  const scale = pxScale()
  const args = typ
    ? ['--root', root, '--ppi', String(typPpi), file]
    : ['--root', '/', '--ppi', String(72 * scale),
        '--input', `file=${file}`, '--input', `root=${root}`, '--input', `local=${card ? 0 : 1}`, '--input', `colors=${JSON.stringify(colors)}`,
        '--input', `width=${pane.w / scale}`, '--input', `slice=${Math.floor(MAX_PX / scale)}`, template]
  const before = Date.now()
  const err = await typst(['--deps', deps, ...args, path.join(dir, '{0p}.png')])

  let inputs = []
  try { inputs = JSON.parse(fs.readFileSync(deps, 'utf8')).inputs.map((p) => path.resolve(root, p)) } catch {}
  // A failed compile may not list everything, so keep watching what we had.
  const paths = new Set([file, ...inputs, ...(err ? watched.keys() : [])])
  // A file saved while typst ran gets a stale mtime, so the next poll compiles again.
  watched = new Map([...paths].map((p) => { const m = mtime(p); return [p, m > before ? 0 : m] }))

  const fresh = err ? [] : fs.readdirSync(dir).filter((f) => f.endsWith('.png'))
    .sort((a, b) => parseInt(a) - parseInt(b))
    .map((f) => {
      const data = fs.readFileSync(path.join(dir, f))
      return { id: nextId++, data, w: data.readUInt32BE(16), h: data.readUInt32BE(20) }
    })
  fs.rmSync(dir, { recursive: true, force: true })
  return { err, fresh }
}

async function refresh() {
  if (!pane || !cell || Object.keys(colors).length < ANSI.length + 2) return
  if (running) { again = true; return }
  running = true
  do {
    again = false
    let { err, fresh } = await compile()
    if (typ && !err) {
      // Portrait pages get a readable width; slides are fitted whole.
      const w = Math.max(...fresh.map((p) => p.w))
      const h = Math.max(...fresh.map((p) => p.h))
      const fit = Math.min(pane.w / w, MAX_PX / h, w > h ? pane.h / h : (COLUMN * pxScale()) / w)
      if (Math.abs(fit - 1) > 0.01) {
        typPpi *= fit
        ;({ err, fresh } = await compile())
      }
    }
    error = err
    if (!err) {
      const old = pages
      let top = 0
      for (const p of fresh) { p.top = top; top += p.h + (typ ? cell.h : 0) }
      pages = fresh
      draw(old)
    } else draw()
  } while (again)
  running = false
}

function send(p) {
  const b64 = p.data.toString('base64')
  for (let i = 0; i < b64.length; i += 4096) {
    const more = i + 4096 < b64.length ? 1 : 0
    out(`\x1b_G${i === 0 ? `a=t,f=100,i=${p.id},` : ''}q=2,m=${more};${b64.slice(i, i + 4096)}\x1b\\`)
  }
  p.sent = true
}

function drop(p) {
  if (p.sent) out(`\x1b_Ga=d,d=I,i=${p.id},q=2\x1b\\`)
  p.sent = false
}

function draw(old = []) {
  const viewH = process.stdout.rows * cell.h
  const last = pages.at(-1)
  scroll = Math.max(0, Math.min(scroll, last ? last.top + last.h - viewH : 0))
  if (error) {
    pages.forEach(drop)
    dirty = true
    const plain = card ? stripVTControlCharacters(fs.readFileSync(file, 'utf8')).split('\n').slice(0, process.stdout.rows - 4).join('\n') : ''
    out(`\x1b[2J\x1b[H${plain}\n\x1b[31m${error.trim()}\x1b[0m`.replace(/\n/g, '\r\n'))
    return
  }
  out('\x1b[?2026h')
  // Clearing the screen also deletes the loaded images, so only do it when no page is loaded.
  if (dirty) out('\x1b[2J')
  dirty = false
  for (const p of pages) {
    const from = Math.max(p.top, scroll)
    const to = Math.min(p.top + p.h, scroll + viewH)
    if (to <= from) { drop(p); continue }
    if (!p.sent) send(p)
    const y = from - scroll
    const x = Math.max(0, Math.floor((pane.w - p.w) / 2 / cell.w))
    out(`\x1b[${Math.floor(y / cell.h) + 1};${x + 1}H\x1b_Ga=p,i=${p.id},p=1,x=0,y=${from - p.top},w=${p.w},h=${to - from},Y=${y % cell.h},C=1,q=2\x1b\\`)
  }
  old.forEach(drop)
  out('\x1b[?2026l')
}

function quit() {
  out('\x1b_Ga=d,d=A,q=2\x1b\\\x1b[?2031l\x1b[?1006l\x1b[?1000l\x1b[?25h\x1b[?1049l')
  fs.rmSync(tmp, { recursive: true, force: true })
  if (card) {
    // Rex kills pr-card.sh's loop with the pane, so clean up here. rmdir only removes an empty folder.
    try { fs.rmSync(file, { force: true }); fs.rmdirSync(path.dirname(file)) } catch {}
  }
  process.exit()
}

// Replies come back in order, so the size arrives last, once the colors are known.
const ask = () => out(`\x1b]10;?\x07\x1b]11;?\x07${ANSI.map((_, i) => `\x1b]4;${i + 1};?\x07`).join('')}\x1b[16t\x1b[14t`)

process.stdin.setRawMode(true).setEncoding('utf8').on('data', (chunk) => {
  let s = partial + chunk
  partial = s.match(/\x1b(?:[\]_][^\x1b\x07]*\x1b?|\[[<?\d;]*)?$/)?.[0] ?? ''
  s = s.slice(0, s.length - partial.length)
  let m, stale = false
  for (const [, code, r, g, b] of s.matchAll(/\x1b\](10|11|4;\d+);rgb:(\w\w)\w*\/(\w\w)\w*\/(\w\w)/g)) {
    colors[{ 10: 'fg', 11: 'bg' }[code] ?? ANSI[code.slice(2) - 1]] = `#${r}${g}${b}`
  }
  if ((m = s.match(/\x1b\[6;(\d+);(\d+)t/))) cell = { h: +m[1], w: +m[2] }
  if ((m = s.match(/\x1b\[4;(\d+);(\d+)t/))) { pane = { h: +m[1], w: +m[2] }; stale = true }
  if (/\x1b\[\?997;\dn/.test(s)) ask() // the theme switched between light and dark
  if (stale) refresh()

  const half = Math.floor(process.stdout.rows / 2)
  let rows = 0
  for (const [, b] of s.matchAll(/\x1b\[<(\d+);\d+;\d+M/g)) rows += b === '64' ? -3 : b === '65' ? 3 : 0
  for (const [key] of s.replace(/\x1b[\]_][^\x1b\x07]*(?:\x1b\\|\x07)|\x1b\[[<?\d;]+[A-Za-z]/g, '').matchAll(/\x1b[[O][A-D]|[^\x1b]/g)) {
    if (key === 'q' || key === '\x03') return quit()
    if (key === 'j' || /^\x1b.B$/.test(key)) rows += 2
    if (key === 'k' || /^\x1b.A$/.test(key)) rows -= 2
    if (key === 'd' || key === ' ' || key === '\x04') rows += half
    if (key === 'u' || key === '\x15') rows -= half
    if (key === 'g') rows = -Infinity
    if (key === 'G') rows = Infinity
  }
  if (rows && cell && !error) { scroll += rows * cell.h; draw() }
})
process.stdout.on('resize', ask)
for (const sig of ['SIGTERM', 'SIGHUP']) process.on(sig, quit)
setInterval(() => {
  if (running || ![...watched].some(([p, m]) => mtime(p) !== m)) return
  if (card) scroll = 0
  refresh()
}, 200)

out('\x1b[?1049h\x1b[?25l\x1b[2J\x1b[?1000h\x1b[?1006h\x1b[?2031h')
ask()
