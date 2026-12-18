from playwright.sync_api import sync_playwright
from pathlib import Path
import os
with sync_playwright() as w:
 b=w.chromium.launch(executable_path=os.getenv('CHROMIUM','/usr/bin/chromium'),args=['--no-sandbox'])
 p=b.new_page(viewport={'width':900,'height':550})
 p.set_default_timeout(2300)
 errors=[]
 p.on('pageerror',lambda e:errors.append(str(e)))
 p.set_content(Path('../Ada-Onizleme.html').read_text())
 p.wait_for_timeout(550)
 p.evaluate("if(!state.open)send('toggle');select('themes')")
 for i,v in enumerate(['Gümüş','Altın','Çelik','Bakır']):
  p.click('#finishes [data-metal="'+v+'"]')
  assert p.get_attribute('body','data-metal')==v
 p.wait_for_timeout(490)
 p.screenshot(path='../Ada-Metal.png',clip={'x':78,'y':29,'width':744,'height':479})
 p.evaluate("""()=>{state.audioAllowed=true;select('sound');audioUpdate({name:'AirPods',levels:{batteryLeft:81,batteryRight:72,batteryCase:53},nearby:true});window.firstMeter=$('meters').firstChild;audioUpdate({name:'AirPods',levels:{batteryLeft:81,batteryRight:72,batteryCase:53},nearby:true});nearbyBattery(70)}""")
 assert p.evaluate("firstMeter===$('meters').firstChild")
 assert '70' in p.inner_text('#caseStatus')
 p.wait_for_timeout(420)
 p.screenshot(path='../Ada-Pil.png',clip={'x':78,'y':29,'width':744,'height':479})
 p.evaluate("send('toggle')")
 p.evaluate('nearbyBattery(40)')
 p.wait_for_timeout(530)
 assert p.is_visible('#nearValue') and not p.is_visible('#miniLevels')
 assert '40' in p.inner_text('#nearValue')
 p.evaluate("audioUpdate({name:'AirPods',nearby:false});nearbyBattery(60)")
 assert not p.is_visible('#nearValue')
 assert not errors,errors
 print("Metal and proximity UI tests passed")
