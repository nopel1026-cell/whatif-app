import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import {
  INDICATORS, METRIC_FIELDS, buildRanking, endpoints, fetchPages,
  loadCached, loadCsvCached, generateRanking, rankCountries,
} from '../scripts/lib/world_bank_ranking.mjs';
import { annualTemperatures, csvRows } from '../scripts/lib/owid_temperature.mjs';

const country = (id, region = 'EAS') => ({ id, name: id, region: { id: region, value: region } });
const row = (iso, field, year, value) => ({
  countryiso3code: iso, indicator: { id: INDICATORS[field] }, date: String(year), value,
});
const response = payload => ({ ok: true, json: async () => payload });
const csvResponse = body => ({ ok: true, text: async () => body });
const months = (code, year, value) => Array.from({ length: 12 }, (_, i) =>
  code + ',' + year + '-' + String(i + 1).padStart(2, '0') + ',' + value).join('\n');
const header = 'code,month,temperature_2m\n';

test('CSV parsing and latest complete annual mean handle duplicates and negative temperatures', () => {
  assert.deepEqual([...csvRows('"a,b","c""d"\r\n"x\ny",z')], [['a,b', 'c"d'], ['x\ny', 'z']]);
  const csv = header + months('CAN', 2024, -5) + '\nCAN,2025-01,12\n' +
    months('USA', 2025, 10) + '\nUSA,2025-01,11\n' +
    months('USA', 2023, 8) + '\n' + months('WLD', 2024, 15);
  const result = annualTemperatures(csv, { countryCodes: new Set(['CAN', 'USA']) });
  assert.deepEqual(result.get('CAN'), { year: 2024, value: -5 });
  assert.deepEqual(result.get('USA'), { year: 2023, value: 8 });
  assert.equal(result.has('WLD'), false);
  assert.throws(() => annualTemperatures('wrong,header\n'), /requires/);
});

test('filters aggregates, fills each metric independently and computes explicit scenario', () => {
  const countries = [country('CAN'), country('USA'), country('GBR'), country('WLD', 'NA'), country('MNG')];
  const rows = [
    row('CAN', 'gdp_per_capita_ppp', 2026, null),
    row('CAN', 'gdp_per_capita_ppp', 2024, 60),
    row('CAN', 'gdp_per_capita_ppp', 2023, 55),
    row('CAN', 'gdp', 2025, 100),
    row('CAN', 'price_level_index', 2022, 80),
    row('CAN', 'crime_homicide_rate', 2023, 0),
    row('USA', 'gdp_per_capita_ppp', 2025, 60),
    row('GBR', 'gdp_per_capita_ppp', 2025, 0),
    row('WLD', 'gdp_per_capita_ppp', 2025, 999),
    row('MNG', 'gdp_per_capita_ppp', 2019, 999),
  ];
  const ranking = buildRanking(countries, rows, {}, new Map([['CAN', { year: 2025, value: -4 }]]));
  assert.deepEqual(ranking.map(r => r.iso3), ['CAN', 'USA', 'GBR', 'MNG']);
  assert.deepEqual(ranking.map(r => r.rank), [1, 2, 3, 4]);
  const can = ranking[0];
  assert.equal(can.metrics.gdp, 100);
  assert.equal(can.data_years.gdp, 2025);
  assert.equal(can.data_years.gdp_per_capita_ppp, 2024);
  assert.equal(can.metrics.estimated_monthly_cost_usd, 2000);
  assert.equal(can.metrics.price_level_index, 0.8);
  assert.equal(can.data_years.estimated_monthly_cost_usd, 2022);
  assert.equal(can.metrics.avg_annual_temp_c, -4);
  assert.equal(can.metrics.crime_homicide_rate, 0);
  assert.equal(ranking[3].metrics.estimated_monthly_cost_usd, null);
  assert.equal(Object.keys(can.metrics).length, METRIC_FIELDS.length);
  assert.equal(rankCountries(ranking, 'gdp')[0].iso3, 'CAN');
  assert.equal(rankCountries(ranking, 'avg_annual_temp_c')[0].iso3, 'CAN');
  const olderClimate = buildRanking([country('CAN')], [], { from: 2020 }, new Map([['CAN', { year: 2018, value: -2 }]]));
  assert.equal(olderClimate[0].data_years.avg_annual_temp_c, 2018);
});

test('follows every WB page and rejects inconsistent responses', async () => {
  const calls = [];
  const fetchImpl = async url => {
    const page = Number(url.searchParams.get('page') ?? 1);
    calls.push(page);
    return response([{ pages: 3 }, [page]]);
  };
  assert.deepEqual(await fetchPages('https://example.test/api', { fetchImpl }), [1, 2, 3]);
  assert.deepEqual(calls, [1, 2, 3]);
  await assert.rejects(fetchPages('https://example.test/api', {
    fetchImpl: async () => response([{ message: 'error' }]), retries: 0,
  }), /Invalid World Bank response/);
  await assert.rejects(fetchPages('https://example.test/api', {
    fetchImpl: async url => response([{ pages: url.searchParams.has('page') ? 1 : 2 }, []]),
  }), /page count/);
});

test('disk caches respect TTL, stale policy and CSV integrity', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'whatif-global-'));
  try {
    let time = 1000000, calls = 0;
    const options = { cacheDir: dir, ttlMs: 1000, now: () => time, retries: 0 };
    const wb = { ...options, fetchImpl: async () => { calls++; return response([{ pages: 1 }, [country('CAN')]]); } };
    const owid = { ...options, fetchImpl: async () => { calls++; return csvResponse(header + months('CAN', 2024, 1)); } };
    await loadCached('https://example.test/wb', wb);
    await loadCsvCached('https://example.test/csv', owid);
    assert.equal((await loadCached('https://example.test/wb', wb)).fromCache, true);
    assert.equal((await loadCsvCached('https://example.test/csv', owid)).fromCache, true);
    assert.equal(calls, 2);
    time += 2000;
    const offline = { ...options, fetchImpl: async () => { throw new Error('offline'); } };
    assert.equal((await loadCached('https://example.test/wb', offline)).stale, true);
    assert.equal((await loadCsvCached('https://example.test/csv', offline)).stale, true);
    await assert.rejects(loadCsvCached('https://example.test/csv', { ...offline, allowStale: false }), /offline/);
    await assert.rejects(loadCached('https://example.test/wb', { ...offline, allowStale: false }), /offline/);
  } finally { await rm(dir, { recursive: true, force: true }); }
});

test('complete pipeline merges sources and records provenance', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'whatif-global-'));
  try {
    const fetchImpl = async url => url.hostname.includes('ourworldindata')
      ? csvResponse(header + months('CAN', 2025, 3))
      : response([{ pages: 1 }, url.pathname.endsWith('/country')
        ? [country('CAN')] : [row('CAN', 'gdp_per_capita_ppp', 2024, 50000)]]);
    const result = await generateRanking({}, { cacheDir: dir, fetchImpl, retries: 0 });
    assert.equal(result.rows[0].rank, 1);
    assert.equal(result.rows[0].metrics.avg_annual_temp_c, 3);
    assert.equal(result.metadata.sources.temperature.stale, false);
    assert.match(endpoints().indicators, /source=2/);
    assert.throws(() => endpoints({ from: 2026, to: 2020 }));
    assert.throws(() => endpoints({ sort: 'unknown' }));
  } finally { await rm(dir, { recursive: true, force: true }); }
});

