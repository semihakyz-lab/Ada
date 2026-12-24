let extras={scripts:[]}
function updateExtras(value){
 extras=value
 document.body.dataset.finish=value.mode||'Pitch Black'
 $('skyAudio').setAttribute('aria-pressed',String(!!value.ambientSound))
 if(tab==='focus'&&state.open)tick()
 for(const id of ["deskClock","deskWeather"])$(id).setAttribute("aria-pressed",String(!!value[id]))
 if(value.skyOptions)drawSkyTools(value)
 document.body.classList.toggle('glass',value.mode!=='Takt'&&(value.glass??!bridge))
 document.body.style.setProperty('--glint',String(value.edge??.36))
 const finish=Array.from(all('#finishes button')).find(b=>b.dataset.metal===value.mode)
 document.body.dataset.metal=finish?value.mode:''
 all('#material button,#finishes button').forEach(b=>b.classList.toggle('active',b.textContent===(value.mode||'Otomatik')))
 $('spark').hidden=!(value.amber||value.awake)
 $('awake').classList.toggle('active',!!value.awake)
 drawWeather(value)
 $('awake').setAttribute('aria-pressed',String(!!value.awake))
 $('commands').hidden=!value.scripts?.length
 $('userScripts').replaceChildren()
 value.scripts?.forEach((name,i)=>button($('userScripts'),name,()=>mod('script',i),'zap'))
 let tool=$('go-'+value.context)
 all('#toolbox button').forEach(b=>b.classList.toggle('suggested',b===tool))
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
 $('skyToggle').textContent=v.skyOn?'Açık':'Kapalı'
 $('skyToggle').setAttribute('aria-checked',String(v.skyOn))
 all('#skyChoices button').forEach(b=>b.setAttribute('aria-pressed',String(b.textContent===v.skyPick)))
 all('#skyLevels button').forEach((b,i)=>b.setAttribute('aria-pressed',String(i===v.skyLevel)))
 $('skySweep').disabled=!v.skyReady||!!v.skyPaused
 $('skyTip').textContent=v.skyPaused?'Tam ekranda duraklatıldı. Masaüstüne döndüğünde devam eder.':!v.skyOn?'Efekti seç ve sağ üstten aç.':!v.skyReady?'Güncel veri yok. Bir şehir ya da hazır efekt seç.':'Yalnızca dış çerçeve, simgeler ve Dock. Temizleme aracını Rüzgâr ve fizik panelinden açabilirsin.'
}
