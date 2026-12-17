from playwright.sync_api import sync_playwright
from pathlib import Path
import os
with sync_playwright() as w:
 b=w.chromium.launch(executable_path=os.getenv('CHROMIUM','/usr/bin/chromium'),args=['--no-sandbox'])
 p=b.new_page(viewport={'width':900,'height':550},device_scale_factor=2)
 errors=[]
 p.on('pageerror',lambda e:errors.append(str(e)))
 p.set_default_timeout(2500)
 p.set_content(Path('../Ada-Onizleme.html').read_text())
 p.evaluate("""()=>{mock.items=[];send('toggle');setStyle('shape','notch')}""")
 p.wait_for_timeout(500)
 assert not errors,errors
 assert p.locator('#mini .mark').count()==0 and not p.is_visible('#total')
 assert not p.is_visible('#weather')
 for code,day,kind in [(0,True,'sun'),(0,False,'moon'),(1,True,'partly'),(3,True,'cloud'),(45,True,'fog'),(53,True,'drizzle'),(66,True,'ice'),(95,False,'storm'),(99,False,'hail'),(75,True,'snow'),(65,True,'rain')]:
  p.evaluate("([code,day])=>updateExtras({...extras,weather:code===75?'-3°':'12°',weatherCity:'İstanbul',weatherCode:code,daylight:day,wind:15})",[code,day])
  assert p.get_attribute('#island','data-sky')==kind
  assert p.is_visible('#weather')
  if kind in ['rain','snow','cloud']:
   p.evaluate("document.getAnimations().filter(a=>a.animationName==='waterFill').forEach(a=>a.finish())")
   p.wait_for_timeout(220)
   p.screenshot(path='../Ada-'+kind+'.png',clip=p.locator('#island').bounding_box())
  assert abs(p.evaluate("""()=>{let a=$('island').getBoundingClientRect(),b=$('clock').getBoundingClientRect();return a.x+a.width/2-b.x-b.width/2}"""))<.1
 p.click('#weather')
 assert p.is_visible('#forecast')
 p.evaluate("select('shelf');moduleEvent('drop','air')")
 p.wait_for_timeout(650)
 assert p.is_visible('#dropTargets')
 p.screenshot(path='../Ada-AirDrop.png',clip=p.locator('#island').bounding_box(),scale='css')
 r=p.locator('#airTarget').bounding_box()
 a=p.locator('#island').bounding_box()
 assert (r['x']-a['x'],r['y']-a['y'],r['width'],r['height'])==(349,76,315,324),(r,a)
 p.evaluate("moduleEvent('drop',false);moduleEvent('shelf',['a.png','b.pdf'])")
 assert p.is_visible('#sendShelf')
 p.evaluate("moduleEvent('shelf',['file']);mock.items=[{label:'x',id:1,kind:'text'}];send('toggle');audioUpdate(sampleAudio)")
 p.wait_for_timeout(450)
 assert p.is_visible('#total') and p.is_visible('#miniPods')
 assert not p.is_visible('#sendShelf')
 p.evaluate("receive({...state,paused:true,count:1})")
 assert not p.is_visible('#total')
 p.emulate_media(reduced_motion='reduce')
 p.wait_for_timeout(400)
 assert p.evaluate("document.getAnimations().length")==0
 assert not errors,errors
 print("11 weather variants, clock centering, empty board and drag targets passed")
