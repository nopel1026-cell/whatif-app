import * as tls from 'node:tls';
import { readFile, readdir } from 'node:fs/promises';
import { resolve, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { countryMetadata, loadCached, loadCsvCached, writeJsonAtomic } from './lib/world_bank_ranking.mjs';
import { csvRows, OWID_TEMPERATURE_URL } from './lib/owid_temperature.mjs';

if (typeof tls.getCACertificates === 'function' && typeof tls.setDefaultCACertificates === 'function')
  tls.setDefaultCACertificates([...tls.getCACertificates('default'), ...tls.getCACertificates('system')]);

const root = fileURLToPath(new URL('../', import.meta.url));
const read = async p => JSON.parse(await readFile(resolve(root, p), 'utf8'));
const directions = {
  gdp: 'descending', gdp_per_capita_ppp: 'descending', population: 'descending',
  wdi_life_expectancy: 'descending', 'VC.IHR.PSRC.P5': 'ascending',
  'PA.NUS.PRVT.PLI': 'descending', consumption_per_capita: 'descending',
  wdi_gni_per_capita: 'descending', household_consumption_ppp: 'descending',
  life_expectancy_at_birth: 'descending', gnipc: 'descending', ineq_inc: 'ascending',
  temperature: 'descending',
};

try {
  const data = await read('assets/country_comparisons.json');
  const selected = new Set(data.countries);
  const wb = await loadCached('https://api.worldbank.org/v2/country?format=json&per_page=500',
    { cacheDir: resolve(root, 'data/cache/world-bank'), ttlMs: 604800000 });
  const economies = countryMetadata(wb.rows);
  const dir = resolve(root, 'data/cache/comparison-wdi');
  const entries = [];
  for (const file of await readdir(dir)) {
    if (!file.endsWith('.json')) continue;
    const entry = JSON.parse(await readFile(join(dir, file), 'utf8'));
    if (/NE.CON.PCAP.PP.CD|EN.ATM.PM25.MC.M3/.test(entry.url) && Array.isArray(entry.pages)) entries.push(entry);
  }
  entries.sort((a,b) => b.fetchedAt - a.fetchedAt);
  if (!entries.length) throw Error('Run build_comparison_data.mjs first.');
  const raw = entries.reverse().flatMap(e=>e.pages.flatMap(page => page[1]));
  const global = new Map();
  const put = (id, year, code, value) => {
    if (!economies.has(code) || !Number.isFinite(value) || !Number.isInteger(year)) return;
    if (!global.has(id)) global.set(id, new Map());
    const years = global.get(id);
    if (!years.has(year)) years.set(year, new Map());
    years.get(year).set(code, value);
  };
  const wdiCodes = new Map(Object.entries(data.metrics)
    .filter(([, m]) => m.code && m.comparison === 'same_year')
    .map(([id, m]) => [m.code, id]));
  for (const row of raw) {
    const id = wdiCodes.get(row?.indicator?.id);
    if (id && typeof row.value === 'number') put(id, +row.date, row.countryiso3code, row.value);
  }
  const undp = await readFile(resolve(root, 'data/imports_2026-12-25/HDR26_Composite_indices_complete_time_series.csv'), 'utf8');
  const rows = csvRows(undp);
  const header = rows.next().value;
  const index = Object.fromEntries(header.map((v,i) => [v, i]));
  const undpFields = { life_expectancy_at_birth: 'le_2025', gnipc: 'gnipc_2025', ineq_inc: 'ineq_inc_2025' };
  for (const row of rows) {
    const code=row[index.iso3];
    if(selected.has(code)) for(const [id,key] of Object.entries({human_development_index:'hdi_2025',hdi_rank:'hdi_rank_2025'})){
      if(row[index[key]]?.trim() && Number.isFinite(+row[index[key]])) data.series[id][code]={2025:+row[index[key]]};
    }
    for (const [id, column] of Object.entries(undpFields)) {
      const rawValue = row[index[column]];
      if (rawValue?.trim()) put(id, 2025, row[index.iso3], Number(rawValue));
    }
  }
  const climate = await loadCsvCached(OWID_TEMPERATURE_URL, {
    cacheDir: resolve(root, 'data/cache/world-bank/owid'), ttlMs: 604800000,
  });
  const climateRows = csvRows(climate.body);
  const ch = climateRows.next().value.map(s => s.trim().toLowerCase());
  const ci = ch.indexOf('code'), mi = ch.indexOf('month'), vi = ch.indexOf('temperature_2m');
  if ([ci,mi,vi].some(i => i < 0)) throw Error('Invalid OWID header');
  const months = new Map();
  for (const row of climateRows) {
    const code = row[ci], month = row[mi], rawValue = row[vi];
    if (!economies.has(code) || !/^(199[1-9]|200[0-9]|201[0-9]|2020)-(0[1-9]|1[0-2])$/.test(month ?? '') || !rawValue?.trim()) continue;
    const value = Number(rawValue);
    if (!Number.isFinite(value)) continue;
    if (!months.has(code)) months.set(code, new Map());
    months.get(code).set(month, value);
  }
  for (const [code, values] of months) {
    if (values.size === 360) put('temperature', 2020, code,
      [...values.values()].reduce((a,b) => a+b, 0) / 360);
  }
  // Keep the displayed climate normal identical to the values used for ranking.
  for (const code of selected) {
    const value = global.get('temperature')?.get(2020)?.get(code);
    if (value != null) (data.series.temperature[code] ??= {})[2020] = value;
  }

  const catalog = await read('assets/countries.json');
  data.estimates={};
  for(const [code,values] of Object.entries(data.series.human_development_index))
    if(values[2025]!=null)put('human_development_index',2025,code,values[2025]);
  for(const [id,years] of global){
    directions[id] ??= ['SL.UEM.TOTL.ZS','EN.ATM.PM25.MC.M3'].includes(id)?'ascending':'descending';
    const series=data.series[id]??={};
    for(const [year,values] of years) for(const [code,value] of values)
      if(selected.has(code)) (series[code]??={})[year]=value;
    for(const [region,group] of Object.entries(Object.groupBy(catalog,c=>c.region))){
      const codes=group.map(c=>c.iso3);
      for(const year of [...years.keys()].sort((a,b)=>b-a)){
        const sample=codes.map(c=>years.get(year).get(c)).filter(Number.isFinite).sort((a,b)=>a-b);
        const n=sample.length;
        if(n<3)continue;
        for(const code of codes)if(!series[code]) (data.estimates[id]??={})[code]={year,value:(sample[Math.floor(n/2)]+sample[Math.floor((n-1)/2)])/2,region,n};
        break;
      }
    }
  }
  const ranks = {};
  for (const [id, direction] of Object.entries(directions)) {
    const years = global.get(id);
    if (!years) continue;
    ranks[id] = {};
    for (const code of selected) {
      for (const year of Object.keys(data.series[id]?.[code] ?? {}).map(Number)) {
        const values = years.get(year);
        if (!values?.has(code)) continue;
        const value = values.get(code);
        const rank = 1 + [...values.values()].filter(v => direction === 'ascending' ? v < value : v > value).length;
        (ranks[id][code] ??= {})[year] = { rank, count: values.size, direction, method: 'computed' };
      }
    }
  }
  ranks.human_development_index = {};
  for (const code of selected) {
    const rank = data.series.hdi_rank?.[code]?.['2025'];
    const count = data.series.hdi_count.USA['2025'];
    if (rank && count) ranks.human_development_index[code] = {
      2025: { rank, count, direction: 'descending', method: 'published' },
    };
  }
  await writeJsonAtomic(resolve(root, 'assets/country_comparisons.json'), data);
  await writeJsonAtomic(resolve(root, 'assets/country_ranks.json'), {
    generated_at: new Date().toISOString(), ranks,
    notes: 'Computed ranks use available economies in the same year. HDI rank is published by UNDP. Equal values share a rank. Temperature uses the 1991–2020 mean.',
  });
  console.log('Saved ranks for ' + Object.keys(ranks).length + ' metrics.');
} catch (error) {
  console.error('Rank build failed: ' + error.message);
  process.exitCode = 1;
}

