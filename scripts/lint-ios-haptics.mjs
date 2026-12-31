#!/usr/bin/env node
// Every touch in the Atlas app is felt, through one player (mezo-r36n9.590): `PCHaptics` in BoopDesign.
// Fails when a page makes its own haptic, or when a tappable control would stay silent:
//   - `.sensoryFeedback(` / `…FeedbackGenerator(`  → `PCHaptics.play`, `.pcHaptic`
//   - `.buttonStyle(.plain)` and the other system styles → `PCPlain()`, `PCPress()`
//   - a `Button` with no button style on it or around it → `PCPlain()`; in a menu, an alert or a confirmation: `PCSystemButton`
//   - `.onTapGesture` that plays nothing → `.pcTap`
//   - `Toggle` / `Stepper` / `Slider` / `Picker` / `DatePicker` on a silent binding → `$value.haptic()`
//   - a `Menu` without `.pcOpenTap()` (its opening), a `ShareLink` without a felt button style
//   - a `PasteButton` whose closure plays nothing, a file with a `DragGesture` that plays nothing at all
//   - a paged `TabView`, or a `scrollPosition(id:)` strip, on a silent binding → `.haptic()` / `.hapticPage()`
// A line that must stay silent carries `// haptic: none, <why>`.
// Usage: node scripts/lint-ios-haptics.mjs [root...]    (default: the app and its design kit)
import { readFileSync, readdirSync, statSync, realpathSync } from 'node:fs'
import { join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOTS = ['ios/Boop', 'ios/BoopKit/Sources/BoopDesign']
const PLAYER = 'PCHaptics.swift'

/** The source with comments and string contents blanked out (same length, same lines), so braces can be counted. */
export function mask(src) {
  const out = src.split('')
  const blank = (a, b) => { for (let i = a; i < b; i++) if (out[i] !== '\n') out[i] = ' ' }
  let i = 0
  const string = (at) => {          // `at` is on the opening quote; returns the index after the closing one
    const triple = src.startsWith('"""', at)
    let j = at + (triple ? 3 : 1), from = j
    while (j < src.length) {
      if (src[j] === '\\' && src[j + 1] === '(') {
        blank(from, j)
        let depth = 0
        out[j] = ' '; j += 1
        do {
          if (src[j] === '"') { const e = string(j); j = e; continue }
          if (src[j] === '(') depth += 1
          if (src[j] === ')') depth -= 1
          j += 1
        } while (depth > 0 && j < src.length)
        from = j
        continue
      }
      if (src[j] === '\\') { j += 2; continue }
      if (triple ? src.startsWith('"""', j) : src[j] === '"') { blank(from, j); return j + (triple ? 3 : 1) }
      j += 1
    }
    return j
  }
  while (i < src.length) {
    if (src.startsWith('//', i)) { const e = src.indexOf('\n', i); const j = e < 0 ? src.length : e; blank(i, j); i = j; continue }
    if (src.startsWith('/*', i)) {
      let depth = 0, j = i
      do {
        if (src.startsWith('/*', j)) { depth += 1; j += 2 } else if (src.startsWith('*/', j)) { depth -= 1; j += 2 } else j += 1
      } while (depth > 0 && j < src.length)
      blank(i, j); i = j; continue
    }
    if (src[i] === '#' && /^#+"/.test(src.slice(i, i + 8))) {        // a raw string: #"…"#
      const hashes = src.slice(i).match(/^#+/)[0]
      const e = src.indexOf('"' + hashes, i + hashes.length + 1)
      const j = e < 0 ? src.length : e
      blank(i + hashes.length + 1, j); i = j + 1 + hashes.length; continue
    }
    if (src[i] === '"') { i = string(i); continue }
    i += 1
  }
  return out.join('')
}

const OPEN = { '(': ')', '{': '}', '[': ']' }
/** The index after the bracket that closes the one at `at`. */
function closing(s, at) {
  const stack = []
  for (let i = at; i < s.length; i++) {
    if (OPEN[s[i]]) stack.push(OPEN[s[i]])
    else if (s[i] === stack.at(-1)) { stack.pop(); if (!stack.length) return i + 1 }
  }
  return s.length
}
const space = (s, i) => { while (i < s.length && /\s/.test(s[i])) i += 1; return i }

/** The end of a call: its arguments and trailing closures, `label:` ones included. `at` is just after the name. */
function callEnd(s, at) {
  let i = at, j = space(s, i)
  if (s[j] === '(') i = closing(s, j)
  j = space(s, i)
  if (s[j] === '{') {
    i = closing(s, j)
    for (;;) {
      const m = /^\s*\w+:\s*\{/.exec(s.slice(i, i + 80))
      if (!m) break
      i = closing(s, i + m[0].length - 1)
    }
  }
  return i
}

/** The names and the text of the modifiers chained after `at` (`#if` lines between them are skipped). */
function chain(s, at) {
  const mods = []
  let i = at
  for (;;) {
    let j = space(s, i)
    const directive = /^#(if|elseif|else|endif)[^\n]*/.exec(s.slice(j, j + 200))
    if (directive) { i = j + directive[0].length; continue }
    const m = /^\??\.(\w+)/.exec(s.slice(j, j + 80))
    if (!m) return mods
    const end = callEnd(s, j + m[0].length)
    mods.push({ name: m[1], text: s.slice(j, end) })
    i = end
  }
}
/** What the system draws: a button style put around it does not reach the buttons in it. */
const SYSTEM = ['alert', 'confirmationDialog', 'contextMenu', 'toolbar', 'swipeActions']
const styled = (mods) => mods.some((m) => m.name === 'buttonStyle')

/** The name of the modifier the closure at `at` belongs to: `.alert("…", isPresented: $x) {` → `alert`. */
function owner(s, at) {
  let i = at - 1
  while (/\s/.test(s[i] ?? '')) i -= 1
  if (s[i] === ')') {
    let depth = 0
    for (; i >= 0; i--) {
      if (s[i] === ')') depth += 1
      else if (s[i] === '(' && --depth === 0) break
    }
    i -= 1
  }
  return /\.(\w+)$/.exec(s.slice(Math.max(0, i - 40), i + 1))?.[1]
}

/** True when a block around `at` puts a button style on everything in it. */
function styledAround(s, at) {
  let depth = 0
  for (let i = at - 1; i >= 0; i--) {
    if (s[i] === '}' || s[i] === ')') depth += 1
    else if (s[i] === '{' || s[i] === '(') {
      if (depth) { depth -= 1; continue }
      if (s[i] === '{' && SYSTEM.includes(owner(s, i))) return false
      // the end of the whole call this bracket belongs to: a later closure (`foot: { … }`) may still follow it
      let end = closing(s, i)
      for (;;) {
        const more = /^\s*(\w+:\s*)?\{/.exec(s.slice(end, end + 80))
        if (!more) break
        end = closing(s, end + more[0].length - 1)
      }
      if (styled(chain(s, end))) return true
    }
  }
  return false
}

export function check(src) {
  const s = mask(src)
  const lines = src.split('\n')
  const found = []
  const add = (at, what) => {
    const line = s.slice(0, at).split('\n').length
    if (!/\/\/ haptic: none, \S/.test(lines[line - 1])) found.push({ line, what })
  }
  const each = (re, f) => { for (const m of s.matchAll(re)) f(m, m.index) }

  each(/\.sensoryFeedback\(/g, (_, at) => add(at, 'own haptic: use `.pcHaptic(…, trigger:)`'))
  each(/FeedbackGenerator\(/g, (_, at) => add(at, 'own haptic: use `PCHaptics.play(…)`'))
  each(/\.buttonStyle\(\s*\.\w+/g, (_, at) => add(at, 'a system button style is silent: use `PCPlain()`'))
  each(/\.onTapGesture\b/g, (_, at) => {
    if (!s.slice(at, callEnd(s, at + '.onTapGesture'.length)).includes('PCHaptics.play')) add(at, 'silent tap: use `.pcTap`')
  })
  each(/(?<![\w.])(SwiftUI\.)?Button\b(?=\s*[({])/g, (m, at) => {
    const end = callEnd(s, at + m[0].length)
    if (s.slice(at, end).includes('PCHaptics.play')) return
    if (styled(chain(s, end)) || styledAround(s, at)) return
    add(at, 'silent button: give it `PCPlain()`; a menu, alert or confirmation answer is a `PCSystemButton`')
  })
  each(/(?<![\w.])(Toggle|Stepper|Slider|Picker|DatePicker)\b(?=\s*[({])/g, (m, at) => {
    if (!/\.haptic\(/.test(s.slice(at, callEnd(s, at + m[0].length)))) add(at, `silent ${m[1]}: put \`.haptic()\` on its binding`)
  })
  each(/(?<![\w.])Menu\b(?=\s*[({])/g, (m, at) => {
    const mods = chain(s, callEnd(s, at + m[0].length))
    if (!mods.some((x) => x.name === 'pcOpenTap')) add(at, 'silent menu: its opening needs `.pcOpenTap()`')
  })
  each(/(?<![\w.])ShareLink\b(?=\s*[({])/g, (m, at) => {
    if (!styled(chain(s, callEnd(s, at + m[0].length)))) add(at, 'silent share button: give it `PCPlain()`')
  })
  each(/(?<![\w.])PasteButton\b(?=\s*[({])/g, (m, at) => {
    if (!s.slice(at, callEnd(s, at + m[0].length)).includes('PCHaptics.play')) add(at, 'silent paste button: play `.tap` in its closure')
  })
  each(/(?<![\w.])DragGesture\(/g, (_, at) => {
    if (!/PCHaptics\.play|\.pcHaptic\(/.test(s)) add(at, 'silent drag: `PCHaptics.play` when it picks up, moves a notch or turns a page')
  })
  each(/(?<![\w.])TabView\b(?=\s*\()/g, (m, at) => {
    const head = s.slice(at, closing(s, space(s, at + m[0].length)))
    if (/selection:/.test(head) && !/\.haptic\(/.test(head)) add(at, 'silent pages: put `.haptic()` on the selection')
  })
  each(/\.scrollPosition\((?=\s*id:)/g, (m, at) => {
    const call = s.slice(at, closing(s, at + m[0].length - 1))
    if (!/\.haptic(Page)?\(/.test(call)) add(at, 'silent strip: put `.hapticPage()` on the position')
  })
  return found.sort((a, b) => a.line - b.line)
}

function* swiftFiles(dir) {
  for (const name of readdirSync(dir).sort()) {
    const path = join(dir, name)
    if (statSync(path).isDirectory()) yield* swiftFiles(path)
    else if (name.endsWith('.swift') && name !== PLAYER) yield path
  }
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const roots = process.argv.slice(2)
  let files = 0, bad = 0
  for (const root of roots.length ? roots : ROOTS) {
    for (const path of swiftFiles(root)) {
      files += 1
      for (const { line, what } of check(readFileSync(path, 'utf8'))) { bad += 1; console.error(`${relative('.', path)}:${line}: ${what}`) }
    }
  }
  if (bad) { console.error(`\n✗ ${bad} silent or home-made haptic(s) in ${files} files (kanon.md §8).`); process.exit(1) }
  console.log(`✓ every touch is felt: ${files} files, one haptic player.`)
}
