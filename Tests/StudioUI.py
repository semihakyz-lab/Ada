from pathlib import Path
from playwright.sync_api import sync_playwright
import os
with sync_playwright() as w:
 b=w.chromium.launch(executable_path=os.environ.get("CHROMIUM","/usr/bin/chromium"))
 p=b.new_page(viewport={"width":684,"height":424})
 p.set_default_timeout(2500)
 errors=[]
 p.on('pageerror',lambda exc:errors.append(str(exc)))
 p.evaluate("window.calls=[];window.webkit={messageHandlers:{ada:{postMessage:m=>calls.push(m)}}}")
 p.set_content(Path("Ada.html").read_text())
 p.add_style_tag(content="body{background:#08090b!important}body.swiftSurface #island.open{background:#09090c!important}")
 ev=p.evaluate
 ev("receive({open:false,paused:false,items:[],mediaAllowed:true,count:4});moduleEvent('savedKind','image')")
 p.wait_for_timeout(550)
 assert p.inner_text('#pulseName')=='Görsel kopyalandı'
 assert ev('calls.at(-1).value')==284
 p.locator('#island').screenshot(path='/tmp/notify38.png')
 ev("moduleEvent('savedKind','text');showPlayers({rows:[{id:'com.apple.Music',source:'Müzik',title:'Gecenin Rengi',artist:'Ada Studio',duration:234,position:92,playing:true}]})")
 p.wait_for_timeout(540)
 assert p.is_hidden('#pulseCard')
 assert ev("getComputedStyle($('island')).backgroundColor")=='rgb(0, 0, 0)'
 p.locator('#island').screenshot(path='/tmp/player38.png')
 p.click('#art')
 p.wait_for_timeout(350)
 p.locator('#island').screenshot(path='/tmp/tape38.png')
 ev(r"""moduleEvent('lrc',{song:chosen,text:'[00:01.00]ilk satır\n[01:29.50]ikinci satır\n[02:00]son'})""")
 assert p.inner_text('#verse')=='ikinci satır'
 ev("syncVerse({});closeMedia(true);receive({...state,open:true,note:'',count:0,limit:10,items:[]})")
 p.wait_for_timeout(450)
 p.screenshot(path='/tmp/pano38.png')
 p.click('#magnify')
 assert ev("calls.at(-1).value.name")=='lens'
 p.click('#toolsNav')
 p.click('#goStudio')
 p.fill('#askText','Deneme')
 p.click('#translate')
 p.click('#askSend')
 assert ev("calls.at(-1).value.value").endswith('Deneme')
 ev("moduleEvent('assistantReply',{text:'Deneme yanıtı'})")
 assert p.inner_text('#reply')=='Deneme yanıtı'
 p.screenshot(path='/tmp/ask38.png')
 p.click('#deskClock')
 assert ev('calls.at(-1).value.name')=='deskClock'
 assert not errors,errors
 print('Studio UI passed')
