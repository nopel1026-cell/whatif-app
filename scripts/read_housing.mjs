import {execFileSync} from 'node:child_process';
const file='data/manual/oecd_housing_costs.xlsx';
const read=name=>execFileSync('tar',['-xOf',file,name],{encoding:'utf8',maxBuffer:30e6});
const decode=s=>s.replace(/&amp;/g,'&').replace(/&lt;/g,'<').replace(/&gt;/g,'>').replace(/&quot;/g,'"').replace(/&apos;/g,"'");
const strings=[...read('xl/sharedStrings.xml').matchAll(/<si>([\s\S]*?)<\/si>/g)].map(m=>decode([...m[1].matchAll(/<t(?:\s[^>]*)?>([\s\S]*?)<\/t>/g)].map(x=>x[1]).join('')));
export function rows(sheet){
 return [...read('xl/worksheets/sheet'+sheet+'.xml').matchAll(/<row\b[^>]*>([\s\S]*?)<\/row>/g)].map(m=>Object.fromEntries([...m[1].matchAll(/<c\b([^>]*?)(?<!\/)>([\s\S]*?)<\/c>/g)].flatMap(c=>{
 const ref=c[1].match(/\br="([A-Z]+\d+)"/)?.[1],v=c[2].match(/<v>(.*?)<\/v>/)?.[1];
 return ref&&v!==undefined?[[ref,/\bt="s"/.test(c[1])?strings[+v]:Number(v)]]:[];
 }))).filter(r=>Object.keys(r).length);
}
if(process.argv[2]==='inspect')for(const r of rows(7).slice(0,22)) console.log(JSON.stringify(r));
