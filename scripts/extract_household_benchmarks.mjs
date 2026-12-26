import {readFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {rows} from './read_housing.mjs';
const db=JSON.parse(readFileSync('data/compiled_2026-12-25.json','utf8'));
const codes=new Set(['AUS','CAN','CHN','GBR','MNG','NZL','POL','RUS','URY','USA','ZAF']);
const names={Australia:'AUS',Canada:'CAN','United Kingdom':'GBR','New Zealand':'NZL',Poland:'POL','United States':'USA'};
const years={AUS:2021,CAN:2022,GBR:2022,NZL:2017,POL:2024,USA:2023};
const observations=[];
for(const r of db.observations){
 if(r.source==='oecd' && r.indicator==='median_equivalised_disposable_income' && codes.has(r.country_iso3)){
 const old=observations.find(x=>x.indicator===r.indicator&&x.country_iso3===r.country_iso3);
 if(!old || old.year<r.year){
  if(old)observations.splice(observations.indexOf(old),1);
  observations.push(r);
 }
 }
}
for(const row of rows(1)){
 const key=Object.keys(row).find(k=>/^L\d+$/.test(k));
 const code=names[row[key]];
 if(!code)continue;
 const n=key.slice(1),value=row['N'+n];
 if(typeof value!=='number'||value<=0||value>=1)continue;
 observations.push({source:'oecd_housing',indicator:'rent_burden',country_iso3:code,year:years[code],value:value*100,unit:'percent of disposable household income',currency:null});
}
const archive='data/manual/wdi_consumption.zip';
const list=execFileSync('tar',['-tf',archive],{encoding:'utf8'}).split(/\r?\n/);
const member=list.find(n=>n.startsWith('API_NE.CON.PCAP.PP.CD_')&&n.endsWith('.csv'));
if(!member)throw Error('Missing WDI consumption series');
const csv=execFileSync('tar',['-xOf',archive,member],{encoding:'utf8',maxBuffer:30e6});
const parse=line=>[...line.matchAll(/(?:^|,)("(?:[^"]|"")*"|[^,]*)/g)].map(m=>m[1].replace(/^"|"$/g,'').replace(/""/g,'"'));
const lines=csv.split(/\r?\n/);
const headerIndex=lines.findIndex(l=>l.startsWith('"Country Name"'));
const header=parse(lines[headerIndex]);
for(const line of lines.slice(headerIndex+1)){
 const cols=parse(line),code=cols[1];
 if(!codes.has(code)||cols[3]!=='NE.CON.PCAP.PP.CD')continue;
 for(let i=header.length-1;i>=4;i--){
  if(/^20\d\d$/.test(header[i])&&cols[i]&&Number.isFinite(+cols[i])&&+cols[i]>0){
   observations.push({source:'wdi',indicator:'household_consumption_ppp',country_iso3:code,year:+header[i],value:+cols[i],unit:'current international dollars per person per year',currency:null});
   break;
  }
 }
}
console.log(JSON.stringify(observations));

