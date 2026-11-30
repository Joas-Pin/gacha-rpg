import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { basename } from 'node:path';
const tables = [
  'accounts','arena_matches','arena_ratings','friends','guild_daily',
  'guild_members','guild_requests','guilds','live_catalog','live_definitions',
  'live_players','players','rate_windows','receipt_tombstones','receipts',
  'refresh_tokens','sessions','social_blocks','social_profiles','social_reports',
].sort();
function read(path) {
  let data;
  try {
    data = JSON.parse(readFileSync(path,'utf8'));
  } catch {
    throw Error('invalid_manifest_json:' + basename(path));
  }
  assert.equal(data?.ok,true,'manifest must indicate success');
  assert.equal(data.source_schema,6,'unexpected source schema');
  assert.equal(data.tables,20,'unexpected table count');
  assert.deepEqual(Object.keys(data.manifest).sort(),tables,'unexpected manifest tables');
  for (const name of tables) {
    const item=data.manifest[name];
    assert.ok(Number.isSafeInteger(item.rows)&&item.rows>=0,'invalid row count:'+name);
    assert.ok(typeof item.sha256==='string'&&/^[a-f0-9]{64}$/.test(item.sha256),'invalid digest:'+name);
  }
  return data;
}
const [left,right]=process.argv.slice(2);
if(!left||!right)throw Error('usage: compare_scale_manifests.mjs LEFT RIGHT');
const a=read(left),b=read(right);
for(const name of tables){
  assert.equal(a.manifest[name].rows,b.manifest[name].rows,'row count mismatch:'+name);
  assert.equal(a.manifest[name].sha256,b.manifest[name].sha256,'digest mismatch:'+name);
}
assert.deepEqual(a,b,'manifest metadata mismatch');
console.log('Verified all 20 table manifests: '+basename(right));
