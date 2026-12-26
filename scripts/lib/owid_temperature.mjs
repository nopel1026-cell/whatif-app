export const OWID_TEMPERATURE_URL = 'https://ourworldindata.org/grapher/average-monthly-surface-temperature.csv?v=1&csvType=full&useColumnShortNames=true';

// Supports quoted CSV fields, escaped quotes, CRLF and embedded newlines.
export function* csvRows(text) {
  let row = [], field = '', quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c === '"' && text[i + 1] === '"') { field += '"'; i++; }
      else if (c === '"') quoted = false;
      else field += c;
    } else if (c === '"' && field === '') quoted = true;
    else if (c === ',') { row.push(field); field = ''; }
    else if (c === '\n' || c === '\r') {
      if (c === '\r' && text[i + 1] === '\n') i++;
      row.push(field); field = '';
      yield row; row = [];
    } else field += c;
  }
  if (quoted) throw new Error('Unterminated quoted CSV field.');
  if (field !== '' || row.length) { row.push(field); yield row; }
}

/// Select the latest year with twelve distinct, valid months per ISO3 code.
/// Months have equal weight. Conflicting duplicates invalidate that year.
export function annualTemperatures(csv, { from = 2020, to = 2026, countryCodes } = {}) {
  const rows = csvRows(csv.replace(/^\uFEFF/, ''));
  const header = rows.next().value?.map(x => x.trim().toLowerCase());
  const codeIndex = header?.indexOf('code') ?? -1;
  const monthIndex = header?.indexOf('month') ?? -1;
  const valueIndex = header?.indexOf('temperature_2m') ?? -1;
  if ([codeIndex, monthIndex, valueIndex].some(i => i < 0))
    throw new Error('OWID CSV requires code, month and temperature_2m columns.');
  const groups = new Map();
  for (const row of rows) {
    const code = row[codeIndex]?.trim().toUpperCase();
    const date = row[monthIndex]?.trim().match(/^(\d{4})-(\d{2})(?:-\d{2})?$/);
    const raw = row[valueIndex]?.trim();
    if (!code || !/^[A-Z]{3}$/.test(code) || (countryCodes && !countryCodes.has(code)) || !date || !raw) continue;
    const year = Number(date[1]), month = Number(date[2]), value = Number(raw);
    if (year < from || year > to || month < 1 || month > 12 || !Number.isFinite(value)) continue;
    if (!groups.has(code)) groups.set(code, new Map());
    const years = groups.get(code);
    if (!years.has(year)) years.set(year, { months: new Map(), conflict: false });
    const group = years.get(year);
    if (group.months.has(month) && group.months.get(month) !== value) group.conflict = true;
    group.months.set(month, value);
  }
  const result = new Map();
  for (const [code, years] of groups) {
    const complete = [...years.entries()].filter(([, g]) => !g.conflict && g.months.size === 12)
      .sort(([a], [b]) => b - a)[0];
    if (!complete) continue;
    const [year, group] = complete;
    const value = [...group.months.values()].reduce((sum, n) => sum + n, 0) / 12;
    result.set(code, { year, value });
  }
  return result;
}

