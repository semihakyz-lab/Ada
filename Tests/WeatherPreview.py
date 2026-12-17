from pathlib import Path
import html
css=Path('weather.css').read_text()
js=Path('weather.js').read_text().split("$('weather').onclick")[0]
page="""<!doctype html><html lang="tr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Ada • Hava durumu</title>
<style>*{box-sizing:border-box}body{margin:0;min-height:100vh;background:radial-gradient(ellipse at top,#243957,transparent 72%),#090e1a;color:white;display:grid;place-content:center;font:15px system-ui}main{width:min(92vw,640px);padding:38px 0}small{color:#8fcef9;font:600 11px system-ui;letter-spacing:3px}h1{font-size:clamp(28px,6vw,42px);letter-spacing:-1.5px;margin:10px 0 32px}section{padding:18px 0;border-top:1px solid #ffffff20}h2{font:500 14px system-ui;color:#c2d5ea;margin:0 0 14px}iframe{border:none;display:block;width:100%;height:90px}footer{font-size:12px;color:#a4b6ce}</style><main><small>ADA　 /　 3.0.1</small><h1>Hava durumu</h1>"""
for name,code,t in [('Bulutlu',3,'8°'),('Yağmur',65,'12°'),('Kar',75,'-3°')]:
 src='<style>'+css+"""body{margin:0;display:grid;place-items:center;height:100vh;font:14px system-ui;color:white}#island{background:black;border-radius:22px;overflow:hidden;transform:scale(2)}#mini{width:198px;height:36px;box-sizing:border-box;align-items:center}button{display:flex;align-items:center;border:0;background:none} @media(max-width:440px){#island{transform:scale(1.42)}}@media(prefers-reduced-motion:reduce){*,*:before,*:after{animation:none!important}}</style><div id="island"><div id="mini"><div id="sky"></div><button id="weather" disabled></button><div id="clock">09:42</div></div></div>
 <script>const $=id=>document.getElementById(id)||document.createElement("div");"""+js+"drawWeather({weatherCode:"+str(code)+",weather:'"+t+"',daylight:true})</script>"
 page+='<section><h2>'+name+'</h2><iframe title="'+name+'" sandbox="allow-scripts" srcdoc="'+html.escape(src,quote=True)+'"></iframe></section>'
Path('../Ada-Hava.html').write_text(page+'<footer>Örnek sıcaklıklar ve saat kullanılıyor. Animasyonlar cihazında çalışır.</footer></main></html>')
