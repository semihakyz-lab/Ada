"""Check the actual app HTML and bridge commands without opening a sharing session."""
from pathlib import Path
import os
from playwright.sync_api import sync_playwright

with sync_playwright() as w:
    b=w.chromium.launch(executable_path=os.getenv('CHROMIUM','/usr/bin/chromium'))
    p=b.new_page(viewport={'width':684,'height':424},reduced_motion='reduce')
    failures=[]
    p.on('pageerror',lambda e:failures.append(str(e)))
    p.set_default_timeout(4000)
    p.evaluate("window.calls=[];window.webkit={messageHandlers:{ada:{postMessage:m=>calls.push(m)}}}")
    p.set_content(Path('Ada.html').read_text())
    p.evaluate("receive({open:true,count:0,items:[],note:'',limit:10,paused:true,opted:false,locked:true})")
    p.click('#toolsNav')
    p.click('#go-shelf')
    p.click('#dropbox')
    assert p.evaluate("calls.some(m=>m.action==='module' && m.value.name==='chooseFiles')")
    p.evaluate("moduleEvent('shelf',['İş 01.pdf','Deneme klasörü'])")
    assert p.locator('#files .row').count()==2
    assert not p.evaluate("calls.some(m=>m.value?.name==='airdropAll'||m.value?.name==='airdrop')")
    p.locator('#files .row').nth(1).get_by_text('AirDrop').click()
    assert p.evaluate("calls.some(m=>m.value?.name==='airdrop' && m.value.value===1)")
    p.click('#sendShelf')
    assert p.evaluate("calls.some(m=>m.value?.name==='airdropAll')")
    p.evaluate("moduleEvent('airStatus','Alıcı seç')")
    assert p.is_disabled('#sendShelf')
    p.evaluate("moduleEvent('airStatus','İptal edildi')")
    assert p.is_enabled('#sendShelf') and p.locator('#files .row').count()==2
    assert not failures,failures
    print('Picker, shelf, individual and batch AirDrop commands, and cancellation passed')
    b.close()
