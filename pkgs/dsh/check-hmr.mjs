import assert from 'node:assert/strict';
import { setImmediate } from 'node:timers/promises';
import { Context } from '@deepseek-ai/cordis';
import Loader from '@deepseek-ai/cordis-plugin-loader';
import Timer from '@deepseek-ai/cordis-plugin-timer';
import Hmr from '@deepseek-ai/dsh-hmr';

const ctx = new Context();
ctx.baseUrl = new URL('.', import.meta.url).href;
try {
  await ctx.plugin(Loader);
  await ctx.plugin(Timer);
  await ctx.plugin(Hmr, { root: [] });
  const { hmr } = ctx;

  // Independent writes queue, but waiting for a nested write would deadlock.
  const order = [];
  const first = hmr.runExclusive(async () => {
    await setImmediate();
    await assert.rejects(hmr.runExclusive(async () => order.push('nested')), /cannot be nested/);
    order.push('first');
  });
  const second = hmr.runExclusive(async () => order.push('second'));
  await Promise.all([first, second]);
  assert.deepEqual(order, ['first', 'second']);

  // A plugin registers a callback during reload. By the next event-loop turn
  // it needs a new transaction and must not retain the old one's privileges.
  for (const outcome of ['success', 'throw', 'reject']) {
    const failure = new Error('reload failed');
    let later;
    const reload = hmr.runExclusive(() => {
      later = setImmediate().then(async () => {
        await hmr.runExclusive(async () => order.push(outcome));
        await assert.rejects(hmr.reconcileProfile(), /must run inside runExclusive/);
      });
      if (outcome === 'throw') throw failure;
      return outcome === 'reject' ? Promise.reject(failure) : Promise.resolve();
    });
    if (outcome === 'success') await reload;
    else await assert.rejects(reload, failure);
    await later;
  }
  assert.deepEqual(order, ['first', 'second', 'success', 'throw', 'reject']);
} finally {
  await ctx.fiber.dispose();
}
