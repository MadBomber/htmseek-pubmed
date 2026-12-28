// In which journals the articles are, among those that the filters of the charts leave
import { h } from '/js/ui.js';
import { asView } from '/js/observatory/extension.js';
import { ARTICLE, INK, lighten, light, fit, capital, count, plural } from '/js/observatory/parts.js';

const SHOWN = 12, NONE = 'No journal given';

/** The journals with the most articles. A subtitle, as in "Eye : the journal", is left out where there is little room. */
export function read({ rows, count: all, once }) {
  const named = rows.map(({ value, articles }) => ({ full: value ?? NONE, name: (value ?? NONE).split(' : ')[0], articles, count: articles.length }));
  return { rows: named.toSorted((a, b) => b.count - a.count || a.name.localeCompare(b.name)).slice(0, SHOWN), count: all, once };
}


const chart = {
  name: 'journals', read,
  title: 'Where is it published?',
  about: 'The journals with the most articles here. When an article is lit elsewhere, the bright part of a bar is the lit share.',
  empty: journals => !journals.rows.length,
  says: journals => [journals.count === 1 ? 'All are in one journal.' : `The articles are spread over ${count(journals.count)} journals, and ${count(journals.once)} of those have just one article. ${capital(journals.rows[0].name)} has the most, ${count(journals.rows[0].articles.length)}.`],
  spec({ data, width }) {
    const { rows } = data, room = Math.min(280, width * .55), names = Object.fromEntries(rows.map(r => [r.full, fit(r.name, room - 10)]));
    const y = { field: 'full', type: 'nominal', title: null, scale: { domain: rows.map(r => r.full), paddingInner: .35, paddingOuter: .1 }, axis: { labelExpr: `(${JSON.stringify(names)})[datum.value]`, labelColor: INK, labelLimit: room, minExtent: room, maxExtent: room, labelPadding: 10 } };
    const x = field => ({ field, type: 'quantitative', axis: null, scale: { domain: [0, Math.max(...rows.map(r => r.count))], nice: false } });
    const tooltip = [{ field: 'full', title: 'title' }, { field: 'count', title: 'Articles' }, { field: 'lit', title: 'of them lit' }];
    return {
      width: width - room - 28, height: { step: 26 }, data: { name: 'rows' }, datasets: { rows: lighten(rows) },
      layer: [
        { mark: { type: 'bar', color: ARTICLE, opacity: .28, cursor: 'pointer' }, encoding: { x: x('count'), y, tooltip } },
        { mark: { type: 'bar', color: ARTICLE, cursor: 'pointer' }, encoding: { x: x('lit'), y, tooltip } },
        { mark: { type: 'text', align: 'left', dx: 7 }, encoding: { x: x('count'), y, text: { field: 'count' } } }
      ]
    };
  },
  datasets: ({ data }) => ({ rows: data.rows }),
  click: d => d.articles && light(d.articles, `in ${d.name}`),
  table: journals => ({ head: ['Journal', 'Articles'], rows: journals.rows.map(j =>
    [h('button.link', { type: 'button', onclick: () => light(j.articles, `in ${j.name}`) }, j.full), j.articles.length]), note: `The ${journals.rows.length} journals with the most articles, of ${plural(journals.count, 'journal')}.` })
};

const view = asView(chart, '/api/observatory/facets/journal?limit=1000');
export const mount = view.mount;
export const unmount = view.unmount;
