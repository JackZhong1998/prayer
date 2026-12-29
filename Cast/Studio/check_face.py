"""Check joint-dependent morph data exported by Blender, using standard Python."""
import struct
from pathlib import Path
from math import isfinite
from collections import Counter
morphs=Counter()
with (Path(__file__).resolve().parents[2]/'Tide'/'Lan.meshbin').open('rb') as f:
    signature,n=struct.unpack('<4sI',f.read(8))
    assert signature==b'TID2'
    for _ in range(n):
        key,mat,stride,nv,ni=struct.unpack('<16sIIII',f.read(32))
        key=key.rstrip(b'\0').decode()
        assert stride in (12,15,18) and mat in (0,1,2)
        data=f.read(nv*stride*4)
        assert len(data)==nv*stride*4
        if stride>=15:
            assert key in ('eye0','eye1','mouth','hips','train')
            changes=0
            freed=0
            for row in struct.iter_unpack('<%df'%stride,data):
                assert all(map(isfinite,row))
                changes+=row[:3]!=row[12:15]
                if stride==18:freed+=row[:3]!=row[15:]
            if key=='hips':assert freed>0
            assert changes>0
            morphs[key]+=changes
        indices=f.read(ni*4)
        assert len(indices)==ni*4 and ni%3==0
        assert max(i[0] for i in struct.iter_unpack('<I',indices))<nv
    assert f.read()==b''
assert set(morphs)=={'eye0','eye1','mouth','hips','train'}
print('Verified morph vertices', dict(morphs))
