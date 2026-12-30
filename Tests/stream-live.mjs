// Explicit live smoke test. Only synthetic content. Consumes up to five calls.
import fs from 'node:fs'
import assert from 'node:assert/strict'
const pass = fs.readFileSync('.env.prayer-demo','utf8').trim()
assert.match(pass,/^[0-9a-f]{64}$/)
const sample='I have a job interview tomorrow and I feel anxious.'
async function send(action,data) {
  const t=Date.now()
  const response=await fetch('https://prayer-corner-api.vercel.app/api/prayer',{
    method:'POST',redirect:'error',signal:AbortSignal.timeout(65000),
    headers:{'Content-Type':'application/json',Authorization:'Bearer demo.'+pass},
    body:JSON.stringify({action,...data})
  })
  console.log(action,response.status,Date.now()-t,'ms')
  if(!response.ok) throw Error((await response.json()).error)
  return response
}
const start=Date.now()
const response=await send('companion',{stream:true,input:JSON.stringify({period:'morning',utterance:sample,verse:'Psalm 62:1'})})
let pending='',text='',count=0,done=false
for await (const chunk of response.body.pipeThrough(new TextDecoderStream())) {
  const lines=(pending+chunk).split('\n')
  pending=lines.pop()
  for(const line of lines) {
    const part=JSON.parse(line)
    assert(!part.error,part.error)
    if(part.text) {
      if(!text) console.log('first text',Date.now()-start)
      text+=part.text
    }
    if(part.complete) console.log('complete text',Date.now()-start,text)
    if(part.pcm) {
      if(!count) console.log('first PCM',Date.now()-start)
      count+=Buffer.from(part.pcm,'base64').length
    }
    if(part.done) done=true
  }
}
console.log('end',Date.now()-start,'audio seconds',count/48000)
assert(done && count>24000 && count%2===0 && text)
