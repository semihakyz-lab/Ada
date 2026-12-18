const modules=[
 ['shelf','folder-open','Dosya rafı','Paylaş ve sakla','#fec276'],
 ['mirror','camera','Ayna','Canlı önizleme','#87e5cc'],
 ['agenda','calendar-clock','Takvim','Sıradaki toplantı','#f69bae'],
 ['capture','scan','Ekran görüntüsü','Çizim ve metin','#88c6ff'],
 ['actions','zap','Otomasyonlar','Apple Kısayolları','#c7a9ff'],
 ['devices','volume-2','Ses ve mikrofon','Aygıtları değiştir','#ffad8d'],
 ['themes','palette','Görünüm','Renk ve şekil','#a3baff'],
 ['sound','earbuds','Kulaklık','Pil durumu','#90dfa5']
]
const tones={Nane:'115,241,195',Buz:'118,203,255',Lavanta:'196,165,255',Gül:'255,151,185',Bal:'255,201,104',İnci:'243,244,252'}
const forms={auto:['Otomatik','22px'],pill:['Hap','22px'],notch:['Çentik','0 0 17px 17px'],drop:['Damla','22px 5px 22px 22px'],soft:['Köşe','10px']}
let airTimeout,stylePrefs={color:'Nane',shape:'auto',glow:true,pull:true},meeting={},pinned=[],available=[],shelf=[]
const mod=(name,value=null)=>bridge?send('module',{name,value}):simulate(name,value)
function button(node,title,fn,symbol){
 const b=document.createElement('button');b.onclick=fn;b.title=title
 if(symbol)b.innerHTML=icon(symbol)
 if(title){const t=document.createElement('span');t.textContent=title;b.append(t)}
 node.append(b);return b
}
function buildModules(){
 modules.filter(m=>!['sound','themes'].includes(m[0])).forEach(([key,symbol,label,sub,tone],i)=>{
  const b=button($('toolbox'),'',()=>select(key),symbol)
  b.title=sub; b.style.setProperty('--paint',tone);b.style.setProperty('--bg',tone+'1c');b.style.animationDelay=i*24+'ms'
  b.insertAdjacentHTML('beforeend','<b>'+label+'</b><small>'+sub+'</small>');b.id='go-'+key
 })
 all('.heading').forEach(el=>{const back=button(el,'',()=>select('hub'),'chevron-left');back.title='Araçlara dön';el.prepend(back)})
 renderStyle();renderQuick();renderCalendar()
}
function setStyle(k,v){stylePrefs[k]=v;renderStyle();mod('style',stylePrefs)}
function renderStyle(){
 const {shape,color,glow,pull}=stylePrefs
 document.body.style.setProperty('--tint',tones[color]||tones.Nane)
 document.body.style.setProperty('--form',(forms[shape]||forms.auto)[1])
 $('island').classList.toggle('glow',glow);$('island').classList.toggle('docked',shape==='notch')
 $('island').classList.remove('magnetic')
 $('colors').replaceChildren();$('shapes').replaceChildren()
 for(const [name,rgb] of Object.entries(tones)){
  const b=button($('colors'),'',()=>setStyle('color',name))
  b.title=name;b.style.backgroundColor='rgb('+rgb+')';b.classList.toggle('active',color===name)
 }
 for(const [name,[label]] of Object.entries(forms)){
  const b=button($('shapes'),label,()=>setStyle('shape',name))
  b.classList.toggle('active',shape===name)
 }
 for(const [id,on] of [['shine',glow],['pull',pull]]){
  $(id).textContent=on?'Açık':'Kapalı';$(id).classList.toggle('active',on)
 }
}
function renderQuick(){
 const node=$('launchers')
 node.replaceChildren()
 for(const name of pinned)button(node,name,()=>mod('run',name),'zap')
 node.hidden=!pinned.length
 $('shortcutList').replaceChildren()
 for(const name of new Set([...pinned,...available])){
  const r=document.createElement('div');r.className='row shortcutRow'
  const t=document.createElement('span');t.textContent=name;t.className='fileName';r.append(t)
  const yes=pinned.includes(name)
  const b=button(r,yes?'Kaldır':'Ekle',()=>mod('pinShortcut',name),yes?'minus':'plus')
  b.classList.toggle('active',yes);$('shortcutList').append(r)
 }
 if(!available.length&&!pinned.length)$('shortcutList').textContent='Kısayol bulunamadı. Kısayollar uygulamasında oluşturup yenile.'
}
function sendRects(){
 if(!bridge||!state.open)return
 const rects=[]
 for(const el of all('[data-index]')){
  const r=el.getBoundingClientRect(),clip=$('files').getBoundingClientRect()
  if(!r.width)continue
  let y=r.top,bottom=r.bottom
  if(el.id!=='dragShot'){y=Math.max(y,clip.top);bottom=Math.min(bottom,clip.bottom)}
  if(bottom>y)rects.push({index:+el.dataset.index,x:r.x,y,w:r.width,h:bottom-y})
 }
 mod('handles',rects)
}
function renderShelf(){
 $('sendShelf').hidden=shelf.length<2
 $('sendShelf').disabled=$('airStatus').textContent==='Alıcı seç'
 $('files').replaceChildren()
 shelf.forEach((label,i)=>{
  const r=document.createElement('div');r.className='row'
  let f=button(r,label,()=>{},'grip');f.className='fileName';f.dataset.index=i
  button(r,'AirDrop',()=>mod('airdrop',i),'radio')
  button(r,'',()=>mod('unshelf',i),'x').title='Raftan kaldır'
  $('files').append(r)
 })
 sendRects()
}
$('files').onscroll=sendRects
function renderCalendar(){
 const {on,denied,title,host,at}=meeting
 $('connect').textContent=on?'Bağlantıyı kes':'Takvimi bağla'
 $('eventTitle').textContent=denied?'Takvim izni gerekli':!on?'Takvim bağlı değil':at?title||'Toplantı':'Yaklaşan toplantı yok'
 $('eventInfo').textContent=denied?'Sistem Ayarları › Gizlilik ve Güvenlik › Takvimler':!on?'Zoom, Meet ve Teams bağlantıları için takvimini bağla.':at?new Date(at).toLocaleString('tr-TR',{weekday:'long',hour:'2-digit',minute:'2-digit'})+' · '+host:'Önümüzdeki 24 saat içinde bağlantılı etkinlik bulunamadı.'
 $('join').hidden=!at
 countdown()
}
function countdown(){
 const t=Math.ceil(((meeting.at||0)-Date.now())/1000)
 const active=t>0&&t<=300
 $('meetingPill').hidden=!active;$('island').classList.toggle('soon',active)
 if(active){
  $('meetingTime').textContent=Math.floor(t/60)+':'+String(t%60).padStart(2,'0')
  $('meetingPill').title='Toplantıya katıl · '+meeting.host
 }
}

function renderDevices(groups){
 $('mixers').replaceChildren()
 groups.forEach(({options,selected,level},input)=>{
  const node=document.createElement('div');node.className='mixer'
  node.innerHTML='<strong>'+(input?'Mikrofon':'Ses çıkışı')+'</strong><div class="deviceList"></div>'
  for(const item of options){
   let b=button(node.lastChild,item.label,()=>mod('device',{input,id:item.id}),item.id===selected?'check':input?'mic':'volume-2')
   b.classList.toggle('active',item.id===selected)
  }
  if(level>=0){
   let label=document.createElement('small'),slider=document.createElement('input')
   slider.type='range';slider.min=0;slider.max=100;slider.value=Math.round(level*100)
   const update=()=>label.textContent=(input?'Giriş':'Ses')+' · %'+slider.value;update()
   slider.oninput=()=>{update();mod('device',{input,level:slider.value/100})}
   node.append(label,slider)
  }else node.insertAdjacentHTML('beforeend','<small>Seviye ayarı aygıttan yapılır.</small>')
  $('mixers').append(node)
 })
}
const canvas=$('canvas'),ctx=canvas.getContext('2d')
let baseImage,paths=[],activePath,pen='#ff506a'
for(const color of [pen,'#58f6bf','#ffdc47','#ffffff','#16161a']){
 const b=button($('pens'),'',()=>{pen=color;all('#pens button').forEach(x=>x.classList.toggle('active',x===b))})
 b.style.backgroundColor=color;b.classList.toggle('active',pen===color);b.title=color
}
function ink(){
 if(!baseImage)return
 ctx.clearRect(0,0,canvas.width,canvas.height);ctx.drawImage(baseImage,0,0)
 ctx.lineJoin=ctx.lineCap='round'
 for(const p of paths){
  ctx.lineWidth=p.width;ctx.strokeStyle=p.color;ctx.beginPath();ctx.moveTo(...p.points[0])
  for(const point of p.points)ctx.lineTo(...point)
  ctx.stroke()
 }
}
function saveInk(){if(baseImage)mod('draw',canvas.toDataURL().split(',')[1])}
function undoInk(){paths.pop();ink();saveInk()}
function point(e){let r=canvas.getBoundingClientRect();return [(e.clientX-r.left)*canvas.width/r.width,(e.clientY-r.top)*canvas.height/r.height]}
canvas.onpointerdown=e=>{
 canvas.setPointerCapture(e.pointerId)
 activePath={color:pen,width:3*canvas.width/canvas.getBoundingClientRect().width,points:[point(e)]};paths.push(activePath)
}
canvas.onpointermove=e=>{if(activePath){activePath.points.push(point(e));ink()}}
canvas.onpointercancel=canvas.onpointerup=()=>{if(activePath){activePath=null;saveInk()}}
function loadImage(data){
 const img=new Image()
 img.onload=()=>{
  baseImage=img;paths=[];canvas.width=img.width;canvas.height=img.height;canvas.hidden=false
  $('paper').firstElementChild.hidden=true;$('shotActions').hidden=false;ink();sendRects()
 }
 img.src='data:image/png;base64,'+data
}
function moduleEvent(type,value){
 switch(type){
 case 'cover':applyCover(value);break
 case 'savedKind':savedPulse(value);break
 case 'lrc':loadLyrics(value);break
 case 'lyricTime':syncVerse(value);break
 case 'assistantReply':
  if(state.open){$('reply').textContent=value.text;$('copyReply').hidden=false;$('askSend').disabled=false}
  break
 case 'near':{
  const root=$('island')
  if(!value.length){root.classList.remove('magnetic');break}
  if(stylePrefs.pull&&!reduced.matches&&!root.matches('.hardware,.docked')&&!state.open){
   root.style.setProperty('--mx',Math.min(2,Math.max(-2,value[0]/51))+'px')
   root.style.setProperty('--my',Math.min(.75,Math.max(-.75,value[1]/26))+'px')
   root.classList.add('magnetic')
  }
  break
 }
 case 'context':if(state.open&&tab==='hub')select(value);break
 case 'extras':updateExtras(value);break
 case 'hint':if(!state.open&&value)activity.enqueue('notice','Ada',value,'layers');notify(value);break
 case 'prefs':Object.assign(stylePrefs,value.theme);pinned=value.quick;renderStyle();renderQuick();$('shoot').title=value.shotKey||'Alan seç';break
 case 'shotKey':$('shoot').title=value||'Alan seç';break
 case 'notch':$('island').classList.toggle('hardware',value);break
 case 'shelf':shelf=value;renderShelf();break
 case 'drop':{
  const layer=$('dropTargets')
  layer.hidden=!value
  layer.dataset.target=value==='air'?'air':'shelf'
  break
 }
 case 'airStatus':{
  $('airStatus').textContent=value
  $('sendShelf').disabled=value==='Alıcı seç'
  clearTimeout(airTimeout)
  if(value!=='Alıcı seç')airTimeout=setTimeout(()=>{$('airStatus').textContent=''},4200)
  break
 }
 case 'page':select(value);break
 case 'shortcuts':available=value;renderQuick();break
 case 'quick':pinned=value;renderQuick();break
 case 'agenda':meeting=value;renderCalendar();break
 case 'devices':renderDevices(value);break
 case 'shot':loadImage(value);break
 }
}
function changeModule(name){
 if(bridge&&name!==tab)mod('haptic')
 if(tab==='mirror'&&name!=='mirror')mod('camera',false)
 if(tab==='shelf'&&name!=='shelf')mod('stay',false)
 if(bridge)mod('handles',[])
 if(name==='shelf')mod('stay',true)
 if(name==='mirror')mod('camera',true)
 if(name==='actions')mod('shortcuts')
 if(name==='devices')mod('devices')
 if(name==='shelf'||name==='capture')setTimeout(sendRects,270)
}
let delta=0,lastWheel=0,rest=0
$('desk').addEventListener('wheel',e=>{
 if(e.target.closest('#userScripts'))return
 if(Math.abs(e.deltaX)<Math.abs(e.deltaY)||!e.deltaX||e.ctrlKey)return
 e.preventDefault()
 const now=Date.now()
 if(now-lastWheel>230){delta=0;rest=0}
 lastWheel=now;if(rest)return
 delta+=e.deltaX
 if(Math.abs(delta)<46)return
 let pages=['board','focus','notes','hub','shelf','capture','themes','sound','devices','settings']
 let i=Math.max(0,pages.indexOf(tab));rest=1
 select(pages[(i+Math.sign(delta)+pages.length)%pages.length])
},{passive:false})
$('island').addEventListener('mousemove',e=>{
 const island=$('island')
 if(state.open||!stylePrefs.pull||reduced.matches||island.matches('.hardware,.docked')||island.classList.contains('media')||island.classList.contains('listening'))return
 const r=island.getBoundingClientRect()
 island.style.setProperty('--mx',((e.clientX-r.x)/r.width-.5)*4+'px')
 island.style.setProperty('--my',((e.clientY-r.y)/r.height-.5)*1.4+'px')
 island.classList.add('magnetic')
})
$('island').addEventListener('mouseleave',()=>$('island').classList.remove('magnetic'))
buildModules()
