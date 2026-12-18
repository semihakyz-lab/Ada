// Only Ada events are surfaced. Never send clipboard payloads to the closed view.
const activity=(()=>{
 let timer,closing,active=null,waiting=[],retry
 const root=$('island')
 function dismiss(){
  clearTimeout(timer);clearTimeout(closing)
  if(!active)return
  active=null
  root.classList.remove('pulse','shortPulse','returnPulse')
  $('pulseCard').hidden=true
  if(bridge)send('pulse',0)
  if(waiting.length)retry=setTimeout(runNext,160)
 }
 function finish(){
  if(reduced.matches){dismiss();return}
  root.classList.add('returnPulse')
  if(bridge)send('notchMotion',true)
  closing=setTimeout(dismiss,220)
 }
 function runNext(){
  clearTimeout(retry)
  if(active||!waiting.length)return
  if(state.open){waiting=[];return}
  if(root.matches('.listening,.media,.dropping')){
   retry=setTimeout(runNext,350);return
  }
  const item=waiting.shift()
  if(Date.now()-item.created>12000){runNext();return}
  active=item
  const short=item.type==='copy'
  root.classList.remove('magnetic')
  root.classList.toggle('shortPulse',short)
  root.classList.add('pulse')
  $('pulseCard').hidden=false
  $('pulseIcon').innerHTML=icon(item.symbol)||icon('check')
  $('pulseCard').dataset.kind=item.type
  $('pulseName').textContent=item.name
  $('pulseDetail').textContent=item.detail
  $('pulseEnd').textContent=short?String(state.count||'✓'):'✓'
  if(bridge)send('pulse',short?284:344)
  timer=setTimeout(finish,short?1800:3200)
 }
 function enqueue(type,name,detail,symbol){
  if(state.open)return
  const item={type,name,detail,symbol,created:Date.now()}
  if(active?.type===type&&!root.classList.contains('returnPulse')){
   active=item;animateText($('pulseName'),name);animateText($('pulseDetail'),detail)
   $('pulseIcon').innerHTML=icon(symbol)||icon('check')
   if(type==='copy')animateText($('pulseEnd'),String(state.count||'✓'))
   clearTimeout(timer);timer=setTimeout(finish,type==='copy'?1800:3200);return
  }
  waiting=waiting.filter(x=>x.type!==type)
  waiting.push(item);runNext()
 }
 $('pulseCard').onclick=()=>{dismiss();send('toggle')}
 return {dismiss,enqueue,clear:()=>{waiting=[];clearTimeout(retry);dismiss()}}
})()
function savedPulse(kind){
 if(state.paused||state.locked)return
 const [symbol,title]=types[kind]||types.text
 activity.enqueue('copy',title+' kopyalandı','Pano geçmişine eklendi',symbol)
}
function mediaDisc(row){
 const seed=Array.from(row.title||'').reduce((n,c)=>(n*31+c.charCodeAt(0))%360,0)
 $('player').style.setProperty('--label','hsl('+seed+',74%,67%)')
 $('player').classList.toggle('playing',!!row.playing)
 $('art').title=row.seek||row.system?'Video':'Plak ve kaset arasında geç'
 if(!chosen||chosen.title!==row.title||chosen.id!==row.id||chosen.artist!==row.artist){
  $('art').style.removeProperty('--cover')
  $('art').classList.remove('withCover')
  $('waveform').replaceChildren()
  for(let i=0;i<76;i++){
   const bar=document.createElement('i')
   bar.style.setProperty("--fill","calc(var(--progress,0%) * 76 - "+(i*100)+"%)")
   bar.style.height=(3+Math.round(14*Math.abs(Math.sin(seed+0.24*i)*Math.cos(3.41*i+seed/24))))+'px'
   $('waveform').append(bar)
  }
 }
 if(/^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/.test(row.cover||'')){
  $('art').style.setProperty('--cover','url('+row.cover+')');$('art').classList.add('withCover')
 }
}
function applyCover(value){
 if(!chosen||chosen.id!=='com.apple.Music'||value.key!==chosen.title+' '+chosen.artist||!/^[-+/=a-zA-Z0-9]+$/.test(value.image))return
 $('art').style.setProperty('--cover','url(data:image/png;base64,'+value.image+')')
 $('art').classList.add('withCover')
}
