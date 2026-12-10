import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatLine, shortLogger } from './logs.mjs';

const line = (level, extra = {}) => JSON.stringify({
  '@timestamp': '2026-12-10T16:12:56.630274602Z', log: { level, logger: 'io.mrkuhne.mezo.X.GlobalExceptionHandler' },
  message: 'hello', ...extra,
});

test('formats an ECS line as time level logger message', () => {
  assert.equal(formatLine(line('WARN')), '12-10 16:12:56 WARN  GlobalExceptionHandler       hello');
});
test('indents the stack trace under the line', () => {
  const out = formatLine(line('ERROR', { error: { stack_trace: 'Boom\n\tat a.B(B.java:1)\n' } }));
  assert.match(out, /\n      Boom\n      \tat a\.B/);
});
test('filters below the minimum level and passes non-JSON through', () => {
  assert.equal(formatLine(line('INFO'), 'WARN'), null);
  assert.equal(formatLine('plain text'), 'plain text');
});
test('shortLogger keeps the simple class name', () => assert.equal(shortLogger('a.b.C'), 'C'));
