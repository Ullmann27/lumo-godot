import pathlib,struct,json,hashlib,subprocess
p=pathlib.Path('assets/characters/lumo_facial/Lumo-Facial-Mobile.glb')
with p.open('rb') as f:
 header=f.read(12);n,t=struct.unpack('<II',f.read(8));g=json.loads(f.read(n));n,t=struct.unpack('<II',f.read(8));b=f.read(n)
formats={5120:('b',1),5121:('B',1),5122:('h',2),5123:('H',2),5125:('I',4),5126:('f',4)};widths={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def accessor(i):
 a=g['accessors'][i]
 if 'sparse' in a:raise RuntimeError('Sparse not supported in this narrow reader')
 v=g['bufferViews'][a['bufferView']];fmt,size=formats[a['componentType']];w=widths[a['type']];off=v.get('byteOffset',0)+a.get('byteOffset',0);stride=v.get('byteStride',size*w)
 rows=[struct.unpack_from('<'+fmt*w,b,off+j*stride) for j in range(a['count'])]
 if a.get('normalized'):
  mx={5121:255,5123:65535}.get(a['componentType'])
  if mx is None:raise RuntimeError('Unsupported normalized type')
  rows=[tuple(x/mx for x in row) for row in rows]
 return rows
out={'scope':'Read-only original GLB joint-weight membership; no posed contact or runtime claim','source_commit':subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip(),'path':str(p),'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'meshes':[]}
for node in g['nodes']:
 if 'mesh' not in node or 'skin' not in node:continue
 skin=g['skins'][node['skin']];names=[g['nodes'][j].get('name','') for j in skin['joints']];wanted={name:names.index(name) for name in ['Pelvis','Root','SpineLower']}
 for pi,prim in enumerate(g['meshes'][node['mesh']]['primitives']):
  at=prim['attributes'];jointkeys=sorted(k for k in at if k.startswith('JOINTS_'));rows={k:accessor(at[k]) for k in jointkeys};weights={k:accessor(at['WEIGHTS_'+k.split('_')[1]]) for k in jointkeys};count=len(next(iter(rows.values())));item={'mesh_node':node.get('name'),'primitive':pi,'vertices':count,'joint_sets':jointkeys,'membership':{}}
  for name,idx in wanted.items():
   totals=[sum(weights[k][v][j] for k in jointkeys for j,x in enumerate(rows[k][v]) if x==idx) for v in range(count)]
   item['membership'][name]={'joint_index':idx,'positive_weight_vertices':sum(x>0 for x in totals),'weight_ge_0_42_vertices':sum(x>=.42 for x in totals),'max_weight':max(totals,default=0.0)}
  out['meshes'].append(item)
print(json.dumps(out))
