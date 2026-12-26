import { readFile } from 'node:fs/promises';
const read = async (name) => JSON.parse(await readFile(new URL(`../${name}`, import.meta.url), 'utf8'));
const [countries, assets, database] = await Promise.all([read('assets/countries.json'), read('assets/indicators.json'), read('data/compiled_2026-12-25.json')]);
if (countries.length !== 11 || countries.filter(c => c.destination !== false).length !== 10) throw Error('Invalid country coverage');
const keys = ['PA.NUS.PRVT.PLI', 'human_development_index', 'life_expectancy_at_birth'];
for (const c of countries) {
  for (const indicator of keys) {
    const source = indicator === keys[0] ? 'wdi_pli' : 'undp';
    const a = assets.observations.filter(x => x.country_iso3 === c.iso3 && x.indicator === indicator && x.year === 2025 && x.source === source);
    const b = database.observations.filter(x => x.country_iso3 === c.iso3 && x.indicator === indicator && x.year === 2025 && x.source === source);
    if (a.length !== 1 || b.length !== 1 || a[0].value !== b[0].value) throw Error(`Mismatch for ${c.iso3} ${indicator}`);
  }
}
for (const c of countries) {
  for (const key of ['hdi_rank','hdi_count','gnipc','ineq_inc','VC.IHR.PSRC.P5','temperature']) {
    const entries=assets.observations.filter(x=>x.country_iso3===c.iso3 && x.indicator===key);
    if(entries.length!==1 || !Number.isFinite(entries[0].value)) throw Error(c.iso3+' '+key);
  }
}
if(assets.observations.length!==100 || assets.observations.some(x=>!['wdi_pli','undp','unodc','era5','statcan'].includes(x.source))) throw Error('Unexpected bundled data');
console.log('Validated 11 countries, 100 observations');
