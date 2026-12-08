"""Generate semantic material variants without moving gun vertices or changing animation nodes."""
from pathlib import Path
import struct,json
ROOT=Path(__file__).resolve().parents[1]
def generate(name):
 src=ROOT/'assets/dungeon_props'/f'{name}.glb';b=src.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);data=bytearray(b[28+n:])
 def acc(i):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];c={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']];f={5126:'f',5123:'H',5125:'I'}[a['componentType']];stride=v.get('byteStride',struct.calcsize(f)*c);off=v.get('byteOffset',0)+a.get('byteOffset',0);return [struct.unpack_from('<'+f*c,data,off+k*stride) for k in range(a['count'])]
 pr=j['meshes'][0]['primitives'][0];pos=acc(pr['attributes']['POSITION']);indices=[x[0] for x in acc(pr['indices'])];parent=list(range(len(pos)));seen={}
 def find(x):
  while parent[x]!=x:parent[x]=parent[parent[x]];x=parent[x]
  return x
 def union(a,b):parent[find(a)]=find(b)
 for i,p in enumerate(pos):
  key=tuple(round(v,5) for v in p)
  if key in seen:union(i,seen[key])
  seen[key]=i
 for i in range(0,len(indices),3):union(indices[i],indices[i+1]);union(indices[i],indices[i+2])
 components={}
 for i in range(len(pos)):components.setdefault(find(i),len(components))
 # Order follows stable component order in original meshes. Each complete component gets one material.
 assert len(components) == (17 if name == "pistol" else 26), "Source topology changed; review material regions before generating"
 wood={8,9,10,11,12} if name=='pistol' else {12,13,14,15,16,17,20,21,25}
 brass={1,13} if name=='pistol' else {11,19,22}
 groups=[[],[],[]]
 for i in range(0,len(indices),3):
  tri=indices[i:i+3];c=components[find(tri[0])];groups[1 if c in wood else 2 if c in brass else 0].extend(tri)
 offset=len(j.get('materials',[]))
 for label,color,metal in [('steel',[.54,.56,.60,1],.65),('wood',[.58,.38,.21,1],0),('brass',[.72,.51,.20,1],.65)]:
  j.setdefault('materials',[]).append({'name':label,'pbrMetallicRoughness':{'baseColorFactor':color,'metallicFactor':metal,'roughnessFactor':.48 if metal else .88}})
 primitives=[]
 for i,group in enumerate(groups):
  if not group:continue
  while len(data)%4:data.append(0)
  off=len(data);data.extend(struct.pack('<'+'I'*len(group),*group));view=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':4*len(group),'target':34963});index=len(j['accessors']);j['accessors'].append({'bufferView':view,'componentType':5125,'count':len(group),'type':'SCALAR'});primitives.append({'attributes':pr['attributes'],'indices':index,'material':offset+i,'mode':4})
 j['meshes'][0]['primitives']=primitives;j['buffers'][0]['byteLength']=len(data)
 raw=json.dumps(j,separators=(',',':')).encode();raw+=b' '*((-len(raw))%4);data+=b'\0'*((-len(data))%4)
 output=struct.pack('<III',0x46546c67,2,12+8+len(raw)+8+len(data))+struct.pack('<II',len(raw),0x4e4f534a)+raw+struct.pack('<II',len(data),0x004e4942)+data
 dest=src.with_name(name+'_art.glb');dest.write_bytes(output);print(dest.name,len(output),'bytes; original geometry preserved')
if __name__=='__main__':
 for name in ['pistol','rifle']:generate(name)
