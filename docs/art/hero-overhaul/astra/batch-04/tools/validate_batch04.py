"""Verify the persisted layer pack against the Batch 03 combat base."""
import argparse, hashlib, json
from pathlib import Path
from PIL import Image
import numpy as np
p=argparse.ArgumentParser();p.add_argument('--preflight',type=Path,default=Path(__file__).resolve().parents[2]/'batch-03-preflight');args=p.parse_args()
root=Path(__file__).resolve().parents[1];m=json.loads((root/'assembly_manifest.json').read_text());source=args.preflight/'normalized/astra_combat_base.png'
def sha(f): return hashlib.sha256(f.read_bytes()).hexdigest()
assert sha(source)==m['source_sha256'],'source hash mismatch'
canvas=Image.new('RGBA',tuple(m['canvas_px']));ids=set();zs=set();bones={b['id']:b for b in m['bones']}
for b in bones.values():
 assert b['parent'] is None or b['parent'] in bones
 parent=bones[b['parent']]['global_px'] if b['parent'] else [0,0]
 assert [x-y for x,y in zip(b['global_px'],parent)]==b['parent_offset_px']
for layer in sorted(m['layers'],key=lambda x:x['z_index']):
 assert layer['id'] not in ids and layer['z_index'] not in zs;ids.add(layer['id']);zs.add(layer['z_index']);assert layer['bone'] in bones
 f=root/layer['file'];assert sha(f)==layer['sha256'];im=Image.open(f);assert im.mode=='RGBA' and list(im.size)==layer['size_px']
 x,y=layer['origin_px'];assert 0<=x and 0<=y and x+im.width<=canvas.width and y+im.height<=canvas.height
 assert [x+y for x,y in zip(layer['origin_px'],layer['pivot_local_px'])]==layer['pivot_global_px']
 canvas.alpha_composite(im,(x,y))
a=np.asarray(Image.open(source).convert('RGBA'));b=np.asarray(canvas);mask=a[:,:,3]>0
assert np.array_equal(a[:,:,3],b[:,:,3]),'alpha mismatch';assert np.array_equal(a[mask],b[mask]),'visible pixel mismatch'
assert sha(root/m['weapon']['file'])==m['weapon']['sha256'];assert m['weapon']['socket'] in bones
atlas=json.loads((root/'references/atlas_semantic_index.json').read_text());assert len(atlas)==85
for item in atlas: assert sha(args.preflight/'candidates/anatomical_atlas'/item['candidate'])==item['sha256']
print(f'PASS: {len(ids)} layers, {len(bones)} bones, independent sword, {len(atlas)} candidate hashes, exact rest-pose reconstruction')
print('BLOCKED: residual layer, approximate pivots, provisional underlaps, hidden anatomy, motion QA, mesh and Godot validation')
