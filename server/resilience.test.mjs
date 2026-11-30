import {test} from 'node:test';
import assert from 'node:assert/strict';
import {CircuitBreaker} from './resilience.mjs';
import {createTracer} from './telemetry.mjs';
test('circuit opens, rejects without invoking, probes once, recovers',async()=>{
 let now=0,calls=0,release;
 const c=new CircuitBreaker({threshold:2,cooldownMs:100,now:()=>now});
 const fail=()=>{calls++;throw Error('offline');};
 await assert.rejects(c.run(fail),/offline/);await assert.rejects(c.run(fail),/offline/);
 await assert.rejects(c.run(fail),/dependency_circuit_open/);assert.equal(calls,2);
 now=101;
 const probe=c.run(()=>new Promise(r=>release=r));
 await assert.rejects(c.run(fail),/dependency_circuit_open/);
 release('ok');assert.equal(await probe,'ok');assert.equal(c.snapshot().state,0);
 assert.equal(await c.run(()=>42),42);
});
test('stale concurrent success cannot close newly open circuit',async()=>{
 let release;const c=new CircuitBreaker({threshold:1});
 const pending=c.run(()=>new Promise(r=>release=r));
 await assert.rejects(c.run(()=>{throw Error('offline');}));
 release('ok');await pending;assert.equal(c.snapshot().state,2);
});
test('OTLP hierarchy is bounded, redacted and export failure is isolated',async()=>{
 let payload;
 const t=createTracer({enabled:true,sample:1,capacity:2,send:async p=>{payload=p;return {ok:true};}});
 await t.span('http.request',async()=>{
  await t.span('postgres.query',async()=>42);
  await t.span('redis.command',async()=>43);
 },{root:true,route:'/v1/jobs/SECRET?token=SECRET',status:()=>200});
 assert.equal(t.snapshot().dropped,1);
 await t.flush();
 const spans=payload.resourceSpans[0].scopeSpans[0].spans;
 assert.equal(spans.length,2);assert.equal(spans[0].traceId,spans[1].traceId);assert.equal(spans[0].parentSpanId,spans[1].parentSpanId);
 assert.ok(!JSON.stringify(payload).includes('SECRET'));await t.close();
 const bad=createTracer({enabled:true,sample:1,send:async()=>{throw Error('collector unavailable');}});
 assert.equal(await bad.span('engine.rpc',async()=>5),5);
 await bad.flush();assert.equal(bad.snapshot().failed,1);await bad.close();
});
test('root sampling and fixed route labels',async()=>{
 let payload;
 const t=createTracer({enabled:true,sample:1,send:async p=>{payload=p;return {ok:true};}});
 await t.span('http.request',()=>t.span('postgres.query',async()=>1),{root:true,route:'/v1/jobs/secret',status:()=>503});
 await t.flush();
 const [child,parent]=payload.resourceSpans[0].scopeSpans[0].spans;
 assert.equal(child.parentSpanId,parent.spanId);assert.equal(parent.status.code,2);
 assert.ok(JSON.stringify(parent).includes('/v1/jobs/:id'));assert.ok(!JSON.stringify(payload).includes('secret'));await t.close();
});
