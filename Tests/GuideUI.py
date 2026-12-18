from pathlib import Path
from playwright.sync_api import sync_playwright
import json,plistlib,sys
codes='tr en zh-Hans ja es fr de ko'.split()
labels=[]
for code in codes:
 d=plistlib.loads(Path('Localized',code+'.lproj','Localizable.strings').read_bytes())
 labels.append([d[k] for k in ['Pencere yerleşimi','Düzeni değiştir','Önizle · Sürükle · Esc ile iptal et','Boş']])
html=Path('Tests/GuidePreview.html').read_text().replace('FRAMES_HERE',Path(sys.argv[1]).read_text()).replace('LABELS_HERE',json.dumps(labels))
Path('../Ada-4.0.4-Yerlesim.html').write_text(html)
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path='/usr/bin/chromium')
 for n in range(4):
  p=b.new_page(viewport={'width':1000,'height':590})
  p.set_content(html)
  p.select_option('#lang',index=n)
  def frames():return p.evaluate('windows.map(rect)')
  initial=frames()
  r=p.locator('main').bounding_box()
  def drag(i,x,y):
   f=frames()[i]
   p.mouse.move(r['x']+f[0]+74,r['y']+f[1]+22)
   p.mouse.down()
   p.mouse.move(r['x']+x,r['y']+y,steps=6)
  drag(2,100,26);p.mouse.up()
  assert frames()==initial[:2]+[[0,0,321,480]]
  p.screenshot(path='/tmp/'+codes[n]+'-guide.png')
  saved=frames()
  p.click('#change')
  assert frames()==saved
  drag(1,540,200)
  assert frames()[1]!=saved[1] and frames()[2]==saved[2]
  p.keyboard.press('Escape');p.mouse.up()
  assert p.is_hidden('article') and frames()==saved
  print(codes[n],frames(),'passed')
  p.close()
