import {runFlow,transactionSteps} from './flow.mjs';
import { digest } from './store.mjs';
const ID=/^[a-z][a-z0-9_-]{2,39}$/;
const SSR=[10,11,13];
export const STANDARD={id:'standard',label:'Invocação padrão',cost:100,rarity:{R:0.7,SR:0.25,SSR:0.05},pity:30};
const int=(v,min,max)=>Number.isSafeInteger(v)&&v>=min&&v<=max;
const label=v=>typeof v==='string'&&v.trim().length>0&&v.length<=80;
const id=v=>typeof v==='string'&&ID.test(v)&&!['constructor','prototype'].includes(v);
const date=v=>typeof v==='string'&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(v)&&Number.isFinite(Date.parse(v))&&new Date(v).toISOString()===v.replace('Z','.000Z');
const windowOk=x=>date(x.starts_at)&&date(x.ends_at)&&Date.parse(x.starts_at)<Date.parse(x.ends_at);
const rewardOk=x=>x&&int(x.gold,0,1000)&&int(x.gems,0,300)&&(x.gold+x.gems)>0;
const reward=x=>({gold:x.gold,gems:x.gems});
const unique=rows=>new Set(rows.map(x=>x.id)).size===rows.length;
function fail(code){throw new Error(code);}
export function validateCatalog(input){
 if(!input||!int(input.version,1,2147483647)||!Array.isArray(input.banners)||!Array.isArray(input.events)||input.banners.length<1||input.banners.length>12||input.events.length>20||!rewardOk(input.login_reward))fail('invalid_catalog');
 const banners=input.banners.map(b=>{
  if(!b||!id(b.id)||!label(b.label)||b.cost!==100||b.pity!==30||b.rarity?.R!==0.7||b.rarity?.SR!==0.25||b.rarity?.SSR!==0.05)fail('invalid_banner');
  if(b.id==='standard'){
   if(b.featured!==undefined||b.starts_at!==undefined||b.ends_at!==undefined)fail('invalid_standard');
   return {...STANDARD};
  }
  if(!windowOk(b)||!SSR.includes(b.featured))fail('invalid_featured');
  return {id:b.id,label:b.label,cost:100,rarity:{...STANDARD.rarity},pity:30,featured:b.featured,featured_share:0.5,starts_at:b.starts_at,ends_at:b.ends_at};
 });
 if(!unique(banners)||banners.filter(b=>b.id==='standard').length!==1)fail('duplicate_or_missing_banner');
 const events=input.events.map(e=>{
  if(!e||!id(e.id)||e.id==='standard'||!label(e.label)||!windowOk(e)||!['wins','pulls','challenge_wins'].includes(e.metric)||!int(e.target,1,50)||!rewardOk(e.reward))fail('invalid_event');
  if(e.metric==='challenge_wins'&&!int(e.stage,1,12))fail('invalid_event_stage');
  return {id:e.id,label:e.label,starts_at:e.starts_at,ends_at:e.ends_at,metric:e.metric,target:e.target,...(e.metric==='challenge_wins'?{stage:e.stage}:{}),reward:reward(e.reward)};
 });
 if(!unique(events))fail('duplicate_event');
 return {version:input.version,banners,events,login_reward:reward(input.login_reward)};
}
function* publishSteps(db,input){
 const catalog=validateCatalog(input);
 (yield* transactionSteps(db,function*(){
  const previous=(yield db.prepare('SELECT version FROM live_catalog WHERE singleton=1').get());
  if(previous&&catalog.version<=previous.version)fail('catalog_version_must_increase');
  for(const [kind,items] of [['banner',catalog.banners],['event',catalog.events]])for(const item of items){
   const fingerprint=digest(JSON.stringify(item));
   const old=(yield db.prepare('SELECT fingerprint FROM live_definitions WHERE kind=? AND id=?').get(kind,item.id));
   if(old&&old.fingerprint!==fingerprint)fail('definition_id_immutable:'+item.id);
   if(!old)(yield db.prepare('INSERT INTO live_definitions VALUES(?,?,?)').run(kind,item.id,fingerprint));
  }
  (yield db.prepare('INSERT INTO live_catalog VALUES(1,?,?) ON CONFLICT(singleton) DO UPDATE SET version=excluded.version,payload=excluded.payload').run(catalog.version,JSON.stringify(catalog)));
 }));
 return catalog;
}
function* loadCatalogSteps(db){
 const row=(yield db.prepare('SELECT payload FROM live_catalog WHERE singleton=1').get());
 return row?JSON.parse(row.payload):null;
}
export const active=(item,now)=>item.id==='standard'||(Date.parse(item.starts_at)<=now&&now<Date.parse(item.ends_at));
export const utcDay=now=>Math.floor(now/86400000);
export function publicCatalog(catalog,now){
 return {...catalog,server_time:now,day:utcDay(now),banners:catalog.banners.filter(b=>active(b,now)),events:catalog.events.filter(e=>active(e,now))};
}
function* readLiveSteps(db,player){
 const row=(yield db.prepare('SELECT state FROM live_players WHERE player_id=?').get(player));
 return row?JSON.parse(row.state):{pity:{},events:{},login_day:-1};
}
function* writeLiveSteps(db,player,state){
 (yield db.prepare('INSERT INTO live_players VALUES(?,?) ON CONFLICT(player_id) DO UPDATE SET state=excluded.state').run(player,JSON.stringify(state)));
}
export const eventState=(state,id)=>Object.hasOwn(state.events,id)?state.events[id]:{count:0,claimed:false};
export function countEvents(catalog,state,operation,result,now){
 const pulls=operation.op==='summon'?1:operation.op==='summon_multi'?10:operation.op==='banner_pull'?operation.count:0;
 const wins=['battle','challenge'].includes(operation.op)?(result.waves||[]).filter(w=>w.outcome==='Vitória').length:0;
 for(const e of catalog.events){
  if(!active(e,now))continue;
  const amount=e.metric==='pulls'?pulls:e.metric==='wins'?wins:(operation.op==='event_battle'&&operation.event===e.id&&result.outcome==='Vitória'?1:0);
  if(amount>0){const current=eventState(state,e.id);state.events[e.id]={...current,count:Math.min(e.target,current.count+amount)};}
 }
}

export function publish(db,...args){return runFlow(db,publishSteps(db,...args));}
export function loadCatalog(db,...args){return runFlow(db,loadCatalogSteps(db,...args));}
export function readLive(db,...args){return runFlow(db,readLiveSteps(db,...args));}
export function writeLive(db,...args){return runFlow(db,writeLiveSteps(db,...args));}
