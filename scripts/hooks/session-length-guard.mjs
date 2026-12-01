#!/usr/bin/env node
// Session-length guard (mezo-lwsig; a save-the-state reminder since mezo-r36n9.254).
//
// Runs on UserPromptSubmit and PostToolUse. The app compacts a long conversation in place (autoCompactWindow in
// ~/.claude/settings.json: 300k, fires at ~267k), and compaction loses detail. From ~220k tokens this hook reminds the agent to save
// its state in the issue and KEEP WORKING in the same session. It never asks for a handoff or a new session, and the
// session's age does not matter. It fires once per climb: a drop below the limit (a compaction) re-arms it, and it
// fires again only if the context grows by another STEP without one. Never in subagents.
// It must never break a tool call: any error → silent exit 0.
//
// Reads only the tail of the transcript (last usage), so it stays fast on 100 MB files. The same file is copied to
// ~/.claude/hooks/ for projects without their own.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const CONTEXT_LIMIT = Number(process.env.MEZO_GUARD_CONTEXT ?? 220_000); // tokens in the latest call
const STEP = Number(process.env.MEZO_GUARD_STEP ?? 100_000); // growth without a compaction before the next reminder
const STATE_DIR = path.join(os.tmpdir(), 'mezo-session-guard');

function readSlice(file, start, length) {
  const fd = fs.openSync(file, 'r');
  try {
    const buf = Buffer.alloc(length);
    const n = fs.readSync(fd, buf, 0, length, start);
    return buf.subarray(0, n).toString('utf8');
  } finally {
    fs.closeSync(fd);
  }
}

function lastContextTokens(file, size) {
  const len = Math.min(size, 2 * 1024 * 1024);
  const lines = readSlice(file, size - len, len).split('\n').reverse();
  for (const line of lines) {
    if (!line.includes('"usage"') || !line.includes('"assistant"')) continue;
    try {
      const u = JSON.parse(line)?.message?.usage;
      if (u) {
        return (u.input_tokens ?? 0) + (u.cache_read_input_tokens ?? 0) + (u.cache_creation_input_tokens ?? 0);
      }
    } catch {
      /* partial first line of the slice */
    }
  }
  return 0;
}

function main(raw) {
  const input = JSON.parse(raw || '{}');
  if (input.agent_id || input.agent_type) return; // subagents: short-lived, not ours to nag
  const file = input.transcript_path;
  const event = input.hook_event_name ?? 'UserPromptSubmit';
  if (!file || !fs.existsSync(file)) return;

  const size = fs.statSync(file).size;
  const ctx = lastContextTokens(file, size);
  if (!ctx) return; // no usage in the tail: unknown, so keep the current state

  const stamp = path.join(STATE_DIR, `${(input.session_id ?? 'x').replace(/[^\w-]/g, '')}.ctx`);
  if (ctx < CONTEXT_LIMIT) {
    fs.rmSync(stamp, { force: true });
    return;
  }
  const last = fs.existsSync(stamp) ? Number(fs.readFileSync(stamp, 'utf8')) : 0;
  if (last && ctx < last + STEP) return;
  fs.mkdirSync(STATE_DIR, { recursive: true });
  fs.writeFileSync(stamp, String(ctx));

  const msg =
    `SAVE-STATE REMINDER: the context is ~${Math.round(ctx / 1000)}k tokens; the app may compact it in place soon. ` +
    `At the next safe point (never mid-edit), commit your work on its branch if you are authorised to commit, and ` +
    `save a state note of at most 10 lines in the issue (branch, last commit, done, the exact next step, what waits ` +
    `on the user, decisions, traps). Then KEEP WORKING in this session. Do not hand off, start or propose a new ` +
    `session, close, archive, or ask the user to switch because of length or age. After a compaction, read that ` +
    `note and check git status before you continue. No message to the user is needed for this.`;

  process.stdout.write(JSON.stringify({ hookSpecificOutput: { hookEventName: event, additionalContext: msg } }));
}

let raw = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => (raw += c));
process.stdin.on('end', () => {
  try {
    main(raw);
  } catch {
    /* never block the session */
  }
  process.exit(0);
});
