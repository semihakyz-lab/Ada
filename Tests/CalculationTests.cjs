const {strict:assert}=require('node:assert'),vm=require('node:vm'),fs=require('node:fs')
const ctx={}
vm.runInNewContext(fs.readFileSync(__dirname+'/../solve.js','utf8'),ctx)
const tests={'1450 * 1.20':'1740','(5+7)*2':'24','100*18%':'18','-2 + 5':'3','24 km kaç m':'24000 m','0 c to f':'32 f','1,5 kg -> g':'1500 g','2 saat':undefined,'1/0':undefined,'2*alert(1)':undefined,'3*(2+5':undefined}
for(let [s,want] of Object.entries(tests))assert.equal(ctx.solve(s)?.text,want,s)
assert.equal(ctx.solve('5 USD TRY',{day:'test',values:{USD:2,TRY:30}}).text,'75 TRY')
console.log('12 calculation tests passed')
