"""Inspect native artifacts without executing the game."""
import re,struct
from pathlib import Path
def dex_classes(data):
 if not data.startswith(b'dex\n') or struct.unpack_from('<I',data,40)[0]!=0x12345678:
  raise RuntimeError('Expected a little-endian DEX file')
 strings_count,strings=struct.unpack_from('<II',data,56)
 types_count,types=struct.unpack_from('<II',data,64)
 count,classes=struct.unpack_from('<II',data,96)
 result=set()
 for i in range(count):
  type_index=struct.unpack_from('<I',data,classes+i*32)[0]
  if type_index>=types_count:raise RuntimeError('Invalid DEX class type index')
  string_index=struct.unpack_from('<I',data,types+type_index*4)[0]
  if string_index>=strings_count:raise RuntimeError('Invalid DEX class string index')
  offset=struct.unpack_from('<I',data,strings+string_index*4)[0]
  for _ in range(5):
   first=data[offset];offset+=1
   if first<128:break
  else:raise RuntimeError('Invalid DEX string length')
  end=data.index(0,offset)
  result.add(data[offset:end].decode('utf-8',errors='replace'))
 return result
def elf_info(data):
 if data[:4]!=b'\x7fELF' or data[5]!=1:raise RuntimeError('Expected little-endian ELF')
 wide=data[4]==2;phoff=struct.unpack_from('<Q' if wide else '<I',data,32 if wide else 28)[0];size,count=struct.unpack_from('<HH',data,54 if wide else 42)
 aligns=[]
 for i in range(count):
  pos=phoff+i*size
  if struct.unpack_from('<I',data,pos)[0]==1:aligns.append(struct.unpack_from('<Q' if wide else '<I',data,pos+(48 if wide else 28))[0])
 return {'class':data[4],'machine':struct.unpack_from('<H',data,18)[0],'load_alignments':aligns}
def lime_symbols(source,binary,android):
 names=set(re.findall(r'function\s+(lime_[A-Za-z0-9_]+)\(',Path(source).read_text()))
 if not android:names={n for n in names if not n.startswith('lime_jni_')}
 data=binary if isinstance(binary,bytes) else Path(binary).read_bytes();missing=sorted(n for n in names if n.encode() not in data)
 if missing:raise RuntimeError('Missing Lime ABI symbols: '+', '.join(missing))
 return {'expected_symbols':len(names),'missing_symbols':missing}
