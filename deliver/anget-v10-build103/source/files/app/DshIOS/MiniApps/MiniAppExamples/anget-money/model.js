export const mode='money'
export const key='records.v1'
export const title="日常支出"
export function valid(v){
 if(v==null)return []
 if(!Array.isArray(v)||!v.every(x=>x&&typeof x.name==='string'&&typeof x.id==='string'&&Number.isSafeInteger(x.cents)&&Number.isFinite(x.at)))throw Error('记录格式异常')
 return v.map(({name,cents,id,at,done})=>({name,cents,id,at,done:!!done}))
}
export function summary(rows){
 if(mode==='money')return '累计 ¥'+(rows.reduce((s,x)=>s+x.cents,0)/100).toFixed(2)
 if(mode==='list')return rows.filter(x=>!x.done).length+' 项待办'
 return rows.length+' 条随记'
}
