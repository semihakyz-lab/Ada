const reduced=matchMedia('(prefers-reduced-motion: reduce)')
let headphones={},arrivalTimer,closeTimer,openAudio=false
function animateText(el,value){
 if(el.textContent===value)return
 el.textContent=value
 if(!reduced.matches)el.animate([{opacity:.4,transform:'translateY(-3px)'},{opacity:1,transform:'none'}],{duration:210})
}
function batteryRows(levels){
 let cells={}
 for(let [key,value] of Object.entries(levels)){
  let field=key.toLowerCase().replace(/[^a-z]/g,'')
  if(!field.includes('battery')||!/^(?:100|[0-9]{1,2})\s*%?$/.test(String(value).trim()))continue
  let name=field.includes('left')?'Sol':field.includes('right')?'Sağ':field.includes('case')?'Kutu':/battery(level)?(main|single|aggregate|combined|headphones|percent|percentage)?$/.test(field)?'Pil':''
  if(name)cells[name]=parseInt(value,10)
 }
 let keys=cells.Pil!=null && cells.Sol==null && cells.Sağ==null?['Pil',...(cells.Kutu!=null?['Kutu']:[])]:['Sol','Sağ','Kutu']
 return keys.map(k=>[k,cells[k]])
}
let nearbyTimer,nearUntil=0,lastMeters=''
function nearbyBattery(value){
 if(!headphones.nearby||!Number.isInteger(value)||value<0||value>100)return
 nearUntil=Date.now()+8500
 $('nearValue').textContent='≈ %'+value
 $('arrival').classList.add('caseOnly')
 $('caseStatus').textContent='Yakındaki kutu  ·  yaklaşık %'+value
 clearTimeout(nearbyTimer)
 nearbyTimer=setTimeout(()=>{nearUntil=0;renderAudioAccess()},8550)
 if(!state.open||tab!=='sound')showArrival()
}
function renderAudioAccess(){
 $('caseWatch').hidden=!!state.store||!state.audioAllowed
 $('caseWatch').setAttribute('aria-pressed',String(!!headphones.nearby))
 $('caseWatch').textContent=headphones.nearby?'Kutu takibi açık':'Yakındaki kutuyu izle'
 if(!headphones.nearby||Date.now()>=nearUntil)$('caseStatus').textContent=!headphones.nearby?'':headphones.offline?'Bluetooth kapalı veya erişim yok':'Yakındaki kutular dinleniyor · Yaklaşık değer'

 if(!bridge)return
 const disabled=state.audioAllowed===false && !headphones.name
 $('refresh').lastChild.textContent=disabled?'Bluetooth’u aç':'Yenile'
 if(disabled)$('airHint').textContent='Bağlantı ve pil takibini başlatmak için Bluetooth’u aç.'
 else if(!headphones.name)$('airHint').textContent='Kulaklığını bağla. Bağlıysa macOS Gizlilik ve Güvenlik → Bluetooth iznini kontrol et.'
}
function audioUpdate(info){
 headphones=info
 if(info.name)sculpt(info.name)
 const has=!!info.name,rows=batteryRows(info.levels||{}),valid=rows.some(([,v])=>v!=null)
 $('go-sound')?.classList.toggle('connected',has)
 $('miniPods').hidden=!has
 $('deviceName').textContent=info.name||'Kulaklık bağlı değil'
 $('arrivalName').textContent=info.name||''
 $('airHint').textContent=!has?'Kulaklığını bağla ve Ada’ya Bluetooth erişimi ver.':info.loading&&!valid?'Pil bilgisi okunuyor…':info.stale?'Son okunan değerler · Yenilemek için kutunun kapağını aç.':!valid?'macOS pil bilgisi paylaşmadı. Kutu kapağını açıp Yenile’ye bas.':rows.some(([,v])=>v==null)?'Çizgi görünen değerler için macOS bilgi paylaşmadı.':'Bağlı · Pil durumu'
 $('refresh').classList.toggle('busy',!!info.loading)
 const signature=JSON.stringify([rows,!!info.loading&&!valid])
 if(signature!==lastMeters){
 lastMeters=signature
 $('miniLevels').replaceChildren();$('meters').replaceChildren()
 if(!valid)$('miniLevels').textContent=info.loading?'Pil okunuyor…':'Pil bilgisi yok'
 for(let [label,v] of rows){
  let color=v==null?'transparent':v<=15?'#ff817f':v<=30?'#ffc46a':'#73f1c3',pct=v==null?'—':'%'+v
  if(valid)$('miniLevels').insertAdjacentHTML('beforeend','<span class="cell">'+label+' <b>'+pct+'</b><i><em style="--ink:'+color+';width:'+(v??0)+'%"></em></i></span>')
  $('meters').insertAdjacentHTML('beforeend','<div class="meter"><div class="ring"><svg viewBox="0 0 100 100" fill="none" stroke-width="6"><circle cx="50" cy="50" r="44" stroke="#ffffff10"/><circle cx="50" cy="50" r="44" pathLength="100" stroke="'+color+'" stroke-linecap="round" stroke-dasharray="100" stroke-dashoffset="'+(100-(v??0))+'"/></svg>'+pct+'</div>'+label+'</div>')
 }
 }
 renderAudioAccess();renderPeek()
 if($('arrival').classList.contains('caseOnly')&&info.nearby&&Date.now()<nearUntil)return
 $('arrival').classList.remove('caseOnly')
 if(!has){dismissAudio();return}
 if(info.connected)showArrival()
}
function showArrival(){
  activity.dismiss()
  closeMedia(true)
  clearTimeout(closeTimer);clearTimeout(arrivalTimer)
  if(!state.open && bridge)send('wide',true)
  $('island').classList.remove('leaving')
  $('island').classList.add('listening')
  arrivalTimer=setTimeout(dismissAudio,8500)
}
function dismissAudio(){
 clearTimeout(arrivalTimer);clearTimeout(closeTimer)
 const root=$('island')
 if(!root.classList.contains('listening'))return
 function finish(){
  root.classList.remove('listening','leaving')
  if(!state.open && bridge)send('wide',false)
 }
 if(state.open||reduced.matches){finish();return}
 root.classList.add('leaving')
 closeTimer=setTimeout(finish,270)
}
function stopArrival(){
 clearTimeout(arrivalTimer);clearTimeout(closeTimer)
 $('island').classList.remove('listening','leaving')
}
function inspectAudio(){
 stopArrival()
 if(state.open)select('sound')
 else{openAudio=true;send('toggle')}
}
function fold(){
 if(!state.open || reduced.matches){send('toggle');return}
 $('island').classList.add('folding')
 setTimeout(()=>{if(state.open)send('toggle');$('island').classList.remove('folding')},425)
}

function sculpt(name){
 const style=/homepod/i.test(name)?'pod':/beats/i.test(name)?'beats':/max/i.test(name)?'max':/pro/i.test(name)?'pro':'classic'
 const box=$('deviceSculpt')
 if(box.dataset.style===style)return
 box.dataset.style=style
 const dark=style==='beats'||style==='pod'
 const buds=[-1,1].map(side=>'<g transform="translate('+(50+side*16)+' 33) rotate('+side*14+')"><rect x="-4" width="9" height="'+(style==='pro'?17:26)+'" rx="4"/><ellipse rx="12" ry="10"/><ellipse cx="'+side*4+'" cy="-2" rx="4" ry="2.6" fill="#252631"/>'+(style==='pro'?'<ellipse cx="'+-side*11+'" rx="5" ry="6"/>':'')+'</g>').join('')
 const shape=style==='pod'?'<rect x="16" y="13" width="68" height="70" rx="27"/><rect x="17" y="21" width="66" height="61" rx="24" fill="url(#meshID)"/><ellipse cx="50" cy="18" rx="25" ry="9" fill="#20222d"/><ellipse cx="50" cy="17" rx="14" ry="5" fill="#80f7ff" opacity=".72"/>':
 ['max','beats'].includes(style)?'<path d="M17 51V39C17 -1 83 -1 83 39V52" stroke="url(#glossID)" stroke-width="9" fill="none"/>'+[-1,1].map(side=>'<g transform="translate('+(50+side*29)+' 57) rotate('+side*-10+')"><rect x="-16" y="-23" width="32" height="47" rx="14"/><ellipse rx="9" ry="17" fill="#151724" opacity=".28"/>'+(dark?'<text x="-6" y="6" fill="#ff664f" font-size="20" font-weight="700">b</text>':'')+'</g>').join(''):
 '<g class="lid"><rect x="12" y="5" width="76" height="31" rx="15"/><ellipse cx="50" cy="29" rx="34" ry="7" fill="#a6acb9"/></g>'+buds+'<path d="M11 46 Q50 53 89 46 V61 Q89 84 67 84 H33 Q11 84 11 61 Z"/><path d="M15 48 Q50 54 85 48" fill="none" stroke="#fff" stroke-width="2"/><circle cx="50" cy="62" r="2.4" fill="#32ba77"/>'
 const svg='<svg class="model" viewBox="0 0 100 90" fill="url(#glossID)"><defs><linearGradient id="glossID" x2=".95" y2=".24">'+(dark?'<stop stop-color="#222331"/><stop offset=".36" stop-color="#686a7d"/><stop offset="1" stop-color="#14151d"/>':'<stop stop-color="#9398a6"/><stop offset=".22" stop-color="#f0f2fa"/><stop offset=".5" stop-color="#ffffff"/><stop offset=".87" stop-color="#d9dbe3"/><stop offset="1" stop-color="#828a99"/>')+'</linearGradient><pattern id="meshID" width="4" height="4" patternUnits="userSpaceOnUse"><circle cx="2" cy="2" r="1" fill="#14141a"/></pattern></defs>'+shape+'</svg>'
 box.innerHTML=svg.replaceAll('ID','Big')
 document.querySelector('#arrival .badge').innerHTML=svg.replaceAll('ID','Mini')
}
