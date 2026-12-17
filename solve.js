// A bounded arithmetic parser. Clipboard strings are never evaluated as code.
function arithmetic(s){
 if(s.length>140||!/^[\d.,()+*/%\s-]+$/.test(s))return
 const tokens=s.replace(/,/g,'.').match(/\d+(?:\.\d+)?|\.\d+|[()+*/%-]/g)||[]
 if(tokens.join('')!==s.replace(/,/g,'.').replace(/\s/g,''))return
 let i=0
 function atom(){
  const t=tokens[i++]
  if(t==='-')return -atom()
  if(t==='+')return atom()
  let v
  if(t==='('){v=expr();if(tokens[i++]!==')')return NaN}
  else v=Number(t)
  if(tokens[i]==='%'){v/=100;i++}
  return v
 }
 function term(){let v=atom();while(['*','/'].includes(tokens[i])){const op=tokens[i++],r=atom();v=op==='*'?v*r:v/r}return v}
 function expr(){let v=term();while(['+','-'].includes(tokens[i])){const op=tokens[i++],r=term();v=op==='+'?v+r:v-r}return v}
 const value=expr()
 if(i===tokens.length&&Number.isFinite(value))return value
}
const unitGroups=[{mm:.001,cm:.01,m:1,km:1000,in:0.0254,ft:.3048,mi:1609.344},{mg:.001,g:1,kg:1000,lb:453.59237,oz:28.349523},{sn:1,dk:60,sa:3600,gün:86400},{ml:1,l:1000},{kb:1,mb:1024,gb:1048576,tb:1073741824}]
function solve(raw,rates={}){
 let s=raw.trim().toLowerCase().replace(/×/g,'*').replace(/÷/g,'/').replace(/₺|\btl\b/g,'try').replace(/\$/g,'usd').replace(/€/g,'eur')
 const match=s.match(/^([+-]?[\d.,]+)\s*([a-zü]+)\s*(?:->|→|to|=|kaç|\s)\s*([a-zü]+)$/)
 let n,unit='',note='Hesap'
 if(match){
  let [,value,a,b]=match
  let group=unitGroups.find(g=>Object.hasOwnProperty.call(g,a)&&Object.hasOwnProperty.call(g,b))
  n=arithmetic(value)
  if(group)n=n*group[a]/group[b]
  else if(a==='c'&&b==='f')n=n*1.8+32
  else if(a==='f'&&b==='c')n=(n-32)/1.8
  else if(a.length===3&&b.length===3){
   const fx=rates.values||{}
   if(!fx[a.toUpperCase()]||!fx[b.toUpperCase()])return {fx:true,note:'ECB kurlarını getir'}
   n=n*fx[b.toUpperCase()]/fx[a.toUpperCase()]
   b=b.toUpperCase();note='ECB · '+rates.day
  }else return
  unit=' '+b
  if(note==='Hesap')note='Birim dönüşümü'
 }else if(/[+*/%()-]/.test(s))n=arithmetic(s)
 if(!Number.isFinite(n))return
 return {note,text:Number(n.toPrecision(12)).toString().replace('.',',')+unit}
}
