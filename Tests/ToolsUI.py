from playwright.sync_api import sync_playwright
from pathlib import Path
import os
with sync_playwright() as w:
 b=w.chromium.launch(executable_path=os.environ.get('CHROMIUM','/usr/bin/chromium'))
 p=b.new_page(viewport={'width':684,'height':424},reduced_motion='reduce')
 errors=[]
 p.on('pageerror',lambda e:errors.append(str(e)))
 p.set_default_timeout(2200)
 p.evaluate("window.calls=[];window.webkit={messageHandlers:{ada:{postMessage:m=>calls.push(m)}}}")
 p.set_content(Path('Ada.html').read_text())
 p.evaluate("receive({open:true,count:0,items:[],note:'',limit:10,paused:false,opted:true})")
 p.fill('#query','1450 * 1.20')
 assert p.evaluate("typeof solve==='undefined' && !document.querySelector('#answer')")
 p.keyboard.press('Meta+k')
 assert p.is_visible('#hub') and p.is_hidden('#launchers')
 assert p.locator('#fast button').count()==5 and p.locator('#toolbox button').count()==8
 assert p.locator('#fast').bounding_box()['y']<p.locator('#toolbox').bounding_box()['y']
 p.evaluate("moduleEvent('quick',Array(4).fill('Görselleri dönüştür ve boyutlandır'))")
 assert p.evaluate("['hub','launchers','fast','toolbox'].every(id=>$(id).scrollWidth<=$(id).clientWidth+1 && $(id).scrollHeight<=$(id).clientHeight+1)")
 p.evaluate("updateExtras({skyOn:true,skyOptions:['Güncel hava','Güneş','Yıldızlı gece','Parçalı bulut','Bulut','Sis','Rüzgâr','Çisenti','Yağmur','Kar','Donan yağmur','Dolu','Fırtına','Buz ve kırağı','Sonbahar'],skyPick:'Kar',skyReady:true,skyLevel:1})")
 p.evaluate("updateExtras({...extras,skyPhysics:true})")
 p.wait_for_timeout(360)
 assert p.evaluate("typeof syncSkyGeometry==='undefined' && !calls.some(m=>m.value?.name==='skyRects')")
 p.evaluate("updateExtras({...extras,skyPhysics:false})")
 p.click('#goSky')
 p.evaluate("updateExtras({...extras,skyPaused:true})")
 assert p.is_disabled('#skySweep') and 'Tam ekranda' in p.inner_text('#skyTip')
 p.evaluate("updateExtras({...extras,skyPaused:false})")
 assert p.is_enabled('#skySweep')
 assert p.locator('#skyChoices button').count()==15
 for label in ['Sonbahar','Buz ve kırağı']:
  p.locator('#skyChoices').get_by_text(label,exact=True).click()
  assert p.evaluate("calls.at(-1).value.value")==label
 p.click('#skyWidget')
 assert p.evaluate("calls.at(-1).value.name==='skyWidget'")
 assert p.evaluate("$('skyPanel').scrollHeight<=$('skyPanel').clientHeight+1")
 for sel,name in [('#skyChoices button:first-child','skyPick'),('#skyLevels button:last-child','skyLevel'),('#skySweep','skySweep'),('#skyToggle','skyToggle')]:
  p.click(sel)
  assert p.evaluate("calls.at(-1).value.name")==name
 p.click('#skyPanel .heading button:first-child')
 p.click('#go-actions')
 assert p.is_hidden('#commands')
 p.evaluate("updateExtras({scripts:['örnek.sh'],rates:{day:'2026-01-01',values:{TRY:40,USD:2,EUR:1}}})")
 p.click('#userScripts button')
 assert p.evaluate("calls.at(-1).value.name==='script' && calls.at(-1).value.value===0")
 p.click('#actions .heading button')
 p.click('#fast button:last-child')
 assert '20,0000 ₺' in p.inner_text('#currencyList')
 p.click('#rates .heading button')
 p.click('#awake')
 assert p.evaluate("calls.at(-1).value.name==='coffee'")
 p.keyboard.press('Meta+k')
 assert p.is_visible('#board')
 assert not errors,errors
 print('Combined tools, pinned actions, custom commands, rates, search and Command-K passed')
