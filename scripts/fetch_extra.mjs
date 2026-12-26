import fs from 'node:fs';
const ids=['NY.GDP.PCAP.CD','PA.NUS.PPPC.RF','EN.ATM.PM25.MC.M3','SL.UEM.TOTL.ZS','SE.XPD.TOTL.GD.ZS','SH.XPD.CHEX.PC.CD'];
const codes=JSON.parse(fs.readFileSync('assets/countries.json')).map(c=>c.iso3);
const out={};
for(const id of ids){
 const url='https://api.worldbank.org/v2/country/all/indicator/'+id+'?source=2&date=2015:2026&format=json&per_page=5000';
 const [meta,rows]=await (await fetch(url,{signal:AbortSignal.timeout(30000)})).json();
 if(meta.pages!==1 || !rows.length){console.log(id,meta);continue;}
 const values={};
 for(const r of rows)if(codes.includes(r.countryiso3code)&&Number.isFinite(r.value))(values[r.countryiso3code]??={})[r.date]=r.value;
 console.log(id,Object.keys(values).length);
 out[id]=values;
}
fs.writeFileSync('build/extra.json',JSON.stringify(out));

