#!/usr/bin/env node
import * as tls from 'node:tls';
import { readFile, mkdir } from 'node:fs/promises';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { loadCached, writeJsonAtomic } from './lib/world_bank_ranking.mjs';

if (typeof tls.getCACertificates === 'function' && typeof tls.setDefaultCACertificates === 'function')
  tls.setDefaultCACertificates([...tls.getCACertificates('default'), ...tls.getCACertificates('system')]);

const root = fileURLToPath(new URL('../', import.meta.url));
const { values: flags } = parseArgs({ options: { refresh: { type: 'boolean' }, 'no-stale': { type: 'boolean' } } });
const readJson = async path => JSON.parse(await readFile(resolve(root, path), 'utf8'));
const wdi = {
  gdp: ['NY.GDP.MKTP.CD', 'current US$'],
  gdp_per_capita_ppp: ['NY.GDP.PCAP.PP.CD', 'current international $ per person'],
  population: ['SP.POP.TOTL', 'people'],
  wdi_life_expectancy: ['SP.DYN.LE00.IN', 'years at birth'],
  'VC.IHR.PSRC.P5': ['VC.IHR.PSRC.P5', 'intentional homicide victims per 100,000 people'],
  'PA.NUS.PRVT.PLI': ['PA.NUS.PRVT.PLI', 'private consumption price level index, US=100'],
  consumption_per_capita: ['NE.CON.PRVT.PC.KD', 'constant 2015 US$ per person, households and NPISHs'],
  wdi_gni_per_capita: ['NY.GNP.PCAP.CD', 'current US$ per person, Atlas method'],
  household_consumption_ppp: ['NE.CON.PCAP.PP.CD', 'current international $ per person, households and NPISHs'],
};
const undp = {
  human_development_index: ['index 0–1', 'HDI combines health, education and income.'],
  hdi_rank: ['rank', 'Published HDI rank for the report edition.'],
  hdi_count: ['ranked economies', 'Number of economies in the published HDI ranking.'],
  life_expectancy_at_birth: ['years at birth', 'UNDP life expectancy at birth.'],
  gnipc: ['2021 international $ per person per year', 'Gross national income per person at 2021 PPP.'],
  ineq_inc: ['Atkinson %', 'Income or consumption inequality. Underlying survey years vary.'],
};
const sources = {
  wdi: 'https://data.worldbank.org/',
  undp: 'https://hdr.undp.org/data-center',
  unodc: 'https://data.worldbank.org/indicator/VC.IHR.PSRC.P5',
  era5: 'https://ourworldindata.org/grapher/average-monthly-surface-temperature',
  oecd: 'https://www.oecd.org/en/data/datasets/income-and-wealth-distribution-database.html',
  oecd_housing: 'https://www.oecd.org/en/data/datasets/oecd-affordable-housing-database.html',
};

try {
  const countries = await readJson('assets/countries.json');
  const codes = new Set(countries.map(c => c.iso3));
  const url = 'https://api.worldbank.org/v2/country/all/indicator/' +
    Object.values(wdi).map(([code]) => code).join(';') +
    '?source=2&date=2020:2026&format=json&per_page=2000';
  const cache = await loadCached(url, {
    cacheDir: resolve(root, 'data/cache/comparison-wdi'),
    refresh: !!flags.refresh, allowStale: !flags['no-stale'],
  });
  const metrics = {}, series = {};
  const register = (id, meta) => { metrics[id] = meta; series[id] = {}; };
  const put = (id, code, year, value) => {
    if (!codes.has(code) || !Number.isInteger(year) || !Number.isFinite(value)) return;
    (series[id][code] ??= {})[year] = value;
  };
  for (const [id, [code, unit]] of Object.entries(wdi)) {
    const source = id === 'VC.IHR.PSRC.P5' ? 'unodc' : 'wdi';
    register(id, { source, url: 'https://data.worldbank.org/indicator/' + code,
      code, unit, comparison: 'same_year' });
  }
  const fieldByCode = new Map(Object.entries(wdi).map(([id, [code]]) => [code, id]));
  for (const row of cache.rows) {
    const id = fieldByCode.get(row?.indicator?.id);
    if (id && typeof row.value === 'number' && +row.date >= 2020 && +row.date <= 2026)
      put(id, row.countryiso3code, +row.date, row.value);
  }
  const snapshot = (await readJson('assets/indicators.json')).observations;
  for (const [id, [unit, note]] of Object.entries(undp)) {
    register(id, { source: 'undp', url: sources.undp, unit, note, comparison: 'same_year' });
    for (const r of snapshot.filter(r => r.indicator === id && r.source === 'undp'))
      put(id, r.country_iso3, r.year, r.value);
  }
  register('temperature', { source: 'era5', url: sources.era5, unit: '°C',
    comparison: 'same_period', period: '1991–2020',
    note: 'Mean of 360 monthly national ERA5 values. Regional and seasonal variation is hidden.' });
  for (const r of snapshot.filter(r => r.indicator === 'temperature' && r.source === 'era5' && r.year === 2020))
    put('temperature', r.country_iso3, r.year, r.value);
  const household = (await readJson('assets/household_benchmarks.json')).observations;
  for (const [id, meta] of Object.entries({
    median_equivalised_disposable_income: { source: 'oecd', unit: 'local currency per equivalised person per year',
      comparison: 'currency_specific', note: 'Disposable household income, square-root equivalisation. Compare personal net household income only with matching currency and recent year.' },
    rent_burden: { source: 'oecd_housing', unit: '% of household income',
      comparison: 'limited', note: 'Median rent burden among renters. Survey definitions differ; US uses gross income. Not a rent price.' },
  })) {
    register(id, { ...meta, url: meta.code ? 'https://data.worldbank.org/indicator/' + meta.code : sources[meta.source] });
    for (const r of household.filter(r => r.indicator === id)) put(id, r.country_iso3, r.year, r.value);
  }
  const result = {
    generated_at: new Date().toISOString(),
    wdi_fetched_at: new Date(cache.fetchedAt).toISOString(),
    wdi_stale: cache.stale,
    sources, countries: [...codes], metrics, series,
  };
  for (const id of Object.keys(metrics)) {
    const count = Object.keys(series[id]).length;
    if (!count) throw new Error('No observations for ' + id);
    console.log(id + ': ' + count + '/' + codes.size);
  }
  if (cache.stale) console.warn('Warning: stale WDI cache: ' + cache.warning);
  const out = resolve(root, 'assets/country_comparisons.json');
  await mkdir(dirname(out), { recursive: true });
  await writeJsonAtomic(out, result);
  console.log('Saved ' + out);
} catch (error) {
  console.error('Comparison build failed: ' + error.message);
  process.exitCode = 1;
}

