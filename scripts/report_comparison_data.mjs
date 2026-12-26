import { readFile, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const read = async path => JSON.parse(await readFile(resolve(root, path), 'utf8'));
const data = await read('assets/country_comparisons.json');
const countries = await read('assets/countries.json');
const fmt = (n, digits = 1) => n == null ? '—' :
  n.toLocaleString('ru-RU', { maximumFractionDigits: digits });
const years = id => {
  const sets = data.countries.map(code => new Set(Object.keys(data.series[id]?.[code] ?? {}).map(Number)));
  return [...(sets[0] ?? [])].filter(y => sets.every(s => s.has(y))).sort((a,b) => b-a);
};
const latest = (id, code) => {
  const s = data.series[id]?.[code] ?? {};
  const year = Object.keys(s).map(Number).sort((a,b) => b-a)[0];
  return year ? [s[year], year] : [null, null];
};
const fields = [
  ['human_development_index', 'HDI', 3],
  ['gdp_per_capita_ppp', 'ВВП/чел., ППС, межд. $', 0],
  ['PA.NUS.PRVT.PLI', 'Цены потребления, США=100', 1],
  ['life_expectancy_at_birth', 'Жизнь, лет', 1],
  ['VC.IHR.PSRC.P5', 'Убийства / 100 000', 2],
  ['temperature', 'Температура, °C', 1],
];
const common = Object.fromEntries(fields.map(([id]) => [id, years(id)[0] ?? null]));
const lines = [
  '# Сравнение стран What If',
  '',
  'Сформировано ' + data.generated_at.slice(0, 10) + '. Для каждой колонки выбран последний год, общий для всех 11 стран. Температура — среднее ERA5 за 1991–2020 годы.',
  '',
  '| Страна | ' + fields.map(([id, label]) => label + ' (' + (id === 'temperature' ? '1991–2020' : common[id] ?? 'нет общего года') + ')').join(' | ') + ' |',
  '| --- | ' + fields.map(() => '---:').join(' | ') + ' |',
];
for (const c of countries) {
  lines.push('| ' + c.name + ' | ' + fields.map(([id, , digits]) =>
    fmt(data.series[id]?.[c.iso3]?.[common[id]], digits)).join(' | ') + ' |');
}
lines.push('', 'Англия представлена данными всей Великобритании. ВВП по ППС не является зарплатой. Индекс цен относится к потреблению домохозяйств и НКО, включая широкий набор расходов. Он не определяет аренду. Убийства отражают один вид насилия. Учёт может различаться между странами.', '',
  '## Доходы и расходы', '',
  'Последнее наблюдение каждой страны. Годы и единицы различаются. Денежные медианы выражены в местной валюте и не сравниваются напрямую.', '',
  '| Страна | Медиана дохода семьи, эквивалентная, в год | Доля дохода на аренду | Потребление/чел., межд. $ ППС |',
  '| --- | ---: | ---: | ---: |');
for (const c of countries) {
  const [m, my] = latest('median_equivalised_disposable_income', c.iso3);
  const [r, ry] = latest('rent_burden', c.iso3);
  const [p, py] = latest('household_consumption_ppp', c.iso3);
  lines.push('| ' + c.name + ' | ' + (m == null ? '—' : fmt(m, 0) + ' ' + c.currency + ' (' + my + ')') +
    ' | ' + (r == null ? '—' : fmt(r) + '% (' + ry + ')') +
    ' | ' + (p == null ? '—' : fmt(p, 0) + ' (' + py + ')') + ' |');
}
lines.push('', 'Медиана OECD — располагаемый доход домохозяйства с поправкой на размер по квадратному корню. Для личного сравнения нужны общий доход после налогов и состав семьи. Доля аренды не равна цене нового договора. Для США знаменатель доли аренды — доход до налогов. Потребление — агрегат национальных счетов, включая НКО. Старые данные не считать текущими.', '',
  '## Покрытие и годы', '',
  '| Показатель | Стран с данными | Последний общий год для всех 11 |',
  '| --- | ---: | ---: |');
for (const [id, meta] of Object.entries(data.metrics)) {
  const count = Object.keys(data.series[id] ?? {}).length;
  lines.push('| ' + id + ' | ' + count + '/11 | ' + (years(id)[0] ?? '—') + ' |');
}
lines.push('', 'Для карточек двух стран приложение выбирает последний общий год конкретной пары. Если общего года нет, показывает доступные значения с предупреждением о разных годах. Для валютных медиан и аренды автоматическое сравнение отключено.', '',
  '## Источники', '',
  '- [World Bank WDI](https://data.worldbank.org/) и [UNODC через WDI](https://data.worldbank.org/indicator/VC.IHR.PSRC.P5). Ряды 2020–2026, актуальная дата загрузки в JSON.',
  '- [UNDP Human Development Data](https://hdr.undp.org/data-center). Значения из существующей выборки проекта, выпуск 2026.',
  '- [OWID / ERA5](https://ourworldindata.org/grapher/average-monthly-surface-temperature). Contains modified Copernicus Climate Change Service information. Среднее 1991–2020.',
  '- [OECD IDD](https://www.oecd.org/en/data/datasets/income-and-wealth-distribution-database.html) и [OECD Housing](https://www.oecd.org/en/data/datasets/oecd-affordable-housing-database.html).',
  '- [World Bank consumption PPP](https://data.worldbank.org/indicator/NE.CON.PCAP.PP.CD).', '',
  'Обновление выборки:', '', '```powershell', 'node scripts/build_comparison_data.mjs --refresh --no-stale',
  'node scripts/report_comparison_data.mjs', '```', '');
await writeFile(resolve(root, 'COUNTRY_COMPARISON_REPORT.md'), lines.join('\n'), 'utf8');
console.log('Saved COUNTRY_COMPARISON_REPORT.md');

