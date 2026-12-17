let skyKey='',openForecast=false
function weatherKind(code,day,wind){
 if(code===0)return day?'sun':'moon'
 if(code===1||code===2)return 'partly'
 if(code===3)return 'cloud'
 if([45,48].includes(code))return 'fog'
 if([51,53,55].includes(code))return 'drizzle'
 if([56,57,66,67].includes(code))return 'ice'
 if([61,63,65,80,81,82].includes(code))return 'rain'
 if([71,73,75,77,85,86].includes(code))return 'snow'
 if([96,99].includes(code))return 'hail'
 if(code===95)return 'storm'
 return 'unknown'
}
function skyIcon(kind,day,prefix){
 const sun='<g class="sunburst" stroke="#ffcd53" stroke-width="1.7" stroke-linecap="round"><circle cx="12" cy="12" r="5" fill="#ffcf5c"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M5 19l1.5-1.5m11-11L19 5"/></g>'
 const moon='<path fill="#d7e5ff" d="M18 17A10 10 0 0 1 8 3a10 10 0 1 0 13 13Z"/><path d="m17 3 1 3 3 1-3 1-1 3-1-3-3-1 3-1Z" fill="#ffdf8d"/>'
 const defs='<defs>'+
 '<radialGradient id="lid" cx=".31" cy=".16" r=".89"><stop stop-color="#fff"/><stop offset=".4" stop-color="#eef7ff"/><stop offset=".79" stop-color="#b9d4ef"/><stop offset="1" stop-color="#7696bf"/></radialGradient>'+
 '<radialGradient id="billow" cx=".26" cy=".21" r=".83"><stop stop-color="white"/><stop offset=".67" stop-color="#eff9ff" stop-opacity=".76"/><stop offset="1" stop-color="#c1dbff" stop-opacity="0"/></radialGradient>'+
 '<linearGradient id="base" x2=".16" y2="1"><stop stop-color="#daeaff"/><stop offset="1" stop-color="#708cb6"/></linearGradient>'+
 '<linearGradient id="aqua" x2=".28" y2="1"><stop stop-color="#acfaff"/><stop offset=".54" stop-color="#47cbff"/><stop offset="1" stop-color="#2384ff"/></linearGradient></defs>'
 const cloud='<g class="wisp"><path fill="url(#lid)" d="M6.2 14.8a5.55 5.55 0 0 1-.8-11.04A7.12 7.12 0 0 1 18.6 5a4.93 4.93 0 1 1 .25 9.8Z"/><circle cx="6.5" cy="9.5" r="5.75" fill="url(#billow)"/><circle cx="18.6" cy="10" r="4.86" fill="url(#billow)"/></g>'
 const overcast='<g transform="translate(5 .8) scale(.79)" opacity=".86"><path fill="url(#base)" d="M6 15A5.55 5.55 0 0 1 5 4a7.1 7.1 0 0 1 13.6 1 5 5 0 1 1 0 10Z"/></g><g transform="translate(0 7) scale(.88)">'+cloud+'</g>'
 const rain=[6.7,12.8,18.9].map((x,i)=>'<g transform="translate('+x+' '+(i===1?18:16)+') rotate(21)"><path class="bead" fill="url(#aqua)" d="M0 0Q-1.55 2.5-1.55 3.75a1.55 1.55 0 0 0 3.1 0Q1.55 2.5 0 0"/></g>').join('')
 const flake='<g transform="translate(12 19.6) scale(.88)"><g class="crystal" stroke="#b7eeff" stroke-width="1.35" stroke-linecap="round">'+[0,60,120,180,240,300].map(a=>'<path transform="rotate('+a+')" d="M0 0V-4.3M-1.1-3.6 0-2.55l1.1-1.05"/>').join('')+'</g></g><g fill="#e5faff"><circle cx="4.6" cy="18.6" r="1.42"/><circle cx="19.4" cy="18.6" r="1.42"/></g>'
 const shapes={
  storm:'<path d="M11 11h5l-3 5h3L8 24l2-6H7Z" fill="#ffcf58"/>',
  snow:flake,
  fog:'<path stroke="#c9d9f0" stroke-width="1.6" stroke-linecap="round" d="M3 19h16M7 22h14"/>',
  rain,
  hail:'<circle cx="6" cy="20" r="2" fill="white"/><circle cx="13" cy="22" r="2" fill="white"/><circle cx="19" cy="19" r="2" fill="white"/>'
 }
 const sky=day?sun:moon
 let body=kind==='sun'||kind==='moon'?sky:kind==='partly'?'<g transform="translate(8 -1) scale(.7)">'+sky+'</g><g transform="translate(0 6) scale(.9)">'+cloud+'</g>':kind==='unknown'?'':kind==='cloud'?overcast:cloud+(shapes[kind]||(['drizzle','ice'].includes(kind)?shapes.rain:''))
 return ('<svg viewBox="0 0 24 24" aria-hidden="true">'+defs+body+'</svg>').replace(/(id="|url\(#)/g,'$1'+prefix+'-')
}
function drawWeather(value){
 const day=value.daylight!==false,code=value.weatherCode,wind=value.wind||0
 const kind=value.weather?weatherKind(code,day,wind):'off'
 const names={off:'Hava durumu kapalı',sun:'Güneşli',moon:'Açık gece',partly:'Parçalı bulutlu',cloud:'Bulutlu',fog:'Sisli',drizzle:'Çisenti',ice:'Donan yağmur',rain:'Yağmurlu',snow:'Karlı',storm:'Gök gürültülü',hail:'Dolu ve fırtına',unknown:'Hava durumu'}
 const title=[value.weatherCity,names[kind],value.weather].filter(Boolean).join(' · ')
 const active=kind!=='off'
 $('weather').hidden=!active
 $('weather').title=title
 $('weather').setAttribute('aria-label',title)
 $('forecastTitle').textContent=value.weatherCity||'Hava durumu'
 $('condition').textContent=names[kind]+(wind>=30?' · Rüzgârlı':'')
 $('conditionsInfo').textContent=active?'Rüzgâr '+wind+' km/sa'+(value.weatherTime?'  ·  '+new Date(value.weatherTime*1000).toLocaleTimeString('tr-TR',{hour:'2-digit',minute:'2-digit'}):''):'Tercihlerden şehir seçebilirsin.'
 const key=[kind,day,wind>=30,code,value.weather].join('|')
 if(skyKey===key)return
 skyKey=key
 for(const id of ['weather','sampleSky','forecastValue']){
  $(id).innerHTML=active?skyIcon(kind,day,id):''
  $(id).append(value.weather||'')
 }
 const root=$('island')
 root.dataset.sky=kind
 root.classList.toggle('windy',active&&wind>=30)
 const sky=$('sky')
 sky.replaceChildren()
 if(!active)return
 const wet=['rain','drizzle','ice','storm','hail'].includes(kind)
 if(wet||kind==='snow'){
  const heavy=[55,57,65,67,75,82,86,95,96,99].includes(code)
  const light=[51,56,61,66,71,77,80,85].includes(code)
  const count=heavy?19:light?8:13
  const snow=kind==='snow'
  sky.style.setProperty('--depth',(heavy?7:light?4:5.5)+'px')
  for(let i=0;i<count;i++){
   const x=(i*37+7)%103, drop=document.createElement('i')
   const duration=(snow?3.1:kind==='drizzle'?1.2:.66)*(1+(i*7%11)*.065)
   drop.style.cssText='left:'+x+'%;animation-delay:-'+(i*13%23/23*duration)+'s;animation-duration:'+duration+'s;opacity:'+((x>37&&x<66 ? .14 : 1)*(.21+i%5*.11))+';'
   sky.append(drop)
  }
  sky.append(document.createElement('b'))
 }
 if(wind>=30||kind==='fog'||kind==='cloud'||kind==='partly'){
  for(let i=0;i<3;i++)sky.append(document.createElement('em'))
 }
}
$('weather').onclick=()=>{
 if(!state.open){openForecast=true;send('toggle')}
}
