"""Run after prepare.py with Playwright + Chromium. Web view, not AppKit."""
from playwright.sync_api import sync_playwright
from pathlib import Path
import sys,statistics,time
with sync_playwright() as p:
 b=p.chromium.launch(executable_path='/usr/bin/chromium',args=['--no-sandbox'])
 page=b.new_page(viewport={'width':920,'height':720})
 page.set_default_timeout(3500)
 errors=[]
 page.on("pageerror",lambda err:errors.append(str(err)))
 page.set_content(Path(sys.argv[1] if len(sys.argv)>1 else '../Ada-Onizleme.html').read_text())
 page.wait_for_timeout(2100)
 run=page.evaluate
 run("()=>{ $('hello').hidden=true;receive({...state,open:true}) }")
 page.wait_for_timeout(620)
 c=page.context.new_cdp_session(page)
 c.send('Performance.enable')
 def metrics():return {m['name']:m['value'] for m in c.send('Performance.getMetrics')['metrics']}
 def click(s):
  return run("""async s=>{const t=performance.now();document.querySelector(s).click();await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));return performance.now()-t}""",s)
 print('settings ms',click('[data-tab=settings]'))
 c.send('HeapProfiler.collectGarbage')
 start=metrics()
 times=[]
 for _ in range(10):
  times.extend([click('#toolsNav'),click('[data-tab=settings]')])
 c.send('HeapProfiler.collectGarbage')
 a=metrics()
 time.sleep(3)
 z=metrics()
 print('tabs median ms, idle task %, heap MB before/after',statistics.median(times),100*(z['TaskDuration']-a['TaskDuration'])/(z['Timestamp']-a['Timestamp']),*[m['JSHeapUsedSize']/1e6 for m in (start,z)])
 run("()=>{document.body.classList.add('swiftSurface');document.body.classList.remove('glass','demo');$('island').className='docked'}")
 for size,name,closing in [(198,'',''),(480,'listening','leaving'),(408,'media','retract'),(344,'pulse','returnPulse'),(284,'pulse shortPulse','returnPulse'),(684,'open','folding')]:
  for shape in ('hardware','docked'):
   for phase in ('',closing):
    sample=run("""async cls=>{let n=$('island');n.className=cls;let frames=[];for(let i=0;i<8;i++){await new Promise(requestAnimationFrame);let s=getComputedStyle(n);frames.push([n.offsetWidth,s.clipPath,s.borderRadius,s.transform])}return frames}""",shape+' '+name+' '+phase)
    assert all(x==[size,'none','0px','none'] for x in sample),(name,phase,sample)
  run("()=>{$('island').className='"+name+"'}")
  page.wait_for_timeout(570)
  assert run("getComputedStyle($('island')).borderTopLeftRadius")!='0px',name
 assert not errors,errors
 print('surfaces passed')
