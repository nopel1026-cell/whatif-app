#!/usr/bin/env node
import { parseArgs } from 'node:util';
import { mkdir } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import * as tls from 'node:tls';
import { generateRanking, writeJsonAtomic, METRIC_FIELDS } from './lib/world_bank_ranking.mjs';

// Use the OS trust store when supported, including managed Windows devices.
if (typeof tls.getCACertificates === 'function' && typeof tls.setDefaultCACertificates === 'function') {
  tls.setDefaultCACertificates([...tls.getCACertificates('default'), ...tls.getCACertificates('system')]);
}

const root = fileURLToPath(new URL('../', import.meta.url));
const help = `World Bank + OWID global country ranking (Node.js 20+)
Usage: node scripts/world_bank_ranking.mjs [options]
  --sort METRIC                  Sort descending (default: gdp_per_capita_ppp)
  Metrics: ${METRIC_FIELDS.join(', ')}
  --from 2020 --to 2026          Inclusive year range
  --output PATH                 JSON array output
  --cache-dir PATH              Raw API cache directory
  --refresh                     Fetch even when cache is fresh
  --no-stale                    Fail if fresh fetch fails
  --help                        Show this help
Default output: data/countries_global_ranking.json
A .meta.json sidecar records source URLs, cache status and fetch dates.`;

try {
  const { values } = parseArgs({ options: {
    sort: { type: 'string', default: 'gdp_per_capita_ppp' },
    from: { type: 'string', default: '2020' },
    to: { type: 'string', default: '2026' },
    output: { type: 'string' }, 'cache-dir': { type: 'string' },
    refresh: { type: 'boolean' }, 'no-stale': { type: 'boolean' }, help: { type: 'boolean' },
  }, strict: true });
  if (values.help) {
    console.log(help);
  } else {
    const output = values.output ? resolve(values.output) : resolve(root, 'data/countries_global_ranking.json');
    const cacheDir = values['cache-dir'] ? resolve(values['cache-dir']) : resolve(root, 'data/cache/world-bank');
    const { rows, metadata } = await generateRanking({
      from: Number(values.from), to: Number(values.to), sort: values.sort,
    }, { cacheDir, refresh: !!values.refresh, allowStale: !values['no-stale'] });
    await mkdir(dirname(output), { recursive: true });
    await writeJsonAtomic(output, rows);
    await writeJsonAtomic(output + '.meta.json', metadata);
    for (const source of Object.values(metadata.sources))
      if (source.stale) console.warn('Warning: using stale cache for ' + source.url + ': ' + source.warning);
    console.log('Saved ' + rows.length + ' economies to ' + output);
  }
} catch (error) {
  console.error('World Bank ranking failed: ' + error.message);
  process.exitCode = 1;
}

