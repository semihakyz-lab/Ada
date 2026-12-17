from pathlib import Path
import os
from playwright.sync_api import sync_playwright

with sync_playwright() as w:
    b=w.chromium.launch(executable_path=os.getenv("CHROMIUM","/usr/bin/chromium"),args=["--no-sandbox"])
    p=b.new_page(viewport={"width":392,"height":446},reduced_motion="reduce")
    p.set_content("<!doctype html><script>window.log=[];window.webkit={messageHandlers:{wheel:{postMessage:x=>log.push(x)}}}</script>"+Path("Wheel.html").read_text())
    assert p.evaluate('log[0].action')=='ready'
    def show(page,n=7,disabled=''):
        p.evaluate('''([page,n,disabled])=>showWheel({session:17,page,disabled,clips:Array.from({length:n},(_,i)=>({id:String(i),label:"<img> "+i})),quick:["Çalışma","Kitap"]})''',[page,n,disabled])
        assert p.locator('nav').bounding_box()['x']>=0
        assert p.evaluate("""()=>[...document.querySelectorAll('.slot')].every(b=>{const r=b.firstChild.getBoundingClientRect();return document.elementFromPoint(r.x+r.width/2,r.y+r.height/2).closest('button')===b})""")
    for n in range(8):
        show(1,n)
        assert p.locator('.slot').count()==min(n,5) and p.locator('img').count()==0
    for lock in ('Kapalı','Kilitli'):
        show(1,5,lock)
        assert p.locator('.slot').count()==0 and p.inner_text('#title')==lock
    show(1)
    p.keyboard.press('5')
    p.wait_for_timeout(50);assert p.evaluate("log.at(-1).value==='4'")
    show(0)
    assert p.evaluate("document.getAnimations().length")==0
    p.keyboard.press('ArrowRight')
    p.keyboard.press('Enter')
    p.wait_for_timeout(50);assert p.evaluate("log.at(-1).value==='HEX'")
    show(2)
    p.click('nav button:last-child')
    assert p.evaluate('log.at(-1).value')=='3'
    show(3)
    p.keyboard.press('Escape')
    p.wait_for_timeout(50);assert p.evaluate("log.at(-1).action==='close'")
    p.evaluate("clearWheel()")
    assert not p.is_visible('#panel') and not p.locator('.slot').count()
    print('Wheel input and privacy checks passed')
