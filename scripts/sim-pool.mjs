#!/usr/bin/env node
// sim-pool.mjs — the permanent simulators that Atlas sessions borrow and give back.
//
// Why: the Claude app remembers "Always allow" per device id. A session that creates its own simulator makes the owner
// approve it again every time; a borrowed one was approved once.
//
//   node scripts/sim-pool.mjs claim large|small <issue-id>   empty it, boot it, print its udid (same issue again: same device)
//   node scripts/sim-pool.mjs release <issue-id> [large|small]   shut it down, empty it, give it back
//   node scripts/sim-pool.mjs status                         who holds what
//
// The pool is every device named "Atlas készlet · nagy N" / "Atlas készlet · kicsi N"; nothing else is ever touched.
// Leases are files in the shared git folder, so every worktree sees the same ones. When none is free, the device of
// work that is over (its bd issue is closed, or its worktree is gone) is taken back.
import { execFileSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, rmSync, rmdirSync, statSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'

const SIZES = { large: 'nagy', small: 'kicsi' }
const NAME = /^Atlas készlet · (nagy|kicsi) (\d+)$/

const sh = (cmd, args) => execFileSync(cmd, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] })

export function realWorld() {
  return {
    leaseDir: join(resolve(sh('git', ['rev-parse', '--git-common-dir']).trim()), 'atlas-sim-pool'),
    worktree: sh('git', ['rev-parse', '--show-toplevel']).trim(),
    simctl: (...args) => sh('xcrun', ['simctl', ...args]),
    isClosed: (issue) => {
      try {
        const out = JSON.parse(sh('bd', ['show', issue, '--json']))
        return (Array.isArray(out) ? out[0] : out)?.status === 'closed'
      } catch { return false }   // unknown work counts as running
    },
  }
}

export function pool(world) {
  const { devices } = JSON.parse(world.simctl('list', 'devices', '-j'))
  return Object.values(devices).flat()
    .filter((d) => d.isAvailable !== false && NAME.test(d.name))
    .map((d) => {
      const [, hu, n] = d.name.match(NAME)
      const size = hu === SIZES.large ? 'large' : 'small'
      return { udid: d.udid, name: d.name, state: d.state, size, n: Number(n), lease: readLease(world, d.udid) }
    })
    .sort((a, b) => a.size.localeCompare(b.size) || a.n - b.n)
}

const leaseFile = (world, udid) => join(world.leaseDir, `${udid}.json`)
function readLease(world, udid) {
  try { return JSON.parse(readFileSync(leaseFile(world, udid), 'utf8')) } catch { return null }
}

// One short critical section: pick a device and write its lease. Emptying and booting happen outside it.
function locked(world, work) {
  mkdirSync(world.leaseDir, { recursive: true })
  const lock = join(world.leaseDir, '.lock')
  const until = Date.now() + 30_000
  for (;;) {
    try { mkdirSync(lock); break } catch (e) {
      if (e.code !== 'EEXIST') throw e
      try { if (Date.now() - statSync(lock).mtimeMs > 60_000) { rmdirSync(lock); continue } } catch { continue }
      if (Date.now() > until) throw new Error(`the pool is locked: ${lock}`)
      Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 100)
    }
  }
  try { return work() } finally { rmdirSync(lock) }
}

function empty(world, udid) {
  try { world.simctl('shutdown', udid) } catch { /* already off */ }
  world.simctl('erase', udid)
}

export function claim(world, size, issue) {
  if (!SIZES[size] || !issue) throw new Error('usage: claim large|small <issue-id>')
  const { device, mine } = locked(world, () => {
    const all = pool(world).filter((d) => d.size === size)
    const own = all.find((d) => d.lease?.issue === issue)
    if (own) return { device: own, mine: true }
    const device = all.find((d) => !d.lease)
      ?? all.find((d) => !existsSync(d.lease.worktree) || world.isClosed(d.lease.issue))
    if (!device) {
      const held = all.map((d) => `  ${d.name}: ${d.lease.issue}, since ${d.lease.since}`).join('\n')
      throw new Error(`no free ${size} simulator in the pool\n${held || '  (the pool has none of this size)'}`)
    }
    const lease = { issue, worktree: world.worktree, since: new Date().toISOString() }
    writeFileSync(leaseFile(world, device.udid), JSON.stringify(lease))
    return { device, mine: false }
  })
  if (mine) {
    if (device.state !== 'Booted') world.simctl('boot', device.udid)
    return device
  }
  try {
    empty(world, device.udid)
    world.simctl('boot', device.udid)
  } catch (e) {
    rmSync(leaseFile(world, device.udid), { force: true })
    throw e
  }
  return device
}

export function release(world, issue, size) {
  if (!issue || (size && !SIZES[size])) throw new Error('usage: release <issue-id> [large|small]')
  const mine = pool(world).filter((d) => d.lease?.issue === issue && (!size || d.size === size))
  for (const d of mine) {
    empty(world, d.udid)   // the lease goes last, so nobody gets a device that is still being emptied
    rmSync(leaseFile(world, d.udid), { force: true })
  }
  return mine
}

function main([command, ...args]) {
  const world = realWorld()
  if (command === 'claim') console.log(claim(world, ...args).udid)
  else if (command === 'release') {
    const freed = release(world, ...args)
    console.log(freed.length ? freed.map((d) => `free: ${d.name}`).join('\n') : 'nothing to give back')
  } else if (command === 'status') {
    for (const d of pool(world)) console.log(`${d.name} · ${d.udid} · ${d.lease ? `${d.lease.issue}, since ${d.lease.since}` : 'free'}`)
  } else throw new Error('usage: sim-pool.mjs claim large|small <issue-id> | release <issue-id> [large|small] | status')
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try { main(process.argv.slice(2)) } catch (e) { console.error(e.message); process.exit(1) }
}
