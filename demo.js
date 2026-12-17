document.body.className='demo'
let samples=[['image','Gün batımı'],['text','Bazen en güzel fikirler yürürken gelir.'],['link','https://developer.apple.com/design'],['file','Sunum.key'],['color','#6457ED'],['text','Toplantı · 14.30\nTasarım ekibi'],['pdf','Katalog.pdf'],['image','Kuzey'],['file','Tatil fotoğrafları'],['link','https://www.figma.com']]
function art(n){
 let c=document.createElement('canvas');c.width=c.height=300;let a=c.getContext('2d'),g=a.createLinearGradient(0,0,0,300)
 g.addColorStop(0,n?'#263494':'#995679');g.addColorStop(.55,n?'#73eedc':'#ffb56d');g.addColorStop(1,'#38377a');a.fillStyle=g;a.fillRect(0,0,300,300)
 a.fillStyle='#fff3cd';a.beginPath();a.arc(n?188:109,113,n?30:48,0,7);a.fill()
 for(let i=0;i<5;i++){
 a.fillStyle=(n?['#53979b','#37718d','#334881','#282d61','#14173b']:['#da7575','#a44a68','#653860','#40234b','#200f30'])[i]
 a.beginPath();a.moveTo(0,300)
 for(let x=0;x<=300;x++)a.lineTo(x,149+i*29+Math.cos(x/61+i*4)*32+Math.sin(x/19+i)*7+Math.sin(x/5)*1.3)
 a.lineTo(300,300);a.fill()}
 return c.toDataURL().split(',')[1]
}
let mock={items:samples.map(([kind,label],id)=>({id,kind,label,image:kind==='image'?art(id):'',time:Date.now()-id*260000,pin:id===0})),open:true,limit:10,note:'',hot:true}
function demo(action,v){
 if(action==='mediaCommand'){demoControl(v);return}
 if(action==='refreshAudio'){audioUpdate({...sampleAudio,loading:true});setTimeout(()=>audioUpdate(sampleAudio),650);return}
 let i=mock.items.find(i=>i.id===v);mock.notice=''
 if(action==='toggle'||action==='quit')mock.open=!mock.open
 if(action==='copy'){mock.notice='Örnek seçim';mock.open=false}
 if(action==='pin')i.pin=!i.pin
 if(action==='remove')mock.items=mock.items.filter(x=>x!==i)
 if(action==='expire')mock.expire=!mock.expire
 if(action==='memoryNote')mock.memoryNote=!mock.memoryNote
 if(action==='save')mock.save=!mock.save
 if(action==='note'){mock.note=v;return}
 if(action==='pause')mock.paused=!mock.paused
 if(action==='clear')mock.items=[]
 if(action==='limit'){mock.limit=v;mock.items=mock.items.sort((a,b)=>Number(b.pin)-Number(a.pin)).slice(0,v)}
 if(action==='bell')mock.notice='Süre doldu'
 receive({...mock,count:mock.items.length})
}
const sampleAudio={name:'AirPods 5',levels:{device_batteryLevelLeft:'92%',device_batteryLevelRight:'87%',device_batteryLevelCase:'64%'}}
const testButton=document.createElement('button')
testButton.id='demoConnect';testButton.textContent='AirPods bağlantısını canlandır · Örnek veriler'
testButton.onclick=()=>{
 if(state.open)send('toggle')
 stopArrival()
 setTimeout(()=>audioUpdate({...sampleAudio,connected:true}),350)
}
document.body.append(testButton)
audioUpdate(sampleAudio)
const samplePlayers=[{id:'music',title:'Kıyıda Bir Akşam',source:'Müzik',artist:'Ada',duration:224,position:84,playing:true},
 {id:'safari',title:'İstanbul’da bir gün',source:'YouTube · Safari',duration:675,position:148,playing:false,seek:true}]
let demoIn,demoOut
function sampleHover(){
 if(state.open||$('island').classList.contains('listening'))return
 showPlayers({rows:samplePlayers})
}
$('island').addEventListener('mouseenter',()=>{
 clearTimeout(demoOut);clearTimeout(demoIn)
 demoIn=setTimeout(sampleHover,230)
})
$('island').addEventListener('mouseleave',()=>{
 clearTimeout(demoIn)
 demoOut=setTimeout(()=>closeMedia(),300)
})
function demoControl(value){
 let item=samplePlayers.find(s=>s.id===value.id),next=value.cmd==='next'
 if(value.cmd==='toggle')item.playing=!item.playing
 else if(item.seek)item.position=Math.min(item.duration,Math.max(0,item.position+(next?10:-10)))
 else{item.title=next?'Gün Doğarken':'Gece Yolculuğu';item.position=0}
 sampleHover()
}
setInterval(()=>samplePlayers.forEach(r=>{if(r.playing)r.position=(r.position+1)%r.duration}),1000)
const demoMedia=document.createElement('button')
demoMedia.id='demoMedia';demoMedia.textContent='Medya denemesi · Küçült ve imleci Ada’ya getir'
demoMedia.onclick=()=>{if(state.open)send('toggle');stopArrival();closeMedia(true)}
document.body.append(demoMedia)
const exampleDevices=[{options:[{id:1,label:'iMac Hoparlörleri'},{id:2,label:'AirPods 5'}],selected:2,level:.64},{options:[{id:3,label:'iMac Mikrofonu'},{id:4,label:'AirPods 5'}],selected:3,level:.73}]
function simulate(name,v){
 switch(name){
 case 'pick':notify('Örnek · '+({HEX:'#6457ED',RGB:'rgb(100, 87, 237)',HSL:'hsl(245, 81%, 64%)',CMYK:'cmyk(58%, 63%, 0%, 7%)',SwiftUI:'Color(red: 0.3922, green: 0.3412, blue: 0.9294)'})[v]);break
 case 'coffee':updateExtras({...extras,awake:!extras.awake});break
 case 'hide':previewHide();break
 case 'weatherSettings':notify('Şehir seçimi · Mac uygulamasında kullanılabilir');break
 case 'airdropAll':case 'airdrop':moduleEvent('airStatus','Önizleme · Gönderim yapılmaz');break
 case 'settings':select('positionDemo');break
 case 'styleMode':updateExtras({...extras,glass:v!=='Pitch Black',mode:v});break
 case 'instantOCR':select('capture');loadImage(art(1));notify('Örnek görüntü · OCR için Mac gerekli');break
 case 'camera':$('cameraHint').textContent='Canlı kamera yalnızca Mac uygulamasında';break
 case 'shortcuts':moduleEvent('shortcuts',['Çalışma modu','WebP’ye çevir','Günün özeti','Dosyaları düzenle','Mola ver']);break
 case 'pinShortcut':if(pinned.includes(v))pinned=pinned.filter(x=>x!==v);else if(pinned.length<4)pinned.push(v);renderQuick();break
 case 'agenda':moduleEvent('agenda',v?{on:true,title:'Tasarım toplantısı',host:'meet.google.com',at:Date.now()+243000}:{});break
 case 'devices':renderDevices(exampleDevices);break
 case 'device':if(v.id){exampleDevices[v.input].selected=v.id;renderDevices(exampleDevices)}else exampleDevices[v.input].level=v.level;break
 case 'unshelf':shelf.splice(v,1);renderShelf();break
 case 'shoot':case 'image':loadImage(art(1));break
 case 'style':movePreview();break
 case 'stay':case 'draw':break
 default:notify('Bu işlem Mac uygulamasında kullanılabilir.')
 }
}
moduleEvent('prefs',{theme:{},quick:['Çalışma modu','WebP’ye çevir'],hot:true})
moduleEvent('shelf',['Proje.pdf','Toplantı notları.txt'])
document.addEventListener('dragover',e=>{e.preventDefault();if(!state.open)send('toggle');if(tab!=='shelf')select('shelf');moduleEvent('drop',e.target.closest('#airTarget')?'air':'shelf')})
document.addEventListener('drop',e=>{e.preventDefault();if(e.target.closest('#airTarget'))moduleEvent('airStatus','Önizleme · Gönderim yapılmaz');moduleEvent('drop',false);shelf.push(...Array.from(e.dataTransfer.files,f=>f.name));renderShelf()})
updateExtras({glass:true,mode:'Otomatik',scripts:[],rates:{}})
$('desk').insertAdjacentHTML('beforeend','<section id="positionDemo" class="page extra" hidden><div class="heading">Tercihler · Konum örneği</div><div id="testPosition"><div></div></div><div class="row"><b>Hizalama</b><div class="flex" id="alignment"></div></div><label class="row">Yatay <input id="axisX" type="range" min="7" max="93" value="50"></label><label class="row">Aşağı <input id="axisY" type="range" min="3" max="141" value="5"></label></section>')
function movePreview(){
 const pill=$('testPosition').firstChild
 const pinned=stylePrefs.shape==='notch'
 document.body.style.paddingTop=pinned?'0':''
 $('axisY').disabled=pinned
 pill.style.borderRadius=pinned?'0 0 8px 8px':''
 pill.style.left=$('axisX').value+'%';pill.style.top=pinned?'0':$('axisY').value+'px'
}
;['Sol','Orta','Sağ'].forEach((label,i)=>button($('alignment'),label,()=>{$('axisX').value=[7,50,93][i];movePreview()}))
$('axisX').oninput=$('axisY').oninput=movePreview;movePreview()
const restore=button(document.body,'Ada’yı göster',()=>previewHide(true))
restore.id='demoRestore';restore.hidden=true
async function previewHide(show=false){
 const root=$('island')
 const frames=reduced.matches?[{opacity:1},{opacity:0}]:[{opacity:1,transform:'scale(1)'},{opacity:0,transform:'translateY(-8px) scale(.25,.1)'}]
 root.style.transformOrigin='50% 0'
 if(show){root.style.visibility='visible';restore.hidden=true}
 const move=root.animate(frames,{duration:reduced.matches?130:show?320:240,direction:show?'reverse':'normal',easing:'ease-in-out'})
 await move.finished
 if(!show){root.style.visibility='hidden';restore.hidden=false}
 root.style.transformOrigin=''
}

// Local, self-contained motion sampler. No native APIs, file access or network.
mock.open=false
testButton.remove();demoMedia.remove()
document.head.insertAdjacentHTML('beforeend',`<style>
body.demo{background:radial-gradient(ellipse at 26% 130%,#ffbd84 5%,transparent 52%),radial-gradient(ellipse at 85% 85%,#e2738e,transparent 63%),linear-gradient(160deg,#161838,#67619f 55%,#e5a988);padding-top:30px}
body.demo #island{z-index:3}
#sampleTray{position:fixed;bottom:8vh;left:50%;transform:translateX(-50%);text-align:center;min-width:570px}
#sampleTray h1{letter-spacing:-1.3px;font-size:28px;margin:0 0 16px;text-shadow:0 1px 16px #25205844}
#sampleTray section{display:flex;gap:6px;padding:6px;border-radius:20px;background:#141426a6;box-shadow:0 12px 32px #16133226}
#sampleTray button{padding:13px;flex:1;white-space:nowrap}
#sampleTray small{display:block;text-shadow:0 1px 6px #1116;margin-top:14px;font-size:13px}
body:has(#island.open) #sampleTray{display:none}
</style>`)
const tray=document.createElement('div');tray.id='sampleTray';document.body.append(tray)
tray.innerHTML='<h1>Ada 3.8</h1><section></section><small>Örnek veriler · Plak ve kaset arasında geçmek için kapağa tıkla.</small>'
const strip=tray.querySelector('section')
function example(action){
 clearTimeout(demoIn);clearTimeout(demoOut);activity.clear();stopArrival();closeMedia(true);loadLyrics({})
 if(state.open)send('toggle')
 action()
}
button(strip,'Medya',()=>example(sampleHover))
button(strip,'Pano',()=>example(()=>savedPulse('image')))
button(strip,'AirPods',()=>example(()=>audioUpdate({...sampleAudio,connected:true})))
button(strip,'Odak',()=>example(()=>activity.enqueue('timer','Odak tamamlandı','Mola zamanı','timer')))
button(strip,'Sözler',()=>example(()=>loadLyrics({song:{...samplePlayers[0],position:0,playing:true},text:'[00:00]Gece usulca iner\n[00:03]Işıklar kıyıda\n[00:06]Bir adım daha\n[00:09]'})))
button(strip,'Menü',()=>example(()=>send('toggle')))
