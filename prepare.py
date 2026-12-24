from pathlib import Path
import json
s=Path('ui.html').read_text().replace('ICONS_HERE',Path('icons.json').read_text())
s=s.replace('MOTION_CSS',Path('motion.css').read_text()).replace('AUDIO_JS',Path('audio.js').read_text())
s=s.replace('MEDIA_CSS',Path('media.css').read_text()).replace('MEDIA_JS',Path('media.js').read_text())
for ext in ['html','css','js']:s=s.replace('MODULES_'+ext.upper(),Path('modules.'+ext).read_text())
for ext in ['html','css','js']:s=s.replace('QUICK_'+ext.upper(),Path('quick.'+ext).read_text())
s=s.replace('GLASS_CSS',Path('glass.css').read_text())
s=s.replace('WEATHER_JS',Path('weather.js').read_text())
s=s.replace('</style>',Path('weather.css').read_text()+Path('airdrop.css').read_text()+'</style>',1)
s=s.replace('PULSE_JS',Path('pulse.js').read_text())
metal=Path('metal.css').read_text()+Path('pulse.css').read_text()
s=s.replace('</style>',metal+'</style>',1)
s=s.replace('DIAL_JS',Path('Dial.js').read_text()).replace('</style>',Path('Takt.css').read_text()+'</style>',1)
Path('Ada.html').write_text(s.replace('DEMO_HERE',''))
Path('../Ada-Onizleme.html').write_text(s.replace('DEMO_HERE',Path('demo.js').read_text()))
Path('Wheel.html').write_text(Path('wheel.template').read_text().replace('</style>',metal+'</style>',1).replace('ICONS_HERE',Path('icons.json').read_text()))

from localize import generate
generate()
