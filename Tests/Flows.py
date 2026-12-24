"""Exercise the web UI with a stub macOS bridge."""
from playwright.sync_api import sync_playwright
from pathlib import Path
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path='/usr/bin/chromium')
 for motion in ['reduce','no-preference']:
  page=b.new_page(viewport={'width':684,'height':424},reduced_motion=motion)
  errors=[]
  page.on('pageerror',lambda e:errors.append(str(e)))
  page.set_default_timeout(3000)
  run=page.evaluate
  run("window.calls=[];window.webkit={messageHandlers:{ada:{postMessage:m=>calls.push(m)}}}")
  page.set_content(Path('Ada.html').read_text())
  run("receive({open:true,count:0,items:[],limit:10,paused:false,opted:true})")
  page.click('#toolsNav')
  page.click('#movie')
  assert run("calls.filter(c=>c.action==='module').at(-1).value.name==='record'")
  page.click('#go-agenda')
  page.click('#connect')
  assert run("calls.filter(c=>c.action==='module').at(-1).value.name==='agenda'")
  for reason in ['Takvim izni reddedildi','Takvim erişimi kısıtlı','Takvim hesabı yok','Okunabilir takvim yok']:
   run("reason=>moduleEvent('agenda',{on:true,reason})",reason)
   assert page.inner_text('#eventTitle')==reason and page.is_hidden('#join')
  run("moduleEvent('agenda',{on:true,at:0})")
  assert page.inner_text('#eventTitle')=='Yaklaşan toplantı yok' and page.is_hidden('#join')
  for host in ['meet.google.com','us02web.zoom.us','teams.microsoft.com']:
   run("host=>moduleEvent('agenda',{on:true,at:Date.now()+3600000,title:'Deneme',host})",host)
   assert page.is_visible('#join') and host in page.inner_text('#eventInfo')
  page.click('[data-tab=focus]')
  assert page.locator('#presets button').count()==5
  run("updateExtras({mode:'Pitch Black',glass:false,scripts:[]})")
  page.focus('#hours')
  page.keyboard.press('ArrowUp')
  page.click('#focusDuration button:not(#cancelEdit)')
  assert run('minutes===85&&!end')
  page.click('#start')
  assert run('end>0')
  page.click('#presets button:first-child')
  page.focus('#mins')
  page.keyboard.press('Home')
  page.click('#focusDuration button:not(#cancelEdit)')
  assert run('minutes===1&&!end')
  page.hover('#mins')
  page.mouse.wheel(0,130)
  page.wait_for_timeout(470)
  page.click('#focusDuration button:not(#cancelEdit)')
  assert run('minutes>1&&!end')
  assert run("$('focus').scrollHeight<=$('focus').clientHeight+1")
  for finish in ['Pitch Black','Takt','Liquid Glass','Otomatik','Gümüş','Bakır','Altın','Çelik']:
   run("mode=>updateExtras({mode,glass:mode!=='Pitch Black',scripts:[]})",finish)
   assert page.is_visible('#knob')==(finish!='Pitch Black')
  page.click('#presets button:nth-child(3)')
  page.locator('#knob').press('ArrowUp')
  assert run('minutes===26')
  rect=page.locator('#knob').bounding_box()
  x,y=rect['x']+rect['width']/2,rect['y']+rect['height']/2
  page.mouse.move(x,y-55)
  page.mouse.down()
  page.mouse.move(x+55,y,steps=12)
  page.mouse.up()
  assert run("minutes===46 && $('digits').dataset.time==='46:00'")
  page.click('#manual')
  page.click('#cancelEdit')
  run("select('skyPanel')")
  page.click('#skyAudio')
  assert run("calls.filter(c=>c.action==='module').at(-1).value.name==='skyAudio'")
  page.click('[data-tab=board]')
  assert run("$('sampler').offsetWidth===30 && getComputedStyle($('sampler'),'::before').width==='21px'")
  run("()=>{receive({...state,open:false});$('island').classList.add('docked')}")
  for code in [0,3,63,75,95]:
   run("code=>drawWeather({weather:'7°',weatherCode:code,daylight:true})",code)
   assert run("getComputedStyle($('sky')).display==='none' && getComputedStyle($('weather')).backgroundColor==='rgb(0, 0, 0)'")
  assert not errors,errors
  print(motion,'passed')
