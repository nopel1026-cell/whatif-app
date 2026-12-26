import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
const root = dirname(dirname(fileURLToPath(import.meta.url)));
const data = JSON.parse(await readFile(join(root, 'data', 'observations.json'), 'utf8'));
const unique = new Set();
for (const row of data.observations) {
  const key = `${row.country_iso3}/${row.indicator}/${row.year}`;
  if (unique.has(key)) throw Error(`Duplicate ${key}`);
  unique.add(key);
  if (!/^[A-Z]{3}$/.test(row.country_iso3) || !Number.isFinite(row.value) || !row.source_url || !row.license || !row.accessed_date) throw Error(`Invalid row ${key}`);
  if (row.indicator === 'undp_hdi' && (row.value < 0 || row.value > 1)) throw Error(`HDI range ${key}`);
  if (row.indicator === 'undp_life_expectancy_at_birth' && (row.value <= 0 || row.value > 130)) throw Error(`Life expectancy range ${key}`);
}
for (const indicator of [...new Set(data.observations.map(r => r.indicator))]) {
  const records = data.observations.filter(r => r.indicator === indicator);
  console.log(`${indicator}: ${records.length} observations, ${new Set(records.map(r => r.country_iso3)).size} countries`);
}
