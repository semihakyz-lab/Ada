const segments=['abcdef','bc','abdeg','abcdg','bcfg','acdfg','acdefg','abc','abcdefg','abcdfg']
function lcd(n){
 if(n===':')return '<svg class="colon" viewBox="0 0 10 80" fill="currentColor"><circle cx="5" cy="25" r="4"/><circle cx="5" cy="55" r="4"/></svg>'
 return '<svg viewBox="0 0 48 82" fill="currentColor">'+['6,0','48,4','48,42','6,74','8,42','8,4','6,37'].map((xy,i)=>'<path opacity="'+(segments[+n].includes('abcdefg'[i])?1:.06)+'" transform="translate('+xy+') rotate('+([0,3,6].includes(i)?0:90)+')" d="M0 4L4 0H32L36 4L32 8H4Z"/>').join('')+'</svg>'
}
for(let i=0;i<=60;i++){
 $('scale').append(document.createElement('i'))
 const t=document.createElement('i');t.style.transform='rotate('+(i*4.5-135)+'deg) translateY(-89px)';if(i%5===0)t.className='major';$('ticks').append(t)
}
const knob=$('knob')
let origin=null
function editMinutes(){
 $('focus').classList.toggle('adjusting')
 alignTime()
}
function adjust(n){
 n=Math.max(1,Math.min(60,n))
 if(minutes===n)return
 const running=!!end
 minutes=n;left=minutes*60
 if(running){end=Date.now()+left*1000;lease()}
 $('hours').value=Math.floor(n/60);$('mins').value=n%60
 all('#presets button').forEach((b,i)=>b.classList.toggle('active',[5,15,25,45,60][i]===n))
 tick()
}
knob.onpointerdown=e=>{
 if(e.button!==0)return
 const rect=knob.getBoundingClientRect()
 const x=rect.left+rect.width/2,y=rect.top+rect.height/2
 origin={x,y,startX:e.clientX,startY:e.clientY,value:Math.min(minutes,60),
         turning:Math.hypot(e.clientX-x,e.clientY-y)>30,angle:Math.atan2(e.clientY-y,e.clientX-x)}
 knob.setPointerCapture(e.pointerId)
}
knob.onpointermove=e=>{
 if(!origin)return
 if(!origin.turning)return adjust(origin.value+Math.round((e.clientX-origin.startX+origin.startY-e.clientY)/3))
 const dx=e.clientX-origin.x,dy=e.clientY-origin.y
 if(Math.hypot(dx,dy)<12)return
 const angle=Math.atan2(dy,dx),delta=angle-origin.angle
 origin.angle=angle
 origin.value=Math.max(1,Math.min(60,origin.value+Math.atan2(Math.sin(delta),Math.cos(delta))*40/Math.PI))
 adjust(Math.round(origin.value))
}
knob.onlostpointercapture=()=>origin=null
knob.onwheel=e=>{
 e.preventDefault();e.stopPropagation()
 adjust(minutes-Math.sign(e.deltaY))
}
knob.onkeydown=e=>{
 const actions={ArrowLeft:minutes-1,ArrowDown:minutes-1,ArrowRight:minutes+1,ArrowUp:minutes+1,Home:1,End:60}
 if(e.key in actions){e.preventDefault();adjust(actions[e.key])}
}
function paintDial(t){
 if(!state.open||tab!=='focus'||document.body.dataset.finish==='Pitch Black')return
 if($('digits').dataset.time!==t){
  $('digits').dataset.time=t
  $('digits').innerHTML=[...t].map(lcd).join('')
  $('digits').classList.toggle('long',t.length>5)
  $('digits').setAttribute('aria-label',t)
  Array.from($('scale').children).forEach((el,i)=>el.classList.toggle('hot',i<=left/60&&left>0))
 }
 knob.style.setProperty('--angle',(-135+270*Math.min(minutes,60)/60)+'deg')
 knob.setAttribute('aria-valuenow',Math.min(60,minutes))
 $('manual').textContent=minutes+' dk'
 $('stamp').textContent=new Date().toLocaleDateString(document.documentElement.lang,{day:'numeric',month:'short'})
}
