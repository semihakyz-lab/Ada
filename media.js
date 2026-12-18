let sources=[],selected='',sticky='',shrinkTimer,chosen=null,sampled=0,tipUntil=0
function renderPeek(){
 const label=(id,t)=>$(id).querySelector('small').textContent=t
 label('peekBoard',state.locked?'Kilidi aç':state.paused?'Kapalı':state.count+' kayıt')
 label('peekAudio',headphones.name|| (state.audioAllowed?'Bağlı değil':'Bağlantıyı aç'))
 label('peekMedia',state.store?'Yenile':state.mediaAllowed?'Yenile':'Etkinleştir')
 $('peekMedia').title=state.store||state.mediaAllowed?'Medya durumunu yenile':'Üzerine gelince açık oynatıcıları ve etkin sekmedeki videoyu sorgular. macOS gerekirse oynatıcı başına Otomasyon izni ister.'
}
function peekBoardAction(){
 send('toggle')
}
function closeMedia(immediate=false){
 clearTimeout(shrinkTimer)
 const root=$('island')
 if(!root.classList.contains('media'))return
 function finish(){
  root.classList.remove('media','retract','peeking');$('peek').hidden=true
  sources=[];chosen=null;selected='';sticky='';tipUntil=0
  $('titleLine').textContent='';$('mediaSource').textContent=''
  if(bridge)send('mediaSize',false)
 }
 if(immediate||reduced.matches){finish();return}
 if(root.classList.contains('retract')){shrinkTimer=setTimeout(finish,240);return}
 root.classList.add('retract')
 if(bridge)send('notchMotion',true)
 shrinkTimer=setTimeout(finish,240)
}
function showPlayers(info){
 let root=$('island')
 if(state.open||root.classList.contains('listening'))return
 const peek=!!info.hover&&!info.rows.length
 if(!info.rows.length&&!peek){closeMedia();return}
 activity.dismiss()
 root.classList.toggle('peeking',peek)
 $('peek').hidden=!peek
 if(peek)renderPeek()
 clearTimeout(shrinkTimer)
 if(bridge&&root.classList.contains('retract'))send('notchMotion',false)
 root.classList.remove('retract')
 if(!root.classList.contains('media')){
  if(bridge)send('mediaSize',true)
  root.classList.add('media')
 }
 sources=info.rows
 if(peek){chosen=null;return}
 let current=sources.find(s=>s.id===selected)
 let row=sources.find(s=>s.id===sticky)||(current?.playing?current:null)||sources.find(s=>s.playing)||current||sources[0]
 selected=row.id
 if(info.message)tipUntil=Date.now()+1800
 paintPlayer(row,info.message)
}
function switchPlayer(){
 if(sources.length<2)return
 sticky=sources[(sources.findIndex(s=>s.id===selected)+1)%sources.length].id
 tipUntil=0
 showPlayers({rows:sources})
}
function control(cmd){
 if(!chosen)return
 sticky=chosen.id
 send('mediaCommand',{cmd,id:chosen.id})
}
function paintPlayer(row,message){
 mediaDisc(row)
 if(bridge)send('album',row.playing&&row.id==='com.apple.Music'?row.title+' '+row.artist:'')
 const art=$('art'),video=row.seek||row.system
 if(!chosen||chosen.id!==row.id||chosen.title!==row.title||chosen.playing!==row.playing||chosen.system!==row.system){
  art.innerHTML=icon(video?'monitor-play':'disc-3')
  art.classList.toggle('video',!!video)
  art.classList.toggle('turn',!video&&!!row.playing)
  animateText($('titleLine'),row.title||row.source)
  $('titleLine').title=row.title||row.source
  $('playMedia').innerHTML=icon(row.system?'play-circle':row.playing?'pause':'play')
  if(row.permission)$('playMedia').innerHTML=icon('check')
  if(row.launcher)$('playMedia').innerHTML=icon('chevron-up')
  $('playMedia').title=row.permission?'Otomasyon izni ver':row.launcher?'Oynatıcıya geç':row.system?'Sistem medyasını oynat veya duraklat':row.playing?'Duraklat':'Oynat'
  for(let side of ['previous','next']){
   const prev=side==='previous',b=$(side)
   b.classList.toggle('seeking',!!row.seek)
   b.innerHTML=icon(row.seek?(prev?'rotate-ccw':'rotate-cw'):(prev?'skip-back':'skip-forward'))
   b.title=row.seek?(prev?'10 saniye geri':'10 saniye ileri'):(prev?'Önceki':'Sonraki')
   b.disabled=!!row.permission||!!row.launcher||!!row.seek&&!row.duration
  }
 }
 $('mediaSource').textContent=(sources.length>1?'⇄  ':'')+row.source+(row.artist?' · '+row.artist:'')
 $('mediaSource').disabled=sources.length<2
 $('mediaSource').title=sources.length>1?'Oynatıcı değiştir':row.source
 chosen={...row};sampled=Date.now()
 $('art').classList.toggle("cassette",cassette&&!video);$('art').disabled=!!video
 $('lyrics').hidden=!!state.store||!!row.permission||!!row.system||!["com.apple.Music","com.spotify.client"].includes(row.id)
 if(sheet&&sheet.id===row.id)syncVerse(row)
 if(message)$('mediaStatus').textContent=message
 updateProgress()
}
function updateProgress(){
 if(!chosen)return
 const duration=Number(chosen.duration)||0
 const pos=Math.min(duration,Math.max(0,Number(chosen.position)||0)+(chosen.playing?(Date.now()-sampled)/1000:0))
 const fmt=t=>Math.floor(t/60)+':'+String(Math.floor(t%60)).padStart(2,'0')
 let tip=Date.now()<tipUntil
 $('timeline').hidden=!(duration>0)||tip
 $('mediaStatus').hidden=!$('timeline').hidden
 if(!tip)$('mediaStatus').textContent=chosen.permission?'Yalnızca bu oynatıcı için otomasyon':chosen.system?'macOS medya tuşları · Etkin oynatıcı':chosen.playing?'Oynatılıyor':'Oynatmaya hazır'
 if(duration>0){
  $('elapsed').textContent=fmt(pos);$('duration').textContent=fmt(duration)
  $('waveform').style.setProperty('--progress',Math.min(100,pos/duration*100)+'%')
  $('played').style.width=Math.min(100,pos/duration*100)+'%'
 }
}


let sheet=null,cassette=false
function switchSkin(){
 if(!chosen||chosen.seek||chosen.system)return
 cassette=!cassette
 $('art').classList.toggle('cassette',cassette)
}
function parseLRC(raw){
 const out=[]
 const offset=Number(raw.match(/\[offset:([+-]?\d+)\]/i)?.[1]||0)/1000
 for(const line of raw.split(/\r?\n/)){
  const times=[...line.matchAll(/\[(\d{1,3}):([0-5]\d(?:\.\d{1,3})?)\]/g)]
  if(!times.length)continue
  const last=times[times.length-1],text=line.slice(last.index+last[0].length).trim().slice(0,300)
  for(const stamp of times)out.push({at:60*Number(stamp[1])+Number(stamp[2])-offset,text})
 }
 return out.sort((a,b)=>a.at-b.at)
}
function loadLyrics({song,text}){
 sheet=null
 if(song&&text){
  const lines=parseLRC(text)
  if(lines.length)sheet={lines,id:song.id,title:song.title,artist:song.artist,at:performance.now(),pos:Number(song.position)||0,playing:song.playing}
  else {send('lyricsOff');notify('Zaman bilgisi okunamadı')}
 }
 $('lyrics').textContent=sheet?'Sözleri kapat':'♪ Sözler'
 renderVerse()
}
function syncVerse(song){
 if(!sheet)return
 if(song.id!==sheet.id||song.title!==sheet.title||song.artist!==sheet.artist){
  send('lyricsOff');loadLyrics({});return
 }
 sheet.pos=Number(song.position)||0;sheet.playing=song.playing;sheet.at=performance.now()
 renderVerse()
}
function renderVerse(){
 let text=''
 if(sheet){
  let t=sheet.pos+(sheet.playing?(performance.now()-sheet.at)/1000:0)
  let low=0,high=sheet.lines.length
  while(low<high){let mid=(low+high)>>1;if(sheet.lines[mid].at<=t)low=mid+1;else high=mid}
  if(low)text=sheet.lines[low-1].text
 }
 const verse=$('verse')
 verse.hidden=!text
 $('mini').classList.toggle('singing',!!text)
 if(verse.textContent!==text){
  verse.getAnimations().forEach(a=>a.cancel())
  animateText(verse,text)
  verse.title=text
  if(text&&!reduced.matches&&verse.scrollWidth>verse.clientWidth){
   verse.animate([{transform:'translateX(0)'},{transform:'translateX(0)',offset:.2},{transform:'translateX(-'+(verse.scrollWidth-verse.clientWidth)+'px)'}],{duration:4300,fill:'forwards'})
  }
 }
}
function welcome(){
 if(reduced.matches||state.open)return
 const el=$('hello')
 el.hidden=false
 el.animate([{clipPath:'inset(0 100% 0 0)'},{clipPath:'inset(0)',offset:.68},{opacity:1,offset:.85},{opacity:0}],{duration:1800}).onfinish=()=>el.hidden=true
}
