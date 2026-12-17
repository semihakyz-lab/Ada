let extras={rates:{},scripts:[]}
function updateExtras(value){
 extras=value
 for(const id of ["deskClock","deskWeather"])$(id).setAttribute("aria-pressed",String(!!value[id]))
 if(value.skyOptions)drawSkyTools(value)
 document.body.classList.toggle('glass',value.glass??!bridge)
 document.body.style.setProperty('--glint',String(value.edge??.36))
 const finish=Array.from(all('#finishes button')).find(b=>b.dataset.metal===value.mode)
 document.body.dataset.metal=finish?value.mode:''
 all('#material button,#finishes button').forEach(b=>b.classList.toggle('active',b.textContent===(value.mode||'Otomatik')))
 $('spark').hidden=!(value.amber||value.awake)
 $('awake').classList.toggle('active',!!value.awake)
 drawWeather(value)
 $('awake').setAttribute('aria-pressed',String(!!value.awake))
 renderRates(value.rates)
 $('commands').hidden=!value.scripts?.length
 $('userScripts').replaceChildren()
 value.scripts?.forEach((name,i)=>button($('userScripts'),name,()=>mod('script',i),'zap'))
 let tool=$('go-'+value.context)
 all('#toolbox button').forEach(b=>b.classList.toggle('suggested',b===tool))
 }
function renderRates(rates){
 const list=$('currencyList'),table=rates?.values
 list.replaceChildren()
 $('fxDate').textContent=rates?.day||'Kurlar henüz yüklenmedi'
 if(!table?.TRY){list.textContent='Güncel kurları görmek için Kurları yenile’ye tıkla.';return}
 for(const code of ['USD','EUR','GBP',...Object.keys(table).sort().filter(c=>!['USD','EUR','GBP','TRY'].includes(c))]){
  if(!(table[code]>0))continue
  const row=document.createElement('div'),price=document.createElement('b')
  row.className='row'
  price.textContent=(table.TRY/table[code]).toLocaleString('tr-TR',{minimumFractionDigits:4,maximumFractionDigits:4})+' ₺'
  row.append('1 '+code,price);list.append(row)
 }
}
document.addEventListener('keydown',e=>{
 if(state.open&&e.metaKey&&e.key.toLowerCase()==='k'){e.preventDefault();select(tab==='hub'?'board':'hub')}
})
if(bridge)document.body.classList.add('swiftSurface')
let shineRequest
$('island').addEventListener('pointermove',e=>{
 if(!state.open||reduced.matches||!document.body.classList.contains('glass'))return
 cancelAnimationFrame(shineRequest)
 shineRequest=requestAnimationFrame(()=>{
  const r=$('island').getBoundingClientRect()
  $('island').style.setProperty('--shine-x',((e.clientX-r.left)/r.width*100)+'%')
  $('island').style.setProperty('--shine-y',((e.clientY-r.top)/r.height*100)+'%')
 })
})
function drawSkyTools(v){
 const list=$('skyChoices')
 if(!list.children.length)for(const name of v.skyOptions)button(list,name,()=>mod('skyPick',name))
 $('goSky').textContent='Eğlence modu'+(v.skyOn?' · '+v.skyPick:'')
 $('skyToggle').textContent=v.skyOn?'Açık':'Kapalı'
 $('skyToggle').setAttribute('aria-checked',String(v.skyOn))
 all('#skyChoices button').forEach(b=>b.setAttribute('aria-pressed',String(b.textContent===v.skyPick)))
 all('#skyLevels button').forEach((b,i)=>b.setAttribute('aria-pressed',String(i===v.skyLevel)))
 $('skySweep').disabled=!v.skyReady||!!v.skyPaused
 $('skyTip').textContent=v.skyPaused?'Tam ekranda duraklatıldı. Masaüstüne döndüğünde devam eder.':!v.skyOn?'Efekti seç ve sağ üstten aç.':!v.skyReady?'Güncel veri yok. Bir şehir ya da hazır efekt seç.':'Yalnızca dış çerçeve, simgeler ve Dock. Temizleme aracını Rüzgâr ve fizik panelinden açabilirsin.'
}


function translation(){
 let next=$('translate').getAttribute('aria-pressed')!=='true'
 $('translate').setAttribute('aria-pressed',String(next))
 $('askText').placeholder=next?'Türkçeye çevrilecek metin…':'Bir soru yaz…'
 $('askText').focus()
}
$('askForm').onsubmit=e=>{
 e.preventDefault()
 let text=$('askText').value.trim()
 if(!text||$('askSend').disabled)return
 if($('translate').getAttribute('aria-pressed')==='true')text='Türkçeye çevir. Sadece çeviriyi yaz.\n'+text
 if(text.length>2000){$('reply').textContent='Metni biraz kısalt.';return}
 $('copyReply').hidden=true
 $('reply').textContent=bridge?'Onay bekleniyor…':'Gemini yalnızca macOS uygulamasında kullanılabilir.'
 if(bridge){$('askSend').disabled=true;mod('askAda',text)}
}
function copyResponse(){
 const selection=getSelection(),range=document.createRange()
 range.selectNodeContents($('reply'));selection.removeAllRanges();selection.addRange(range)
 const ok=document.execCommand('copy')
 if(ok)selection.removeAllRanges()
 notify(ok?'Yanıt kopyalandı':'⌘C ile kopyala')
}
