from playwright.sync_api import sync_playwright
from pathlib import Path
import os
with sync_playwright() as w:
 b=w.chromium.launch(executable_path=os.environ.get('CHROMIUM','/usr/bin/chromium'))
 p=b.new_page(viewport={'width':900,'height':580})
 errors=[]
 p.on('pageerror',lambda e:errors.append(str(e)))
 p.set_content(Path('Tests/WeatherPlayground.html').read_text())
 p.wait_for_timeout(500)
 assert p.evaluate("mode.selectedIndex===0 && enabled.checked")
 p.screenshot(path='../Ada-3.2-Kar.png')
 rect=p.locator('header').bounding_box()
 x,y=450,rect['y']
 p.mouse.move(x,y)
 assert p.evaluate("pile[41]===0 && pile[10]>0")
 p.mouse.move(x,y+25)
 p.mouse.down()
 for a in [540,390,490]:p.mouse.move(a,y+25,steps=4)
 p.mouse.up()
 assert p.evaluate("pile.filter(n=>n>1).length<12")
 for i in range(13):
  p.select_option('#mode',index=i)
  p.wait_for_timeout(40)
 p.click('#enabled')
 assert p.evaluate("!enabled.checked")
 assert not errors,errors
 print('Preview controls, pointer sweep, window shaking and 13 modes passed')
