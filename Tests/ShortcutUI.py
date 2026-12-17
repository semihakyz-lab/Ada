import os
from playwright.sync_api import sync_playwright
with sync_playwright() as w:
 b=w.chromium.launch(executable_path=os.environ.get("CHROMIUM","/usr/bin/chromium"))
 p=b.new_page(viewport={'width':684,'height':424})
 p.set_default_timeout(2000)
 p.evaluate("window.calls=[];window.webkit={messageHandlers:{ada:{postMessage:m=>calls.push(m)}}}")
 p.set_content(open('Ada.html').read())
 p.evaluate("""receive({open:true,count:0,items:[],note:'',limit:10,paused:false,opted:true,hot:true,boardKey:'⌃⌘P'});select('settings')""")
 assert '⌃⌘P' in p.text_content('#keys')
 assert p.locator('#editKeys,[data-tab=quick],#answer').count()==0
 p.click('#nativeSettings')
 assert p.evaluate("calls.at(-1).value.name")=='settings'
 p.evaluate("moduleEvent('shotKey','⇧⌘S')")
 assert p.get_attribute('#shoot','title')=='⇧⌘S'
 p.evaluate("select('themes')")
 p.mouse.move(380,188)
 p.wait_for_timeout(400)
 for mode in ['Gümüş','Bakır','Altın','Çelik','Liquid Glass','Otomatik']:
  p.evaluate("mode=>updateExtras({mode,glass:true,scripts:[],rates:{}})",mode)
  bg=p.evaluate("getComputedStyle($('island'),'::after').backgroundImage")
  if mode in ['Liquid Glass','Otomatik']:
   assert '0.02' in bg,bg
  else:
   assert '0.03' in bg,bg
   assert p.evaluate("getComputedStyle($('island')).getPropertyValue('--cursor-gloss').trim()")=='#ffffff33'
   assert p.evaluate("getComputedStyle($('island')).getPropertyValue('--cursor-alloy').trim()").endswith('33')
 p.evaluate("receive({...state,hot:false,boardKey:''});select('settings')")
 assert '⌃⌘P' not in p.text_content('#keys')
 print('Shortcut menu, labels and all liquid highlights passed')
