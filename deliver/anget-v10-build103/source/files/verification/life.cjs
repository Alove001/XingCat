const {chromium}=require('playwright-core'),fs=require('fs'),assert=require('assert/strict'),vm=require('vm')
const root='app/DshIOS/MiniApps/',read=x=>fs.readFileSync(root+x,'utf8')
const sucrase=vm.runInNewContext(read('Runtime/miniapp-sucrase.js')+';sucrase')
;(async()=>{
 const b=await chromium.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true})
 try{
 for(const id of ['list','money','note']){
 const folder='MiniAppExamples/anget-'+id+'/'
 const page=await b.newPage({viewport:{width:360,height:780}});page.setDefaultTimeout(3200)
 page.on("console",m=>console.log(m.text().slice(0,180)));page.on("requestfailed",r=>console.log(r.url(),r.failure()))
 page.on('pageerror',e=>console.error(e.message))
 const transform=(file,w=false)=>sucrase.transform(read(folder+file),{transforms:w?['jsx','imports']:['jsx'],jsxRuntime:'automatic',production:true,jsxImportSource:w?'fishpocket/widget':'react',filePath:file}).code
 assert(transform('widgets/summary.jsx',true).length>50)
 const model=transform('model.js',true)
 assert(model.includes('exports.key')&&model.includes('exports.title')&&model.includes('exports.summary'))
 const box={exports:{}}
 vm.runInNewContext(model,{exports:box.exports})
 const summary=box.exports.summary(box.exports.valid([{name:'燕麦',cents:1250,id:'a',at:1,done:false}]))
 if(id==='money')assert.equal(summary,'累计 ¥12.50')
 if(id==='list')assert.equal(summary,'1 项待办')
 if(id==='note')assert.equal(summary,'1 条随记')
 const html='<meta charset=utf-8><link rel=stylesheet href="/style.css"><script type=importmap>'+JSON.stringify({imports:{react:'/miniapp-react.js','react/jsx-runtime':'/miniapp-jsx-runtime.js'}})+'</script><div id="app"></div><script type=module>import React from "react";import {createRoot} from "/miniapp-react-dom-client.js";import App from "/app.js";window.fishpocket={storage:{get:async k=>JSON.parse(localStorage.getItem(k)),set:async(k,v)=>localStorage.setItem(k,JSON.stringify(v)),onChange:()=>()=>{}}};createRoot(document.querySelector("#app")).render(React.createElement(App))</script>'
 const app=transform('App.jsx').replace("import './style.css'",'')
 await page.route('**/*',r=>{
 const f=new URL(r.request().url()).pathname.slice(1)
 if(!f)return r.fulfill({contentType:'text/html;charset=UTF-8',body:html})
 if(f==='style.css')return r.fulfill({contentType:'text/css',body:read(folder+f)})
 if(!/^(model|app|miniapp-[a-zA-Z0-9-]+)\.js$/.test(f))return r.abort()
 return r.fulfill({contentType:'application/javascript',body:f==='app.js'?app:read((f==='model.js'?folder:'Runtime/')+f)})
 })
 await page.goto('https://anget.test/')
 await page.fill('textarea','咖啡')
 if(id==='money')await page.fill('input[inputmode=decimal]','12.30')
 await page.click('text=添加');await page.waitForSelector('article')
 if(id==='list'){await page.click('[aria-label=切换完成]');await page.waitForSelector('.done')}
 await page.click('text=编辑');await page.fill('textarea','咖啡豆');await page.click('text=保存修改');await page.waitForSelector('strong:has-text("咖啡豆")')
 await page.reload();await page.waitForSelector('article')
 assert.equal(await page.textContent('strong'),'咖啡豆')
 if(id==='money')assert.equal(await page.textContent('h1'),'累计 ¥12.30')
 if(id==='list')assert.equal(await page.locator('.done').count(),1)
 await page.screenshot({path:'../life-'+id+'.png'})
 await page.fill('input[type=search]','xx');assert.equal(await page.locator('article').count(),0)
 await page.fill('input[type=search]','')
 await page.click('text=删除');await page.click('text=撤销上次删除');await page.waitForSelector('article')
 console.log(id,'CRUD/reopen/undo PASS');await page.close()
 }
 }finally{await b.close()}
})()
