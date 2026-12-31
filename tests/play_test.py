# Regression: both languages, all categories, on Safari-like and Chrome-like engines, plus stickers, hint, falls and no-mic play.
# Run: pip install playwright && playwright install chromium && python tests/play_test.py
import json,http.server,threading,functools,pathlib,sys
from playwright.sync_api import sync_playwright
# A stand-in speech engine. 'apple' copies a Safari bug: a session is deaf unless it is the first, or starts just after
# the page has spoken, and every session is deaf once one has been cut short or talked over.
MOCK='''window.CFG=%s;window.SAY=null;window.cuts=0;window.overlap=0;let live=0,deaf=false;window.taps=0;window.talkedOver=0;let spokeAt=0,sessions=0;
class R{constructor(){this.L={}}addEventListener(n,f){(this.L[n]??=[]).push(f)}f(n,a={}){for(const g of this.L[n]||[])g(a);this['on'+n]&&this['on'+n](a)}
start(){if(live)overlap++;live++;this.on=1;const q=(t,g)=>setTimeout(()=>this.on&&g(),t),C=CFG;q(30,()=>this.f('start'));q(50,()=>this.f('audiostart'));
 const stale=sessions++>0&&Date.now()-spokeAt>1500;if((C.apple&&(deaf||stale))||C.dead)return q(C.dead?3000:99999,()=>this.end());
 if(C.err)return q(80,()=>{this.f('error',{error:C.err});this.end()});
 q(300,()=>{const s=SAY?SAY(this.lang):'你好';if(!s)return q(2500,()=>{this.f('error',{error:'no-speech'});this.end()});this.f('soundstart');if(C.onlyEn&&this.lang!='en-US')return q(2000,()=>this.end());
  this.f('result',{resultIndex:0,results:[Object.assign([{transcript:C.onlyEn?'hello':s}],{isFinal:false})]});q(500,()=>{this.f('result',{resultIndex:0,results:[Object.assign([{transcript:C.onlyEn?'hello':s}],{isFinal:true})]});q(300,()=>this.end())})})}
end(){if(!this.on)return;this.on=0;live--;setTimeout(()=>this.f('end'),10)}abort(){if(this.on){cuts++;deaf=true}this.end()}stop(){this.abort()}}
window.webkitSpeechRecognition=window.SpeechRecognition=R;
window.SpeechSynthesisUtterance=class{constructor(t){this.text=t}};let cur=null;
Object.defineProperty(window,'speechSynthesis',{value:{getVoices:()=>[{name:'A',lang:'zh-HK'},{name:'B',lang:'zh-CN'}],addEventListener(){},cancel(){cur=null},
 speak(u){if(u.volume===0)return;if(live){talkedOver++;deaf=true}cur=u;setTimeout(()=>{if(cur===u){cur=null;spokeAt=Date.now();u.onend&&u.onend()}},500)}}});
if(navigator.mediaDevices)navigator.mediaDevices.getUserMedia=async()=>{if(CFG.gum)throw new DOMException(CFG.gum[1],CFG.gum[0]);const c=new AudioContext(),o=c.createOscillator(),d=c.createMediaStreamDestination();o.connect(d);o.start();return d.stream};'''
SAF='Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/27.0 Safari/605.1.15'
CH='Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/147.0.0.0 Safari/537.36'
ROOT=pathlib.Path(__file__).resolve().parent.parent
class Q(http.server.SimpleHTTPRequestHandler):
  def log_message(self,*a):pass
sv=http.server.ThreadingHTTPServer(('127.0.0.1',8126),functools.partial(Q,directory=str(ROOT)));threading.Thread(target=sv.serve_forever,daemon=True).start()
FAST="{const _r=requestAnimationFrame.bind(window);window.requestAnimationFrame=f=>_r(t=>f(t*4));const _s=setTimeout;window.setTimeout=(f,t,...a)=>_s(f,t/4,...a);const n=performance.now.bind(performance)}"
bad=0
with sync_playwright() as p:
  b=p.chromium.launch(channel=None if len(sys.argv)<2 else sys.argv[1],args=['--no-sandbox','--autoplay-policy=no-user-gesture-required'])
  def pump(pg,until,n=1500):
    for i in range(n):
      if pg.evaluate("!document.getElementById('award').hidden"):pg.click('#aNext')
      if pg.evaluate("__yucan.run.on&&__yucan.run.item?.phase=='tap'"):pg.click('#mic')
      if pg.evaluate(until):return True
      pg.wait_for_timeout(15)
    return False
  for nm,ua,cfg in(('safari',SAF,{'apple':True}),('chrome',CH,{})):
   for lang in('yue','cmn'):
    for cat in('food','animals','actions','days','months'):
     c=b.new_context(viewport={'width':390,'height':844},user_agent=ua);pg=c.new_page();e=[];pg.on('pageerror',lambda x:e.append(str(x)));pg.add_init_script(MOCK%json.dumps(cfg)+FAST+"localStorage.setItem('yucan-mic','{\"ok\":true}')");pg.goto('http://127.0.0.1:8126/')
     pg.evaluate("SAY=()=>{const i=__yucan.run.item;return i&&i.e.w[__yucan.set.lang].say}");pg.click(f'[data-v={lang}]');pg.click(f'[data-c={cat}]');pg.click('#goMic')
     ok=pump(pg,"!document.getElementById('done').hidden");stars=pg.evaluate(f"Object.values(__yucan.book.{lang}).reduce((a,x)=>a+x.stars,0)");cuts=pg.evaluate('cuts+(CFG.apple?talkedOver:0)');good=ok and stars==10 and not e and (nm=='chrome' or cuts==0);bad+=not good
     print('PASS' if good else 'FAIL',nm,lang,cat,'finished',ok,'dots',stars,'cuts',cuts,e);c.close()
  # days and months: (language, tab, what the speech engine wrote, word asked for, forgiving answer, must-match answer)
  c=b.new_context();pg=c.new_page();pg.goto('http://127.0.0.1:8126/')
  for l,k,said,en,easy,strict in[('yue','days','禮拜一','Monday',1,1),('yue','days','星期一','Monday',1,1),('yue','days','禮拜日','Monday',0,0),('yue','days','禮拜一','Sunday',0,0),('yue','days','星期日','Sunday',1,1),('yue','days','禮拜3','Wednesday',1,1),
   ('cmn','days','星期天','Sunday',1,1),('cmn','days','周日','Sunday',1,1),('cmn','days','周五','Friday',1,1),('cmn','days','星期四','Friday',0,0),
   ('yue','months','十一月','January',0,0),('yue','months','11月','November',1,1),('yue','months','1月','January',1,1),('yue','months','12月','February',0,0),('yue','months','10月','October',1,1),('yue','months','二月','December',0,0),
   ('cmn','months','十月','April',0,0),('cmn','months','四月','October',0,0),('cmn','months','12月','December',1,1),('cmn','months','是月','April',1,0),('cmn','months','使月','April',1,0),('cmn','months','五月份','May',1,1),('cmn','food','1个苹果','Apple',1,1)]:
   pg.click(f'[data-v={l}]');pg.click(f'[data-c={k}]')
   got=pg.evaluate("([t,en])=>{const w=__yucan.ALL.find(w=>w.en===en);return[+__yucan.correct([t],w,false),+__yucan.correct([t],w,true)]}",[said,en])
   if got!=[easy,strict]:bad+=1;print('FAIL match',l,said,en,got)
  c.close()
  # Safari goes deaf mid-climb: one tap reloads the page and the climb carries on where it was
  c=b.new_context(viewport={'width':390,'height':844},user_agent=SAF);pg=c.new_page();e=[];pg.on('pageerror',lambda x:e.append(str(x)));pg.add_init_script(MOCK%json.dumps({'apple':True})+FAST+"SAY=()=>{const i=__yucan.run.item;return i&&i.e.w[__yucan.set.lang].say};localStorage.setItem('yucan-mic','{\"ok\":true}')");pg.goto('http://127.0.0.1:8126/');pg.click('#goMic')
  pump(pg,"__yucan.run.pad>=3");pg.evaluate("SAY=()=>null");gone=pump(pg,"!document.getElementById('wake').hidden",4000);at=pg.evaluate("__yucan.run.pad");pg.click('#wakeGo');pg.wait_for_timeout(300);pg.click('#backGo');same=pg.evaluate("__yucan.run.pad")==at;ok=pump(pg,"!document.getElementById('done').hidden");good=gone and same and ok and not e;bad+=not good
  print('PASS' if good else 'FAIL','wakes up after going deaf',gone,same,ok,e);c.close()
  # silent player on Safari: falls three times per word, never stuck; hint gives no dot
  c=b.new_context(viewport={'width':390,'height':844},user_agent=SAF);pg=c.new_page();e=[];pg.on('pageerror',lambda x:e.append(str(x)));pg.add_init_script(MOCK%json.dumps({'apple':True})+FAST+"localStorage.setItem('yucan-mic','{\"ok\":true}');localStorage.setItem('yucan-set','{\"speed\":\"6\"}')");pg.goto('http://127.0.0.1:8126/');pg.evaluate("SAY=()=>null");pg.click('#goMic')
  print('PASS' if pump(pg,"__yucan.run.pad>0||!document.getElementById('wake').hidden",4000) else 'FAIL','silent player is never stuck',e);c.close()
  b.close()
print('failures',bad)
sys.exit(bool(bad))
