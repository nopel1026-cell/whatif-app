"""Compile verified observations from the user-supplied 2026-12-25 source files.

Run with the bundled Python that includes pandas and openpyxl, from the project
directory. Never edits original downloads or the prior observations.json.
"""
from pathlib import Path
from datetime import datetime
import csv
import hashlib
import io
import json
import math
import os
import zipfile
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
IN = ROOT / 'data' / 'imports_2026-12-25'
OUT = ROOT / 'data' / 'compiled_2026-12-25.json'
TARGET = {'RUS','USA','GBR','URY','ZAF','POL','NZL','CAN','CHN','MNG','AUS'}
INPUTS = {
    'wdi_pli': 'API_PA.NUS.PRVT.PLI_DS2_en_csv_v2_14379.zip',
    'wdi_ppp': 'API_PA.NUS.PRVT.PP_DS2_en_csv_v2_11367.zip',
    'ecb': 'eurofxref.zip',
    'undp': 'HDR26_Composite_indices_complete_time_series.csv',
    'undp_codebook': 'HDR26_Composite_indices_metadata.xlsx',
    'oecd': 'OECD.WISE.INE,DSD_WISE_IDD@DF_IDD,,filtered,2026-12-25 01-14-46.csv',
}
for filename in INPUTS.values():
    if not (IN / filename).is_file():
        raise FileNotFoundError(filename)

sources = {
 'wdi_pli': {'title':'World Bank WDI PA.NUS.PRVT.PLI', 'url':'https://data.worldbank.org/indicator/PA.NUS.PRVT.PLI','unit':'index, United States=100','license':'CC BY 4.0; World Bank dataset terms; check third-party rights','updated':'2026-12-16'},
 'wdi_ppp': {'title':'World Bank WDI PA.NUS.PRVT.PP', 'url':'https://data.worldbank.org/indicator/PA.NUS.PRVT.PP','unit':'local currency units per international dollar','license':'CC BY 4.0; World Bank dataset terms; check third-party rights','updated':'2026-12-16'},
 'undp': {'title':'UNDP Human Development Report 2026 composite indices', 'url':'https://hdr.undp.org/data-center/documentation-and-downloads','license':'CC BY 3.0 IGO; attribution and updates required'},
 'oecd': {'title':'OECD Income Distribution Database, DSD_WISE_IDD@DF_IDD', 'url':'https://data-explorer.oecd.org/','license':'OECD data terms; attribution; verify third-party and dataset terms before publication','unit':'national currency per equivalised household, annual, current prices'},
 'ecb': {'title':'ECB euro foreign exchange reference rates', 'url':'https://www.ecb.europa.eu/stats/eurofxref/eurofxref.csv','license':'ESCB statistics reuse policy: attribution and unmodified data/metadata; verify derived use','unit':'currency units per EUR'},
}
for key, meta in sources.items():
    file = IN / INPUTS[key]
    meta.update({'input_file': INPUTS[key], 'sha256': hashlib.sha256(file.read_bytes()).hexdigest(), 'received_date':'2026-12-25'})

observations = []
stats = {}
for source, indicator in [('wdi_pli','PA.NUS.PRVT.PLI'), ('wdi_ppp','PA.NUS.PRVT.PP')]:
    with zipfile.ZipFile(IN / INPUTS[source]) as archive:
        names = archive.namelist()
        raw = next(n for n in names if n.startswith('API_') and n.endswith('.csv'))
        countries = next(n for n in names if n.startswith('Metadata_Country_'))
        table = pd.read_csv(archive.open(raw), skiprows=4)
        countrymeta = pd.read_csv(archive.open(countries))
    if set(table['Indicator Code']) != {indicator}:
        raise ValueError(f'Wrong indicator in {source}')
    table = table.merge(countrymeta[['Country Code', 'Region']], on='Country Code', validate='one_to_one')
    table = table[table.Region.notna()]
    count = 0
    for _, row in table.iterrows():
        for year in range(2021, 2026):
            value = row.get(str(year))
            if pd.isna(value):
                continue
            if not math.isfinite(float(value)) or float(value) <= 0:
                raise ValueError(f'Invalid WDI {source} {row["Country Code"]} {year}')
            observations.append({'source':source,'indicator':indicator,'country_iso3':row['Country Code'],'country':row['Country Name'],'year':year,'value':float(value),'unit':sources[source]['unit'],'currency':None})
            count += 1
    stats[source] = {'records':count,'countries_2025':sum(1 for x in observations if x['source']==source and x['year']==2025)}

undp = pd.read_csv(IN / INPUTS['undp'], encoding='cp1252', low_memory=False)
if undp['iso3'].duplicated().any():
    raise ValueError('Duplicate UNDP country codes')
undp = undp[undp.iso3.str.fullmatch('[A-Z]{3}', na=False)]
variables = {'hdi':('human_development_index','index'), 'le':('life_expectancy_at_birth','years'), 'gnipc':('gnipc','2021 PPP dollars/person/year'), 'ineq_inc':('ineq_inc','Atkinson %'), 'hdi_rank':('hdi_rank','rank'), 'mys':('mean_years_of_schooling','years')}
for _, row in undp.iterrows():
    for prefix, (indicator, unit) in variables.items():
        for year in range(1990, 2026):
            value = row.get(f'{prefix}_{year}')
            if pd.isna(value):
                continue
            value = float(value)
            if not math.isfinite(value) or value < 0 or (prefix == 'hdi' and value > 1):
                raise ValueError(f'Invalid UNDP {row.iso3} {prefix} {year}')
            observations.append({'source':'undp','indicator':indicator,'country_iso3':row.iso3,'country':row.country,'year':year,'value':value,'unit':unit,'currency':None})
for prefix, (indicator, _) in variables.items():
    stats[indicator] = {'countries_2025':sum(1 for x in observations if x['source']=='undp' and x['indicator']==indicator and x['year']==2025)}

oecd = pd.read_csv(IN / INPUTS['oecd'], low_memory=False)
mask = ((oecd['MEASURE']=='INC_DISP') & (oecd['STATISTICAL_OPERATION']=='MEDIAN') & (oecd['UNIT_MEASURE']=='XDC_HH_EQ') & (oecd['AGE']=='_T') & (oecd['METHODOLOGY']=='METH2012') & (oecd['DEFINITION']=='D_CUR') & (oecd['PRICE_BASE']=='V'))
oecd = oecd[mask]
if oecd.duplicated(['REF_AREA','TIME_PERIOD']).any():
    raise ValueError('Ambiguous duplicate OECD country/year')
for _, row in oecd.iterrows():
    if pd.isna(row.OBS_VALUE):
        continue
    if not pd.isna(row.UNIT_MULT) and float(row.UNIT_MULT) != 0:
        raise ValueError('Unexpected OECD unit multiplier')
    if pd.isna(row.CURRENCY) or not math.isfinite(float(row.OBS_VALUE)) or float(row.OBS_VALUE) <= 0:
        raise ValueError('Invalid OECD value or currency')
    observations.append({'source':'oecd','indicator':'median_equivalised_disposable_income','country_iso3':row.REF_AREA,'country':row['Reference area'],'year':int(row.TIME_PERIOD),'value':float(row.OBS_VALUE),'unit':'national currency per equivalised household per year','currency':row.CURRENCY,'age':'all ages','methodology':'METH2012','definition':'D_CUR','price_base':'current','observation_status':row.OBS_STATUS})
stats['oecd'] = {'records':len(oecd),'countries':oecd.REF_AREA.nunique()}

with zipfile.ZipFile(IN / INPUTS['ecb']) as archive:
    text = archive.read('eurofxref.csv').decode('utf-8-sig')
rows = list(csv.reader(io.StringIO(text), skipinitialspace=True))
if len(rows) < 2 or rows[0][0] != 'Date':
    raise ValueError('Unexpected ECB format')
date = datetime.strptime(rows[1][0].strip(), '%d %B %Y').date().isoformat()
quotes = []
for cur, val in zip(rows[0][1:], rows[1][1:]):
    cur, val = cur.strip(), val.strip()
    if not cur or not val:
        continue
    if len(cur) != 3 or float(val) <= 0:
        raise ValueError('Invalid ECB quote')
    quotes.append({'currency':cur,'units_per_eur':float(val)})
stats['ecb'] = {'date':date,'currencies':len(quotes)}

keys = [(x['source'], x['indicator'], x['country_iso3'], x['year']) for x in observations]
if len(keys) != len(set(keys)):
    raise ValueError('Duplicate observation key')
for source in ('wdi_pli','wdi_ppp'):
    have = {x['country_iso3'] for x in observations if x['source']==source and x['year']==2025}
    if not TARGET.issubset(have):
        raise ValueError(f'Missing target countries from {source}: {TARGET-have}')
for code in TARGET:
    for indicator in ('human_development_index','life_expectancy_at_birth'):
        if not any(x['source']=='undp' and x['country_iso3']==code and x['indicator']==indicator and x['year']==2025 for x in observations):
            raise ValueError(f'Missing UNDP {indicator} for {code}')

result = {'schema_version':1,'generated_from_received_files':'2026-12-25','sources':sources,'statistics':stats,'observations':observations,'ecb_reference_rates':{'date':date,'base_currency':'EUR','source':'ecb','quotes':quotes}}
tmp = OUT.with_suffix('.json.tmp')
tmp.write_text(json.dumps(result, ensure_ascii=False, separators=(',', ':'), allow_nan=False), encoding='utf-8')
json.loads(tmp.read_text(encoding='utf-8'))
os.replace(tmp, OUT)
print(json.dumps(stats, ensure_ascii=False, indent=2))
print(f'Wrote {len(observations)} observations to {OUT}; original files unchanged.')
