// sim-pool.test.mjs — who gets which permanent simulator, with a pretend simctl (no real device is touched).
// Run:  node --test scripts/sim-pool.test.mjs
import test from 'node:test'
import assert from 'node:assert/strict'
import { mkdtempSync, readdirSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { claim, pool, release } from './sim-pool.mjs'

function world({ closed = [], failing } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'sim-pool-'))
  const devices = [
    ['L2', 'Atlas készlet · nagy 2'], ['L1', 'Atlas készlet · nagy 1'], ['S1', 'Atlas készlet · kicsi 1'],
    ['X', 'iPhone 17 Pro Max'], ['Y', 'Atlas · mezo-r36n9.593'],
  ].map(([udid, name]) => ({ udid, name, state: 'Shutdown', isAvailable: true }))
  const calls = []
  return {
    calls, root, leaseDir: join(root, 'leases'), worktree: root, isClosed: (i) => closed.includes(i),
    simctl: (verb, udid) => {
      if (verb === 'list') return JSON.stringify({ devices: { ios: devices } })
      calls.push(`${verb} ${udid}`)
      if (verb === failing) throw new Error(`${verb} failed`)
      devices.find((d) => d.udid === udid).state = verb === 'boot' ? 'Booted' : 'Shutdown'
      return ''
    },
  }
}

test('the pool is only the devices with the pool name, in order', () => {
  assert.deepEqual(pool(world()).map((d) => d.udid), ['L1', 'L2', 'S1'])
})

test('a claimed device is emptied first, then booted', () => {
  const w = world()
  assert.equal(claim(w, 'large', 'a').udid, 'L1')
  assert.deepEqual(w.calls, ['shutdown L1', 'erase L1', 'boot L1'])
})

test('two pieces of work never get the same device', () => {
  const w = world()
  assert.notEqual(claim(w, 'large', 'a').udid, claim(w, 'large', 'b').udid)
  assert.throws(() => claim(w, 'large', 'c'), /no free large[\s\S]*nagy 1: a[\s\S]*nagy 2: b/)
})

test('asking again gives the same device and does not empty it', () => {
  const w = world()
  claim(w, 'large', 'a')
  w.calls.length = 0
  assert.equal(claim(w, 'large', 'a').udid, 'L1')
  assert.deepEqual(w.calls, [])
})

test('a closed issue keeps its device while another is free, and loses it when none is', () => {
  const w = world({ closed: ['a'] })
  claim(w, 'large', 'a')
  assert.equal(claim(w, 'large', 'b').udid, 'L2')
  assert.equal(claim(w, 'large', 'c').udid, 'L1')
  assert.equal(pool(w)[0].lease.issue, 'c')
})

test('a device whose worktree is gone is taken back', () => {
  const w = world()
  claim({ ...w, worktree: join(w.root, 'gone') }, 'small', 'a')
  assert.equal(claim(w, 'small', 'b').udid, 'S1')
})

test('release empties and frees only this work, and only the size asked for', () => {
  const w = world()
  claim(w, 'large', 'a'); claim(w, 'small', 'a'); claim(w, 'large', 'b')
  w.calls.length = 0
  assert.deepEqual(release(w, 'a', 'small').map((d) => d.udid), ['S1'])
  assert.deepEqual(w.calls, ['shutdown S1', 'erase S1'])
  assert.deepEqual(release(w, 'a').map((d) => d.udid), ['L1'])
  assert.deepEqual(pool(w).map((d) => d.lease?.issue), [undefined, 'b', undefined])
})

test('a device that cannot be emptied is not left taken', () => {
  const w = world({ failing: 'erase' })
  assert.throws(() => claim(w, 'small', 'a'), /erase failed/)
  assert.equal(pool(w)[2].lease, null)
  assert.deepEqual(readdirSync(w.leaseDir), [])
})
