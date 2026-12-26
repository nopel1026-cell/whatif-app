import { mkdir, readFile, writeFile, rename, rm } from 'node:fs/promises';
import { join } from 'node:path';
import { createHash, randomUUID } from 'node:crypto';
import { annualTemperatures, OWID_TEMPERATURE_URL } from './owid_temperature.mjs';

export const INDICATORS = Object.freeze({
  gdp: 'NY.GDP.MKTP.CD',
  gdp_per_capita_ppp: 'NY.GDP.PCAP.PP.CD',
  population: 'SP.POP.TOTL',
  life_expectancy: 'SP.DYN.LE00.IN',
  crime_homicide_rate: 'VC.IHR.PSRC.P5',
  // The former PA.NUS.PPPC.RF is rejected by WDI source=2.
  // Its replacement is published with US = 100; normalize to US = 1.
  price_level_index: 'PA.NUS.GDP.PLI',
  consumption_per_capita: 'NE.CON.PRVT.PC.KD',
  gni_per_capita: 'NY.GNP.PCAP.CD',
});
export const METRIC_FIELDS = Object.freeze([
  ...Object.keys(INDICATORS), 'avg_annual_temp_c', 'estimated_monthly_cost_usd',
]);
const BASE = 'https://api.worldbank.org/v2';
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));

export function validateOptions({ from = 2020, to = 2026, sort = 'gdp_per_capita_ppp' } = {}) {
  if (!Number.isInteger(from) || !Number.isInteger(to) || from < 1900 || to > 2100 || from > to)
    throw new Error('Year range must be integers between 1900 and 2100, with from <= to.');
  if (sort === 'gdp_ppp') sort = 'gdp_per_capita_ppp';
  if (!METRIC_FIELDS.includes(sort))
    throw new Error('Unknown sort metric: ' + sort);
  return { from, to, sort };
}

export function endpoints(options = {}) {
  const { from, to } = validateOptions(options);
  return {
    countries: BASE + '/country?format=json&per_page=500',
    indicators: BASE + '/country/all/indicator/' + Object.values(INDICATORS).join(';') +
      '?source=2&date=' + from + ':' + to + '&format=json&per_page=2000',
    temperature: OWID_TEMPERATURE_URL,
  };
}

// A cache entry is committed only after every page has been downloaded.
export async function writeJsonAtomic(path, value) {
  const temp = path + '.' + randomUUID() + '.tmp';
  try {
    await writeFile(temp, JSON.stringify(value, null, 2) + '\n', 'utf8');
    await rename(temp, path);
  } finally {
    await rm(temp, { force: true }).catch(() => {});
  }
}

export async function fetchPages(url, {
  fetchImpl = globalThis.fetch, timeoutMs = 15000, retries = 2, onPage,
} = {}) {
  const all = [];
  let pages = 1;
  for (let page = 1; page <= pages; page++) {
    const requestUrl = new URL(url);
    if (page > 1) requestUrl.searchParams.set('page', String(page));
    let payload;
    for (let attempt = 0; ; attempt++) {
      try {
        const response = await fetchImpl(requestUrl, {
          headers: { Accept: 'application/json' },
          signal: AbortSignal.timeout(timeoutMs),
        });
        if (!response.ok) throw new Error('HTTP ' + response.status);
        payload = await response.json();
        break;
      } catch (error) {
        if (attempt >= retries)
          throw new Error('World Bank request failed for page ' + page + ': ' +
            (error.cause?.message ?? error.message), { cause: error });
        await sleep(Math.min(1000 * 2 ** attempt, 4000));
      }
    }
    if (!Array.isArray(payload) || !payload[0] || !Array.isArray(payload[1]))
      throw new Error('Invalid World Bank response on page ' + page);
    const count = Number(payload[0].pages);
    if (!Number.isInteger(count) || count < 1 || count > 1000 || (page > 1 && count !== pages))
      throw new Error('Invalid or changing page count');
    pages = count;
    onPage?.(payload);
    all.push(...payload[1]);
  }
  return all;
}

export async function loadCached(url, {
  cacheDir = 'data/cache/world-bank', ttlMs = 86400000, refresh = false,
  allowStale = true, now = () => Date.now(), ...fetchOptions
} = {}) {
  await mkdir(cacheDir, { recursive: true });
  const key = createHash('sha256').update(url).digest('hex');
  const path = join(cacheDir, key + '.json');
  let cached = null;
  try {
    const entry = JSON.parse(await readFile(path, 'utf8'));
    const rows = Array.isArray(entry.pages) &&
      entry.pages.every(p => Array.isArray(p) && Array.isArray(p[1]))
      ? entry.pages.flatMap(p => p[1]) : entry.rows;
    if (entry.url === url && Array.isArray(rows) && Number.isFinite(entry.fetchedAt) &&
        entry.fetchedAt <= now()) cached = { ...entry, rows };
  } catch { /* Missing or invalid cache is ignored. */ }
  if (cached && !refresh && now() - cached.fetchedAt < ttlMs)
    return { ...cached, fromCache: true, stale: false };
  let rows;
  const pages = [];
  try {
    rows = await fetchPages(url, { ...fetchOptions, onPage: page => pages.push(page) });
  } catch (error) {
    if (cached && allowStale) return { ...cached, fromCache: true, stale: true, warning: error.message };
    throw error;
  }
  const entry = { url, fetchedAt: now(), pages };
  await writeJsonAtomic(path, entry);
  return { ...entry, rows, fromCache: false, stale: false };
}

// Cache the unmodified CSV body and its checksum separately from derived data.
async function writeTextAtomic(path, text) {
  const temp = path + '.' + randomUUID() + '.tmp';
  try {
    await writeFile(temp, text, 'utf8');
    await rename(temp, path);
  } finally {
    await rm(temp, { force: true }).catch(() => {});
  }
}

export async function loadCsvCached(url, {
  cacheDir = 'data/cache/owid', ttlMs = 86400000, refresh = false,
  allowStale = true, now = () => Date.now(), fetchImpl = globalThis.fetch,
  timeoutMs = 90000, retries = 2,
} = {}) {
  await mkdir(cacheDir, { recursive: true });
  const key = createHash('sha256').update(url).digest('hex');
  const path = join(cacheDir, key + '.csv');
  const metaPath = path + '.meta.json';
  const digest = text => createHash('sha256').update(text).digest('hex');
  let cached = null;
  try {
    const meta = JSON.parse(await readFile(metaPath, 'utf8'));
    const body = await readFile(path, 'utf8');
    if (meta.url === url && meta.sha256 === digest(body) &&
        Number.isFinite(meta.fetchedAt) && meta.fetchedAt <= now())
      cached = { url, body, fetchedAt: meta.fetchedAt };
  } catch { /* Missing, incomplete or corrupt cache is ignored. */ }
  if (cached && !refresh && now() - cached.fetchedAt < ttlMs)
    return { ...cached, fromCache: true, stale: false };
  let body;
  for (let attempt = 0; ; attempt++) {
    try {
      const response = await fetchImpl(new URL(url), {
        headers: { Accept: 'text/csv', 'User-Agent': 'WhatIf-Data/1.0' },
        signal: AbortSignal.timeout(timeoutMs),
      });
      if (!response.ok) throw new Error('HTTP ' + response.status);
      body = await response.text();
      const firstLine = body.slice(0, 1024).toLowerCase().split(/[\r\n]/)[0];
      if (!firstLine.includes('code') || !firstLine.includes('month') || !firstLine.includes('temperature_2m'))
        throw new Error('Unexpected OWID CSV header');
      break;
    } catch (error) {
      if (attempt >= retries) {
        const warning = 'OWID request failed: ' + (error.cause?.message ?? error.message);
        if (cached && allowStale) return { ...cached, fromCache: true, stale: true, warning };
        throw new Error(warning, { cause: error });
      }
      await sleep(Math.min(1000 * 2 ** attempt, 4000));
    }
  }
  const fetchedAt = now();
  await writeTextAtomic(path, body);
  await writeJsonAtomic(metaPath, { url, fetchedAt, sha256: digest(body) });
  return { url, body, fetchedAt, fromCache: false, stale: false };
}

export function countryMetadata(countryRows) {
  const countries = new Map();
  for (const row of countryRows) {
    if (!row || !row.region?.id || row.region.id === 'NA' || !/^[A-Z]{3}$/.test(row.id ?? '') ||
        typeof row.name !== 'string' || !row.name.trim()) continue;
    countries.set(row.id, { iso3: row.id, name: row.name.trim(), region: (row.region.value ?? '').trim() });
  }
  return countries;
}

export function rankCountries(rows, sort = 'gdp_per_capita_ppp') {
  const field = validateOptions({ sort }).sort;
  return [...rows].sort((a, b) => {
    const av = a.metrics[field], bv = b.metrics[field];
    if (av == null && bv != null) return 1;
    if (bv == null && av != null) return -1;
    return (bv ?? 0) - (av ?? 0) || a.iso3.localeCompare(b.iso3, 'en');
  }).map((row, i) => ({ ...row, rank: i + 1 }));
}

export function buildRanking(countryRows, indicatorRows, options = {}, temperatures = new Map()) {
  const { from, to, sort } = validateOptions(options);
  const countries = countryMetadata(countryRows);
  const emptyMetrics = () => Object.fromEntries(METRIC_FIELDS.map(field => [field, null]));
  const records = new Map([...countries].map(([code, c]) => [code, {
    ...c, metrics: emptyMetrics(), data_years: emptyMetrics(),
  }]));
  const byCode = new Map(Object.entries(INDICATORS).map(([field, code]) => [code, field]));
  for (const row of indicatorRows) {
    if (!row) continue;
    const country = records.get(row.countryiso3code);
    const field = byCode.get(row.indicator?.id);
    const year = Number(row.date);
    if (!country || !field || typeof row.value !== 'number' || !Number.isFinite(row.value) ||
        row.value < 0 || !Number.isInteger(year) || year < from || year > to) continue;
    if (country.data_years[field] === null || year > country.data_years[field]) {
      country.metrics[field] = field === 'price_level_index' ? row.value / 100 : row.value;
      country.data_years[field] = year;
    }
  }
  for (const [code, country] of records) {
    const temp = temperatures.get(code);
    if (temp && Number.isFinite(temp.value) && Number.isInteger(temp.year) && temp.year >= 1900 && temp.year <= to) {
      country.metrics.avg_annual_temp_c = temp.value;
      country.data_years.avg_annual_temp_c = temp.year;
    }
    const price = country.metrics.price_level_index;
    if (price !== null) {
      country.metrics.estimated_monthly_cost_usd = Math.round(2500 * price);
      country.data_years.estimated_monthly_cost_usd = country.data_years.price_level_index;
    }
  }
  return rankCountries(records.values(), sort);
}

export async function generateRanking(options = {}, loadOptions = {}) {
  const settings = validateOptions(options);
  const urls = endpoints(settings);
  const countries = await loadCached(urls.countries, loadOptions);
  const indicators = await loadCached(urls.indicators, loadOptions);
  const climate = await loadCsvCached(urls.temperature, {
    ...loadOptions, cacheDir: loadOptions.climateCacheDir ?? join(loadOptions.cacheDir ?? 'data/cache/world-bank', 'owid'),
  });
  const codes = new Set(countryMetadata(countries.rows).keys());
  // The WDI lower bound does not discard the latest complete climate year.
  const temperatures = annualTemperatures(climate.body, { from: 1900, to: settings.to, countryCodes: codes });
  const rows = buildRanking(countries.rows, indicators.rows, settings, temperatures);
  if (!rows.length || !rows.some(row => row.metrics[settings.sort] !== null))
    throw new Error('Sources contain no rankable countries for the selected metric.');
  const describe = entry => ({
    url: entry.url, fetched_at: new Date(entry.fetchedAt).toISOString(),
    from_cache: entry.fromCache, stale: entry.stale, ...(entry.warning ? { warning: entry.warning } : {}),
  });
  return { rows, metadata: {
    ...settings, sources: { countries: describe(countries), indicators: describe(indicators), temperature: describe(climate) },
    indicator_codes: INDICATORS,
    normalization: { price_level_index: 'PA.NUS.GDP.PLI / 100' },
    units: {
      gdp: 'current US$', gdp_per_capita_ppp: 'current international $',
      population: 'people', life_expectancy: 'years at birth',
      crime_homicide_rate: 'intentional homicides per 100,000 people',
      price_level_index: 'GDP price level ratio, US = 1',
      consumption_per_capita: 'constant 2015 US$ per person',
      gni_per_capita: 'Atlas method, current US$ per person',
      avg_annual_temp_c: 'degrees Celsius, equal-weight mean of 12 months',
      estimated_monthly_cost_usd: 'illustrative USD/month, 2500 × GDP price level ratio',
    },
    notes: [
      'WDI PA.NUS.PPPC.RF was unavailable in source=2. PA.NUS.GDP.PLI is used and divided by 100 to normalize US=1.',
      'Latest non-null year is selected independently for each metric within the requested range.',
      'Temperature requires 12 distinct valid months in a single year; the latest complete year up to the upper bound is used.',
      'The 2500 USD baseline is an assumption. The GDP price ratio is not a household rent or cost-of-living survey; this scenario is not a personal budget.',
      'Rows missing the sorting metric are last; their sequential rank is a position only, not a measured rank.',
      'World Bank economies may include territories. Temperature is a national spatial average.',
      'Temperature: Contains modified Copernicus Climate Change Service information via Our World in Data.',
    ],
  } };
}

