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
 const has=!!info.name,rows=batteryRows(info.levels||{}),valid=rows.some(([,v])=>v!=null)
 $('go-sound').classList.toggle('connected',has)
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
 setTimeout(()=>{if(state.open)send('toggle');$('island').classList.remove('folding')},185)
}
