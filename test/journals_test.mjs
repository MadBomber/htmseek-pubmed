// The view of the journals
import test from 'node:test';
import assert from 'node:assert/strict';
import { registerHooks } from 'node:module';

// The scripts of plugins name the core's by their address
const root = new URL('../../../', import.meta.url);
registerHooks({ resolve: (name, context, next) => next(name.startsWith('/js/') ? new URL(`public${name}`, root).href : name, context) });

test('the journals are named and counted, in the order they are served', async () => {
  const { read } = await import('../../../plugins/pubmed/public/plugins/pubmed/journals.js');
  const { rows, count, once } = read({ rows: [{ value: 'Eye : the journal', articles: [1, 2] }, { value: null, articles: [3] }], count: 2, once: 1 });
  assert.deepEqual(rows.map(row => [row.name, row.count]), [['Eye', 2], ['No journal given', 1]]);
  assert.deepEqual([count, once], [2, 1]);
});
