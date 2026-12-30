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
async function generate(action,context) {
  const {content}=await (await send(action,{input:JSON.stringify(context)})).json()
  const raw=content.map(block=>block.text||'').join('')
  return JSON.parse(raw.slice(raw.indexOf('{'),raw.lastIndexOf('}')+1))
}
const verses=['Psalm 56:3','Psalm 4:8','Psalm 62:1']
const {cards}=await generate('today',{period:'morning',verses,recent:[sample]})
assert.equal(cards.length,3)
for(const card of cards) {
  assert(card.line.length>0 && card.line.length<=135)
  assert.equal(card.words.length,4)
  for (const word of card.words) assert(word.label.length<=25 && word.detail.length<=220)
}
console.log(cards[0].line)
const turns=[]
for(const utterance of [sample,'It moved to Friday. Please say a short prayer for me.']) {
  const {reply}=await generate('companion',{period:'morning',utterance,turns,verse:verses[0],comfort:cards[0].line})
  assert(reply?.length>0)
  assert(!/tonight|this evening/i.test(reply))
  console.log(reply)
  turns.push('User: '+utterance,'AI: '+reply)
  const pcm=Buffer.from(await (await send('tts',{text:reply})).arrayBuffer())
  assert(pcm.length>24000 && pcm.length%2===0)
  console.log('seconds',pcm.length/48000)
}
