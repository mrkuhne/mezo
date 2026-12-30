// lint-ios-haptics.test.mjs — what the silent-touch check of the iPhone app finds, and what it lets through (mezo-r36n9.590).
// Run:  node --test scripts/lint-ios-haptics.test.mjs
import test from 'node:test'
import assert from 'node:assert/strict'
import { check } from './lint-ios-haptics.mjs'

const lines = (src) => check(src).map((f) => f.line)

test('a control that nothing plays for is found', () => {
  for (const src of [
    'Button("Mentem") { save() }',
    'Button { save() } label: { Text("Mentem") }\n    .buttonStyle(.plain)',
    'Toggle("Értesítés", isOn: $on)',
    'Stepper("Adag", value: $n, in: 1...9)',
    'Slider(value: $x, in: 0...1)',
    'Picker("Nap", selection: $day) { rows }',
    'DatePicker("Kezdés", selection: $at)',
    'Menu { items } label: { dots }',
    'Menu { items } label: { dots }.buttonStyle(PCPlain())',   // a style never sees the tap that opens a menu
    'ShareLink(item: text) { icon }',
    'PasteButton(payloadType: String.self) { take($0) }',
    'DragGesture(minimumDistance: 0).onChanged { move($0) }',
    'VStack { Page().alert("Törlöd?", isPresented: $ask) { Button("Törlöm") { remove() } } }.buttonStyle(PCPress())',
    'Card().onTapGesture { open() }',
    'Text("x").sensoryFeedback(.selection, trigger: n)',
    'let g = UIImpactFeedbackGenerator(style: .light)',
  ]) assert.notDeepEqual(lines(src), [], src)
})

test('the felt ways pass', () => {
  for (const src of [
    'Button("Mentem") { save() }\n    .padding()\n    .buttonStyle(PCPress(.primary))',
    'PCSystemButton("Törlöm", role: .destructive) { remove() }',
    'Toggle("Értesítés", isOn: $on.haptic())',
    'DatePicker("Kezdés", selection: $at.haptic())',
    'Menu { PCSystemButton("Csere", action: swap) } label: { dots }\n    .pcOpenTap()',
    'ShareLink(item: text) { icon }.buttonStyle(PCPlain())',
    'PasteButton(payloadType: String.self) { PCHaptics.play(.tap); take($0) }',
    'DragGesture(minimumDistance: 0).onChanged { PCHaptics.play(.step); move($0) }',
    'VStack { Button("Mentem") { save() } }.buttonStyle(PCPress())',
    'Card().pcTap { open() }',
    'Text("x").pcHaptic(.success, trigger: n)',
  ]) assert.deepEqual(check(src), [], src)
})

test('comments and strings are not code, and the line number is the source one', () => {
  assert.deepEqual(check('// Button("a") { }\nlet s = "Button { }"\n/* Toggle("a", isOn: $b) */'), [])
  assert.deepEqual(lines('let a = 1\n\nToggle("a", isOn: $b)'), [3])
})

test('a stated reason opts one line out', () => {
  assert.deepEqual(check('Toggle("a", isOn: $b) // haptic: none, the parent plays it'), [])
  assert.notDeepEqual(check('Toggle("a", isOn: $b) // haptic: none,'), [])
})
