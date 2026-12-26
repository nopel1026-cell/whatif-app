import fs from 'node:fs';
import {loadCached} from './lib/world_bank_ranking.mjs';
import {resolve} from 'node:path';
const read=p=>JSON.parse(fs.readFileSync(p));
fs.mkdirSync('build',{recursive:true});
for(const [file,url] of [['rc1','https://raw.githubusercontent.com/mledoze/countries/master/countries.json'],['wb','https://api.worldbank.org/v2/country/all?format=json&mrnev=1&per_page=300']]){
 const response=await fetch(url,{signal:AbortSignal.timeout(30000)});
 if(!response.ok)throw Error(url);
 fs.writeFileSync('build/'+file+'.json',JSON.stringify(await response.json()));
}
const countries=read('build/rc1.json');
const wb=read('build/wb.json')[1].filter(c=>c.region.id!=='NA');
const old=read('assets/countries.json');
const regions={Africa:'SSF',Asia:'EAS',Europe:'ECS',Oceania:'EAS',Americas:'LCN',Antarctic:'Antarctic'};
const overrides={COK:'NZD',ESH:'MAD',PSE:'ILS',ZWE:'ZWG',PAN:'USD',SHN:'SHP',VEN:'VES',SLE:'SLE',BGR:'EUR',HRV:'EUR',CUW:'XCG',SXM:'XCG'};
const catalog=countries.map(c=>{
 const code=c.cca3, prior=old.find(x=>x.iso3===code);
 const region=wb.find(x=>x.id===code)?.region.id??regions[c.region];
 return {iso3:code,name:prior?.name??c.translations.rus?.common??c.name.common,en:c.name.common,currency:overrides[code]??Object.keys(c.currencies)[0]??'',region};
}).sort((a,b)=>a.en.localeCompare(b.en));
if(new Set(catalog.map(c=>c.iso3)).size<249)throw Error('Incomplete catalog');
const data=read('assets/country_comparisons.json');
const extra=read('data/extra.json');
const ids=Object.keys(extra);
for(const [i,id] of ids.entries()){
 data.metrics[id]={code:id,source:'wdi',comparison:'same_year',url:'https://data.worldbank.org/indicator/'+id,unit:['current USD','µg/m³','% labour force','% GDP','current USD'][i]};
 data.series[id]=extra[id];
}
const url='https://api.worldbank.org/v2/country/all/indicator/'+ids.join(';')+'?source=2&date=2015:2026&format=json&per_page=2000';
const cache=await loadCached(url,{cacheDir:resolve('data/cache/comparison-wdi'),ttlMs:604800000});

for(const id of ids){
 const rows=cache.rows.filter(r=>r.indicator.id===id && Number.isFinite(r.value));
 if(rows.length<100)throw Error('Insufficient coverage '+id);
 for(const r of rows)if(catalog.some(c=>c.iso3===r.countryiso3code)) (data.series[id][r.countryiso3code]??={})[r.date]=r.value;
}

data.countries=catalog.map(c=>c.iso3);
fs.writeFileSync('assets/countries.json',JSON.stringify(catalog,null,2));
fs.writeFileSync('assets/country_comparisons.json',JSON.stringify(data));
console.log(catalog.length,cache.rows.length);
