// Explicit live smoke test. Only synthetic content. Consumes up to three calls.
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
let text=sample
try {
  const pcm=Buffer.from(await (await send('tts',{text:sample})).arrayBuffer())
  assert(pcm.length>24000 && pcm.length%2===0)
  const wav=Buffer.alloc(44)
  wav.write('RIFF');wav.writeUInt32LE(36+pcm.length,4);wav.write('WAVEfmt ',8)
  wav.writeUInt32LE(16,16);wav.writeUInt16LE(1,20);wav.writeUInt16LE(1,22)
  wav.writeUInt32LE(24000,24);wav.writeUInt32LE(48000,28);wav.writeUInt16LE(2,32)
  wav.writeUInt16LE(16,34);wav.write('data',36);wav.writeUInt32LE(pcm.length,40)
  const audio=Buffer.concat([wav,pcm])
  fs.writeFileSync('/private/tmp/prayer-ds.wav',audio)
  console.log('seconds',pcm.length/48000)
  const result=await (await send('asr',{audio:audio.toString('base64')})).json()
  console.log(result.text)
  assert(/interview/i.test(result.text) && /tomorrow/i.test(result.text))
  text=result.text
} catch(e){console.error(e.message);process.exitCode=1}
try {
  const reply=await (await send('plan',{mood:'Anxiety',intention:text,recent:[]})).json()
  const raw=reply.content.map(x=>x.text||'').join('')
  const plan=JSON.parse(raw.slice(raw.indexOf('{'),raw.lastIndexOf('}')+1))
  assert(plan.titles.length===7 && plan.prayers.length===7 && plan.memory)
  console.log(plan.titles,plan.prayers[0])
  fs.writeFileSync('/private/tmp/prayer-ds.json',JSON.stringify(plan))
} catch(e){console.error(e.message);process.exitCode=1}
