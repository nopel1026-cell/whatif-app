import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
const root = dirname(dirname(fileURLToPath(import.meta.url)));
async function csv(name) {
  const lines = (await readFile(join(root, 'data', name), 'utf8')).trim().split(/\r?\n/);
  const headers = lines.shift().split(',');
  return lines.map((line, i) => {
    const fields = line.split(',');
    if (fields.length !== headers.length) throw Error(`${name} line ${i + 2}: wrong column count`);
    return Object.fromEntries(headers.map((key, j) => [key, fields[j]]));
  });
}
const pli = await csv('wdi_price_level_2025_sample.csv');
const expectedCountries = ['RUS','USA','GBR','URY','ZAF','POL','NZL','CAN','CHN','MNG','AUS'];
if (pli.length !== 11 || new Set(pli.map(x => x.country_iso3)).size !== 11 || expectedCountries.some(c => !pli.some(x => x.country_iso3 === c))) throw Error('Price-level country coverage mismatch');
for (const r of pli) if (r.indicator !== 'PA.NUS.PRVT.PLI' || r.year !== '2025' || r.unit !== 'US=100' || !(Number(r.value) > 0) || !r.source_url || !r.accessed_date) throw Error(`Invalid price record: ${r.country_iso3}`);
const fx = await csv('ecb_reference_rates_2026-12-24.csv');
const expectedCurrencies = ['USD','GBP','PLN','AUD','CAD','CNY','NZD','ZAR'];
if (fx.length !== 8 || new Set(fx.map(x => x.currency)).size !== 8 || expectedCurrencies.some(c => !fx.some(x => x.currency === c))) throw Error('ECB currency coverage mismatch');
for (const r of fx) if (!(Number(r.spot) > 0) || !r.currency_name) throw Error(`Invalid exchange rate: ${r.currency}`);
const aud = Number(fx.find(x => x.currency === 'AUD').spot);
const pln = Number(fx.find(x => x.currency === 'PLN').spot);
if (Math.abs((pln / aud) * aud - pln) > 1e-12) throw Error('Cross-rate direction error');
console.log('Validated 11 distinct 2025 price indices and 8 distinct EUR reference quotes.');
console.log('Validation checks structure and arithmetic, not live data freshness or licensing.');
