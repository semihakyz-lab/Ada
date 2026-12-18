from playwright.sync_api import sync_playwright
import os
with sync_playwright() as runner:
    browser=runner.chromium.launch(executable_path=os.environ.get('CHROMIUM'))
    p=browser.new_page(viewport={'width':408,'height':148},reduced_motion='reduce')
    p.set_default_timeout(1800)
    errors=[]
    p.on('pageerror',lambda e:errors.append(str(e)))
    p.evaluate('window.calls=[];window.webkit={messageHandlers:{ada:{postMessage(m){calls.push(m)}}}}')
    p.set_content(open('Ada.html').read())
    p.evaluate('''receive({open:false,paused:true,opted:false,count:0,limit:10,items:[],audioAllowed:false,mediaAllowed:false});showPlayers({hover:true,rows:[]})''')
    assert p.is_visible('#peek') and p.is_hidden('#player')
    assert p.evaluate('calls.filter(c=>c.action!==`inputFocus`).at(-1).action')=='mediaSize'
    assert 'Kapalı' in p.inner_text('#peekBoard')
    for selector,action in [('#peekBoard','toggle'),('#peekMedia','mediaAccess'),('#peekAudio','toggle')]:
        p.click(selector)
        assert p.evaluate('calls.filter(c=>c.action!==`inputFocus`).at(-1).action')==action
    p.set_viewport_size({'width':684,'height':424})
    p.evaluate("receive({...state,open:true,note:''})")
    assert p.is_visible('#sound') and p.get_attribute('#refresh','aria-label')=='Pil bilgisini yenile'
    p.click('#refresh')
    assert p.evaluate('calls.filter(c=>c.action!==`inputFocus`).at(-1).action')=='refreshAudio'
    p.click('[data-tab=board]')
    assert p.is_hidden('#boardContents') and p.inner_text('#boardClosed')=='Kapalı'
    assert p.locator('#pause,#pause2,#resumeBoard').count()==0
    p.click('#boardActive')
    assert p.evaluate('calls.filter(c=>c.action!==`inputFocus`).at(-1).action')=='pause'
    p.evaluate("""receive({...state,paused:false,opted:true,items:[{id:'1',kind:'text',label:'Merhaba',time:5000}],count:1});window.card=document.querySelector('.card');receive({...state})""")
    assert p.evaluate("window.card===document.querySelector('.card')")
    p.evaluate("""receive({...state,items:[{id:'2',kind:'color',label:'#e90',time:5001}]})""")
    p.click('.convertHex')
    assert p.evaluate("calls.filter(c=>c.action!==`inputFocus`).at(-1)") == {'action':'module','value':{'name':'inspectHex','value':'#e90'}}
    assert '@"inspectHex"' in open('Modules.inc').read()
    p.evaluate("""receive({...state,open:false,items:[],mediaAllowed:true});showPlayers({hover:true,rows:[]});showPlayers({rows:[{id:'com.apple.Music',title:'Test',source:'Müzik',playing:true}]})""")
    assert p.is_visible('#player') and p.is_hidden('#peek')
    p.click('#playMedia')
    assert p.evaluate('calls.filter(c=>c.action!==`inputFocus`).at(-1).value.cmd')=='toggle'
    p.evaluate("audioUpdate({name:'AirPods 5',connected:true,levels:{device_batteryLevelLeft:'71%',device_batteryLevelRight:'65%'}})")
    assert p.is_visible('#arrival') and '%71' in p.inner_text('#miniLevels') and p.is_hidden('#player')
    assert not errors,errors
    print('Hover, access actions, card reuse, audio and transport simulation passed')
