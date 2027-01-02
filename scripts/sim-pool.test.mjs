// sim-pool.test.mjs — who gets which permanent simulator, with a pretend simctl (no real device is touched).
// Run:  node --test scripts/sim-pool.test.mjs
import test from 'node:test'
import assert from 'node:assert/strict'
import { mkdtempSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { claim, pool, release } from './sim-pool.mjs'

function world({ closed = [], failing } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'sim-pool-'))
  const devices = [
    ['D10', 'szabad (Atlas 10)'], ['D2', 'szabad (Atlas 2)'],
    ['X', 'iPhone 17 Pro Max'], ['Y', 'Atlas · mezo-r36n9.593'],
  ].map(([udid, name]) => ({ udid, name, state: 'Shutdown', isAvailable: true }))
  const calls = []
  return {
    calls, devices, leaseDir: join(root, 'leases'), worktree: root, gone: join(root, 'gone'),
    isClosed: (i) => closed.includes(i),
    simctl: (verb, udid, name) => {
      if (verb === 'list') return JSON.stringify({ devices: { ios: devices } })
      calls.push(`${verb} ${udid}`)
      if (verb === failing) throw new Error(`${verb} failed`)
      const d = devices.find((x) => x.udid === udid)
      if (verb === 'rename') d.name = name
      else d.state = verb === 'boot' ? 'Booted' : 'Shutdown'
      return ''
    },
  }
}
const names = (w) => pool(w).map((d) => d.name)

test('the pool is only the devices with a pool number, in number order', () => {
  assert.deepEqual(pool(world()).map((d) => d.udid), ['D2', 'D10'])
})

test('a claimed device is emptied, gets the name of the session, then boots', () => {
  const w = world()
  assert.equal(claim(w, 'a', ' Alvás —  egy sor ').udid, 'D2')
  assert.deepEqual(w.calls, ['shutdown D2', 'erase D2', 'rename D2', 'boot D2'])
  assert.deepEqual(names(w), ['Alvás — egy sor (Atlas 2)', 'szabad (Atlas 10)'])
})

test('a claim without a session title is refused', () => {
  const w = world()
  assert.throws(() => claim(w, 'a'), /usage/)
  assert.throws(() => claim(w, 'a', '  '), /usage/)
  assert.deepEqual(w.calls, [])
})

test('two pieces of work never get the same device, even with the same title', () => {
  const w = world()
  assert.notEqual(claim(w, 'a', 'Test').udid, claim(w, 'b', 'Test').udid)
  assert.throws(() => claim(w, 'c', 'Test'), /no free simulator[\s\S]*Atlas 2\): a[\s\S]*Atlas 10\): b/)
})

test('asking again gives the same device, not emptied, and follows a changed title', () => {
  const w = world()
  claim(w, 'a', 'Első név')
  w.calls.length = 0
  assert.equal(claim(w, 'a', 'Első név').udid, 'D2')
  assert.deepEqual(w.calls, [])
  claim(w, 'a', 'Második név')
  assert.deepEqual(w.calls, ['rename D2'])
  assert.equal(names(w)[0], 'Második név (Atlas 2)')
})

test('a closed issue keeps its device while another is free, and loses it when none is', () => {
  const w = world({ closed: ['a'] })
  claim(w, 'a', 'A')
  assert.equal(claim(w, 'b', 'B').udid, 'D10')
  assert.equal(claim(w, 'c', 'C').udid, 'D2')
  assert.deepEqual(names(w), ['C (Atlas 2)', 'B (Atlas 10)'])
})

test('of finished work, the one borrowed first is taken back first', () => {
  const w = world({ closed: ['a', 'b'] })
  claim(w, 'a', 'A'); claim(w, 'b', 'B')
  const file = join(w.leaseDir, 'D2.json')
  writeFileSync(file, JSON.stringify({ ...JSON.parse(readFileSync(file, 'utf8')), since: '2999-01-01T00:00:00.000Z' }))
  assert.equal(claim(w, 'c', 'C').udid, 'D10')
})

test('a device whose worktree is gone is taken back', () => {
  const w = world()
  claim({ ...w, worktree: w.gone }, 'a', 'A')
  claim(w, 'b', 'B')
  assert.equal(claim(w, 'c', 'C').udid, 'D2')
})

test('release empties and frees only this work', () => {
  const w = world()
  claim(w, 'a', 'A'); claim(w, 'b', 'B')
  w.calls.length = 0
  assert.deepEqual(release(w, 'a').map((d) => d.udid), ['D2'])
  assert.deepEqual(w.calls, ['rename D2', 'shutdown D2', 'erase D2'])
  assert.deepEqual(names(w), ['szabad (Atlas 2)', 'B (Atlas 10)'])
  assert.deepEqual(pool(w).map((d) => d.lease?.issue), [undefined, 'b'])
})

test('a device that cannot be emptied is not left taken', () => {
  const w = world({ failing: 'erase' })
  assert.throws(() => claim(w, 'a', 'A'), /erase failed/)
  assert.deepEqual(readdirSync(w.leaseDir), [])
})
