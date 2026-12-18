"""Run from the source root with Playwright and Chromium installed."""
from playwright.sync_api import sync_playwright
import os
with sync_playwright() as runner:
    browser=runner.chromium.launch(executable_path=os.environ.get('CHROMIUM'))
    page=browser.new_page(viewport={'width':684,'height':424},reduced_motion='reduce')
    page.set_default_timeout(3000)
    requests=[]
    errors=[]
    page.on('request',lambda r:requests.append(r.url))
    page.on('pageerror',lambda e:errors.append(str(e)))
    page.evaluate('window.calls=[];window.webkit={messageHandlers:{ada:{postMessage(m){calls.push(m)}}}}')
    page.set_content(open('Ada.html').read())
    page.evaluate("""receive({open:true,count:0,items:[],note:'',limit:10,paused:true,opted:false,locked:true}); select('settings')""")
    assert page.is_visible('#unlock')
    for control in ['#persist','#ttl','#erase']:
        assert page.is_disabled(control)
    page.click('#unlock')
    assert page.evaluate('calls.filter(c=>c.action!==`inputFocus`).at(-1).action')=='unlock'
    page.evaluate('receive({...state,locked:false})')
    assert page.get_attribute('#boardActive','aria-checked')=='false'
    for control,action in [('ttl','expire'),('persist','save')]:
        page.click('#'+control)
        assert page.evaluate('calls.filter(c=>c.action!==`inputFocus`).at(-1).action')==action
    page.click('#nativeSettings')
    assert page.evaluate('calls.filter(c=>c.action!==`inputFocus`).at(-1).value.name')=='settings'
    page.evaluate("receive({...state,store:true});select('hub')")
    assert page.is_hidden('.directOnly')
    assert page.is_visible('#ocrQuick')
    assert not errors,errors
    assert not [url for url in requests if url.startswith(('http:','https:'))]
    print('Privacy UI, locked archive and WebKit message simulation passed')
