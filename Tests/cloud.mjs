import assert from 'node:assert/strict'
import handler from '../server/api/prayer.mjs'
function call(body,token='Bearer test') {
 const res={setHeader(){},status(s){this.code=s;return this},json(value){return {code:this.code,value}}}
 return handler({method:'POST',headers:{'content-type':'application/json',authorization:token},body},res)
}
delete process.env.SUPABASE_URL
assert.equal((await call({action:'plan'})).code,503)
Object.assign(process.env,{SUPABASE_URL:'https://test.invalid',SUPABASE_PUBLISHABLE_KEY:'public',DEEPSEEK_API_KEY:'mock'})
let calls=0,allow=false
global.fetch=async (url,options)=>{
 if(url.endsWith('/user')) return Response.json({id:'owner1',email_confirmed_at:'today'})
 if(url.endsWith('/prayer_allow')) return Response.json(allow)
 if(url.endsWith('/prayer_diaries')){
  assert.equal(JSON.parse(options.body).owner,'owner1')
  assert.equal(options.headers.Authorization,'Bearer test')
  return new Response(null,{status:201})
 }
 assert.equal(url,'https://api.deepseek.com/anthropic/v1/messages')
 assert.equal(options.headers.Authorization,'Bearer mock')
 assert.equal(JSON.parse(options.body).model,'deepseek-flash')
 calls++
 return Response.json({content:[]})
}
assert.equal((await call({action:'restore'},'')).code,401)
assert.equal((await call({action:'backup',owner:'other',diary:{entries:[],favorites:[]}})).code,200)
assert.equal((await call({action:'tts',text:'a'.repeat(1501)})).code,400)
assert.equal((await call({action:'asr',audio:'bad'})).code,400)
assert.equal((await call({action:'plan',intention:'sleep'})).code,429)
assert.equal(calls,0)
allow=true
assert.equal((await call({action:'plan',intention:'sleep',model:'custom'})).code,200)
assert.equal(calls,1)
console.log('Mock cloud checks passed')
