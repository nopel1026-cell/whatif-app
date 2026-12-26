import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {readFile,mkdtemp} from 'node:fs/promises';
import {resolve,extname,sep} from 'node:path';
import {tmpdir} from 'node:os';
const dir=resolve('build/summary-web');
const server=createServer(async(req,res)=>{
 const file=resolve(dir,'.'+(req.url==='/'?'/index.html':new URL(req.url,'http://localhost').pathname));
 try{
 if(!file.startsWith(dir+sep)) throw Error();
 const bytes=await readFile(file);
 res.setHeader('Content-Type',({'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.json':'application/json'})[extname(file)]??'application/octet-stream');
 res.end(bytes);
 }catch{res.writeHead(404);res.end();}
});
await new Promise(done=>server.listen(0,'127.0.0.1',done));
const profile=await mkdtemp(resolve(tmpdir(),'whatif-hdi-'));
const browser=spawn('C:/Program Files/Google/Chrome/Application/chrome.exe',['--headless=new','--window-size=1280,900','--no-first-run','--user-data-dir='+profile,'--enable-logging=stderr','--remote-debugging-port=0','http://127.0.0.1:'+server.address().port+'/']);
const wait=ms=>new Promise(done=>setTimeout(done,ms));
let passed=false;
try{
 for(let n=0;n<40;n++){
 await wait(750);
 const port=await readFile(resolve(profile,'DevToolsActivePort'),'utf8').catch(()=>null);
 if(!port)continue;
 const tabs=await fetch('http://127.0.0.1:'+port.split('\n')[0]+'/json/list').then(r=>r.json());
 if(tabs.some(t=>t.title==='COUNTRY_COMPARISON_CHROME_PASS')) { console.log('COUNTRY_COMPARISON_CHROME_PASS');passed=true;break; }
 if(n===39) console.log(tabs.map(t=>t.title));
 }
 if(!passed)throw Error('Country comparison check failed');
}finally{browser.kill();server.close();}
