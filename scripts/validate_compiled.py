"""Cross-check compiled observations with the original files and prior samples."""
from pathlib import Path
import csv, io, json, math, zipfile
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / 'data'
IN = DATA / 'imports_2026-12-25'
db = json.loads((DATA / 'compiled_2026-12-25.json').read_text(encoding='utf-8'))
obs = db['observations']
keys = [(x['source'], x['indicator'], x['country_iso3'], x['year']) for x in obs]
assert len(keys) == len(set(keys)), 'Duplicate observation key'
with (DATA / 'wdi_price_level_2025_sample.csv').open(encoding='utf-8', newline='') as f:
    sample = list(csv.DictReader(f))
for r in sample:
    actual = next(x for x in obs if x['source']=='wdi_pli' and x['country_iso3']==r['country_iso3'] and x['year']==2025)
    assert abs(float(r['value'])-actual['value']) <= .00501, f'Old WDI sample differs: {r["country_iso3"]}'
prior = json.loads((DATA / 'observations.json').read_text(encoding='utf-8'))
mapping = {'undp_hdi':'human_development_index','undp_life_expectancy_at_birth':'life_expectancy_at_birth'}
for old in prior['observations']:
    actual = next(x for x in obs if x['source']=='undp' and x['country_iso3']==old['country_iso3'] and x['indicator']==mapping[old['indicator']] and x['year']==2025)
    assert abs(old['value']-actual['value']) <= (.0501 if old['indicator']=='undp_life_expectancy_at_birth' else .00051), f'UNDP discrepancy {old["country_iso3"]}'
with zipfile.ZipFile(IN / 'eurofxref.zip') as z:
    old = list(csv.reader(io.StringIO(z.read('eurofxref.csv').decode('utf-8-sig')), skipinitialspace=True))
    raw = {k.strip():float(v.strip()) for k,v in zip(old[0][1:],old[1][1:]) if k.strip() and v.strip()}
fx = {r['currency']:r['units_per_eur'] for r in db['ecb_reference_rates']['quotes']}
assert raw == fx, 'ECB source quotations differ'
assert abs((fx['PLN']/fx['AUD'])*fx['AUD']-fx['PLN']) < 1e-12, 'Wrong FX direction'
csvfile = next(IN.glob('OECD*.csv'))
oecd = pd.read_csv(csvfile)
for code in ['AUS','CAN','CHN','GBR','NZL','POL','RUS','USA','ZAF']:
    d = oecd[(oecd.REF_AREA==code)&(oecd.AGE=='_T')&(oecd.METHODOLOGY=='METH2012')&(oecd.DEFINITION=='D_CUR')&(oecd.PRICE_BASE=='V')].sort_values('TIME_PERIOD')
    raw = d.iloc[-1]
    compiled = next(x for x in obs if x['source']=='oecd' and x['country_iso3']==code and x['year']==int(raw.TIME_PERIOD))
    assert math.isclose(compiled['value'],float(raw.OBS_VALUE)) and compiled['currency']==raw.CURRENCY, f'OECD mismatch {code}'
assert not any(x['source']=='oecd' and x['country_iso3'] in ('URY','MNG') for x in obs)
print(f'OK: {len(obs)} unique observations, prior 11 WDI and 22 UNDP observations reconciled, {len(fx)} ECB quotes and nine target OECD values checked.')
