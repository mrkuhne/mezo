#!/usr/bin/env node
// Readable backend logs (mezo-r36n9.359). The pod writes ECS JSON for VictoriaLogs/Grafana; this
// prints it as `time LEVEL logger  message` lines, stack traces indented, colours on a TTY.
//
//   node scripts/logs.mjs                 # last 200 lines
//   node scripts/logs.mjs -f              # follow
//   node scripts/logs.mjs --since=1h      # any other kubectl-logs flag passes through
//   node scripts/logs.mjs --level=WARN    # WARN and ERROR only (ERROR: errors only)
//   kubectl logs ... | node scripts/logs.mjs -   # format stdin instead
//
// KUBECONFIG defaults to ~/.kube/mezo-k3s.yaml (runbook §Inspect).
import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { homedir } from 'node:os';
import { join } from 'node:path';

const LEVELS = ['TRACE', 'DEBUG', 'INFO', 'WARN', 'ERROR'];
const tty = process.stdout.isTTY;
const paint = (code, s) => (tty ? `\x1b[${code}m${s}\x1b[0m` : s);
const LEVEL_COLOUR = { ERROR: '31;1', WARN: '33', INFO: '32', DEBUG: '2', TRACE: '2' };

export function shortLogger(name = '') {
  const parts = name.split('.');
  return parts[parts.length - 1] || name;
}

/** One log line → printable text; null when filtered out by `minLevel`. Non-JSON passes through. */
export function formatLine(raw, minLevel = 'TRACE') {
  let e;
  try {
    e = JSON.parse(raw);
  } catch {
    return raw;
  }
  if (!e || typeof e !== 'object' || !e['@timestamp']) return raw;
  const level = e.log?.level ?? 'INFO';
  if (LEVELS.indexOf(level) < LEVELS.indexOf(minLevel)) return null;
  const time = e['@timestamp'].replace('T', ' ').replace(/\.\d+Z$/, '').slice(5);
  const head = `${paint('2', time)} ${paint(LEVEL_COLOUR[level] ?? '0', level.padEnd(5))} ${paint('36', shortLogger(e.log?.logger).padEnd(28))}`;
  let out = `${head} ${e.message ?? ''}`.replace(/\n/g, '\n      ');
  const stack = e.error?.stack_trace;
  if (stack) out += '\n' + paint('2', stack.trimEnd().split('\n').map((l) => '      ' + l).join('\n'));
  return out;
}

function main(argv) {
  process.stdout.on('error', (err) => process.exit(err.code === 'EPIPE' ? 0 : 1));
  const levelArg = argv.find((a) => a.startsWith('--level='));
  const minLevel = levelArg ? levelArg.split('=')[1].toUpperCase() : 'TRACE';
  const rest = argv.filter((a) => a !== levelArg);
  let input;
  if (rest[0] === '-') {
    input = process.stdin;
  } else {
    const args = ['logs', '-n', 'mezo', 'deploy/backend', '-c', 'backend'];
    if (!rest.some((a) => a.startsWith('--tail') || a.startsWith('--since'))) args.push('--tail=200');
    const env = { ...process.env, KUBECONFIG: process.env.KUBECONFIG ?? join(homedir(), '.kube', 'mezo-k3s.yaml') };
    const child = spawn('kubectl', [...args, ...rest], { env, stdio: ['ignore', 'pipe', 'inherit'] });
    child.on('exit', (code) => process.exit(code ?? 0));
    input = child.stdout;
  }
  createInterface({ input }).on('line', (line) => {
    const text = formatLine(line, minLevel);
    if (text !== null) console.log(text);
  });
}

if (import.meta.url === `file://${process.argv[1]}`) main(process.argv.slice(2));
