"""Run after prepare.py. Test bundled pages, with a mock native bridge."""
import json,plistlib,re
from pathlib import Path
from playwright.sync_api import sync_playwright
catalog=json.loads(Path('Languages.json').read_text())
keys=set()
for name in [*Path('Native').glob('*/*.swift'),*Path('.').glob('*.inc'),Path('main.m'),Path('DropPanel.h')]:
 keys.update(x.strip() for x in re.findall(r'\bA?L\(@?"([^"]+)"',name.read_text()))
assert not keys-set(catalog),keys-set(catalog)
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path='/usr/bin/chromium')
 for code in ['tr','en','zh-Hans','ja','es','fr','de','ko']:
  folder=Path('Localized',code+'.lproj')
  words=plistlib.loads((folder/'Localizable.strings').read_bytes())
  assert words.keys()==catalog.keys() and all(words.values())
  assert len(plistlib.loads((folder/'InfoPlist.strings').read_bytes()))>=6
  errors=[]
  page=b.new_page(viewport={'width':684,'height':424},reduced_motion='reduce')
  page.on('pageerror',lambda e:errors.append(str(e)))
  run=page.evaluate
  run("window.calls=[];window.webkit={messageHandlers:{ada:{postMessage:m=>calls.push(m)}}}")
  page.set_content((folder/'Ada.html').read_text())
  assert not errors,errors
  page.add_style_tag(content="body{background:#000!important}")
  run("receive({open:true,count:1,items:[{id:'x',label:'Pano',kind:'text',time:Date.now()}],limit:10,paused:false,opted:true})")
  assert page.inner_text('.copy')=='Pano'
  assert page.inner_text('[data-tab=board]')==words['Pano']
  page.set_default_timeout(2500)
  for tab in ['settings','hub','focus','board']:
   page.click('[data-tab='+tab+']')
   page.wait_for_timeout(100)
   assert page.is_visible('#'+tab)
   if tab=='settings':page.screenshot(path='/tmp/'+code+'-settings.png')
   clipped=run("""Array.from(document.querySelectorAll('button')).filter(b=>b.offsetWidth&&b.textContent.trim()&&(b.scrollWidth>b.clientWidth+2||b.scrollHeight>b.clientHeight+2)).map(b=>[b.textContent,b.scrollWidth-b.clientWidth,b.scrollHeight-b.clientHeight])""")
   if clipped:print('overflow',code,tab,clipped)
  run("audioUpdate({name:'Ada',connected:true,levels:{batteryLeft:81,batteryRight:72,batteryCase:53}})")
  assert '81' in page.text_content('#meters')
  run("select('themes')")
  page.click('[data-metal="Gümüş"]')
  assert run("calls.some(c=>c.value?.name==='styleMode'&&c.value.value==='Gümüş')")
  assert not errors,errors
  page.close()
  page=b.new_page()
  page.on('pageerror',lambda e:errors.append(str(e)))
  page.set_content((folder/'Wheel.html').read_text())
  assert not errors,errors
  page.close()
  print(code,len(words),'ok')
