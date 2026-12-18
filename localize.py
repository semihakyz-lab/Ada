"""Compile static UI strings only. Runtime data never enters the compiler."""
import html
import json
import plistlib
import re
from pathlib import Path

CODES = ('tr','en','zh-Hans','ja','es','fr','de','ko')

def compile_page(source, code, words):
    def tr(value):
        key=value.strip()
        return value.replace(key, words[key]) if key in words else value
    head,js=source.split('<script>',1)
    head=head.replace('lang="tr"',f'lang="{code}"')
    head=re.sub(r'(?<=>)[^<>]+(?=<)',lambda m:html.escape(tr(m[0]),quote=False) if m[0].strip() in words else m[0],head)
    head=re.sub(r'((?:aria-label|title|placeholder)=")([^"]*)"',lambda m:m[1]+html.escape(tr(m[2]))+'"',head)
    # Labels may be translated, but material IDs and weather IDs are persisted in Turkish.
    head=head.replace("mod('styleMode',this.textContent)","mod('styleMode',this.dataset.metal||this.dataset.key||this.textContent)")
    head=head.replace("onclick=\"mod('styleMode',this.dataset.metal||this.dataset.key||this.textContent)\">"+words['Otomatik'], "data-key=\"Otomatik\" onclick=\"mod('styleMode',this.dataset.metal||this.dataset.key||this.textContent)\">"+words['Otomatik'])
    head=head.replace('</style>', '''
    html[lang] body{font-family:-apple-system,BlinkMacSystemFont,"Noto Sans CJK SC",sans-serif}
    html[lang=ja] body{font-family:-apple-system,"Noto Sans CJK JP",sans-serif}
    html[lang=ko] body{font-family:-apple-system,"Noto Sans CJK KR",sans-serif}
    html:not([lang=tr]) #hub #fast button{font-size:11px;white-space:normal;line-height:1.1;overflow-wrap:anywhere}
    html:not([lang=tr]) nav button{font-size:11px;padding-inline:7px}
    html:not([lang=tr]) #settings .row{height:auto;min-height:55px;gap:6px}
    html:not([lang=tr]) #settings button{font-size:11px;padding:7px;white-space:normal}
    html:not([lang=tr]) #toolbox button{overflow-wrap:anywhere;font-size:12px}
    html:not([lang=tr]) .slot .label{white-space:normal;font-size:11px;line-height:1.1}
    </style>''',1)
    def literal(match):
        old=match[2]
        if old.strip() not in words:return match[0]
        # Escape as a JavaScript literal even for quotes in French etc.
        return json.dumps(tr(old),ensure_ascii=False).replace('<','\\u003c')
    js=re.sub(r"""(['"])([^'"\n\\]*)\1""",literal,js)
    js=js.replace("'tr-TR'",repr(code)).replace("toLocaleLowerCase('tr')",f"toLocaleLowerCase('{code}')")
    for key in ('Pil','Sağ','Sol','Kutu'):
        js=js.replace('cells.'+key,'cells['+json.dumps(words[key])+']')
    js=js.replace('button(list,name,()=>mod(\'skyPick\',name))',"button(list,skyLabel(name),()=>mod('skyPick',name))")
    js=js.replace('b.textContent===v.skyPick','b.textContent===skyLabel(v.skyPick)')
    js=re.sub(r'b.textContent===\(value.mode\|\|[^)]*\)',"(b.dataset.metal||b.dataset.key||b.textContent)===(value.mode||'Otomatik')",js)
    sky={k:words[k] for k in 'Güncel hava|Güneş|Yıldızlı gece|Parçalı bulut|Bulut|Sis|Rüzgâr|Çisenti|Yağmur|Kar|Donan yağmur|Dolu|Fırtına|Buz ve kırağı|Sonbahar'.split('|')}
    js='const skyLabels='+json.dumps(sky)+',skyLabel=k=>skyLabels[k]||k;\n'+js
    js=js.replace("+' kopya'","+'…'").replace(' dk</button>', ' '+words['dk']+'</button>')
    js=js.replace(' km/sa', ' km/h' if code!='tr' else ' km/sa')
    js=js.replace("Seviye ayarı aygıttan yapılır.",html.escape(words["Seviye ayarı aygıttan yapılır."]))
    js=js.replace("fmt(d.getHours())+':'+fmt(d.getMinutes())","d.toLocaleTimeString(document.documentElement.lang,{hour:'2-digit',minute:'2-digit',hourCycle:'h23'})")
    js=js.replace("'Sabitlemeyi kaldır'",json.dumps(words['Sabitlemeyi kaldır'])).replace("'Sabitle'",json.dumps(words['Sabitle']))
    tones={k:words[k] for k in ('Nane','Buz','Lavanta','Gül','Bal','İnci')}
    js=js.replace("b.title=name;b.style.backgroundColor", "b.title=("+json.dumps(tones)+")[name];b.style.backgroundColor")
    return head+'<script>' +js

def generate():
    catalog=json.loads(Path('Languages.json').read_text())
    info=plistlib.loads(Path('Info.plist').read_bytes())
    for key,row in catalog.items():
        assert len(row)==7 and all(x.strip() for x in row), key
    for i,code in enumerate(CODES):
        root=Path('Localized',code+'.lproj')
        root.mkdir(parents=True,exist_ok=True)
        words={k:v[i-1] if i else k for k,v in catalog.items()}
        privacy={k:words[v] for k,v in info.items() if k.endswith('UsageDescription')}
        for table,entries in [('Localizable',words),('InfoPlist',privacy)]:
            (root/(table+'.strings')).write_bytes(plistlib.dumps(entries,fmt=plistlib.FMT_BINARY))
        for name in ('Ada.html','Wheel.html'):
            (root/name).write_text(compile_page(Path(name).read_text(),code,words))

if __name__=='__main__':generate()
