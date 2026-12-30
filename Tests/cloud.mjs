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
const demo='Bearer demo.'+'a'.repeat(64)
const previous=global.fetch
global.fetch=async (url,options)=>{
 if(url.endsWith('/prayer_demo_allow')){
  assert.equal(options.headers.Authorization,undefined)
  assert.equal(JSON.parse(options.body).passcode,'a'.repeat(64))
  return Response.json(allow)
 }
 return previous(url,options)
}
assert.equal((await call({action:'restore'},demo)).code,403)
assert.equal((await call({action:'delete'},demo)).code,403)
allow=false
assert.equal((await call({action:'plan',intention:'sleep'},demo)).code,429)
assert.equal(calls,1)
allow=true
assert.equal((await call({action:'plan',intention:'sleep'},demo)).code,200)
assert.equal(calls,2)
console.log('AI demo scope and quota passed')

const context = 'Interview tomorrow\nUser: It moved to Friday.\nUser: I feel tired.'
const scopedFetch = global.fetch
let checkedReply = false
global.fetch = async (url, options) => {
  if (url.endsWith('/messages')) {
    const prompt = JSON.parse(options.body)
    assert.match(prompt.system, /latest User turn/)
    assert.equal(JSON.parse(prompt.messages[0].content).intention, context)
    checkedReply = true
  }
  return scopedFetch(url, options)
}
assert.equal((await call({action:'plan',responding:true,intention:context},demo)).code,200)
assert.equal(checkedReply,true)
console.log('Contextual prayer request passed')

for (const action of ['today','companion']) {
  const input = JSON.stringify({recent:['Interview'],period:'morning'})
  let sent = false
  global.fetch = async (url,options) => {
    if (url.endsWith('/messages')) {
      const prompt = JSON.parse(options.body)
      assert.match(prompt.system,action==='today' ? /"cards"/ : /"reply"/)
      if (action === 'companion') {
        assert.match(prompt.system,/period field/)
        assert.match(prompt.system,/22 words/)
      }
      assert.equal(prompt.messages[0].content,input)
      sent = true
    }
    return scopedFetch(url,options)
  }
  assert.equal((await call({action,input:'x'.repeat(4501)},demo)).code,400)
  allow=false
  assert.equal((await call({action,input},demo)).code,429)
  assert.equal(sent,false)
  allow=true
  assert.equal((await call({action,input},demo)).code,200)
  assert.equal(sent,true)
}
console.log('Today cards and conversation requests passed')

const events=[]
let requests=0
global.fetch=async (url,options)=>{
 if(url.endsWith('/messages')){
  assert.equal(JSON.parse(options.body).stream,true)
  const frames=['Peace.',' Breathe.'].map(text=>({delta:{text}})).concat({type:'message_stop'})
  const bytes=new TextEncoder().encode(frames.map(x=>'data: '+JSON.stringify(x)+'\n\n').join(''))
  return new Response(new ReadableStream({start(c){for(const byte of bytes)c.enqueue(Uint8Array.of(byte));c.close()}}))
 }
 if(url.endsWith('/tts')){
  const n=++requests
  if(n===1) await new Promise(r=>setTimeout(r,20))
  return new Response(Uint8Array.of(n,0))
 }
 return scopedFetch(url,options)
}
await handler({method:'POST',headers:{authorization:demo,'content-type':'application/json'},body:{action:'companion',stream:true,input:'{}'}},
 {setHeader(){},on(){},status(code){assert.equal(code,200)},write(s){events.push(JSON.parse(s))},end(){}})
assert.deepEqual(events.filter(x=>x.pcm).map(x=>Buffer.from(x.pcm,'base64')[0]),[1,2])
assert.equal(events.at(-1).done,true)
console.log('Fragmented text and ordered speech stream passed')
events.length=0
await handler({method:'POST',headers:{authorization:demo,'content-type':'application/json'},body:{action:'companion',stream:true,textOnly:true,input:'{}'}},
 {setHeader(){},on(){},status(code){assert.equal(code,200)},write(s){events.push(JSON.parse(s))},end(){}})
assert.equal(requests,2)
assert.deepEqual(events,[{text:'Peace.'},{text:' Breathe.'},{complete:true},{done:true}])
console.log('Fast mode emits text without requesting cloud speech')
