import sys,re,struct,zlib,subprocess
from pathlib import Path
work=Path(sys.argv[1])
# Two colour ramps for the pile sampled with indexed UV coordinates.
def chunk(tag,b):
    return struct.pack('>I',len(b))+tag+b+struct.pack('>I',zlib.crc32(tag+b))
def srgb(c):
    return round(255*min(1,max(0,1.055*c**(1/2.4)-0.055)))
def strip(base):
    return b'\0'+bytes(srgb(x/255*1.55*c) for x in range(256) for c in base)
pixels=(strip([.35,.54,.81])*128+strip([1,.84,.66])*128)
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',256,256,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(pixels))+chunk(b'IEND',b'')
(work/'Pile.png').write_bytes(png)
def uv(item):
    r,g,b=map(float,item.split(','))
    if b>r: return '(%.5f, 0.75)'%(b/(1.55*.81))
    return '(%.5f, 0.25)'%(r/1.55)
with (work/'Tide.usda').open() as src,(work/'Mapped.usda').open('w') as out:
    for line in src:
        if 'primvars:displayColor' in line:
            values=re.findall(r'\(([^()]*)\)',line)
            line='texCoord2f[] primvars:st = ['+', '.join(map(uv,values))+'] (\n'
        if 'UsdPrimvarReader_float3' in line:
            line='''uniform token info:id = "UsdUVTexture"
                asset inputs:file = @Pile.png@
                token inputs:sourceColorSpace = "sRGB"
                float2 inputs:st.connect = </Tide/Materials/NAME/Coords.outputs:result>
                float3 outputs:rgb
            }
            def Shader "Coords"
            {
                uniform token info:id = "UsdPrimvarReader_float2"
                string inputs:varname = "st"
                float2 outputs:result
'''.replace('NAME',mat)
        if 'def Material "' in line: mat=line.split('"')[1]
        if 'inputs:varname = "displayColor"' in line or 'float3 inputs:fallback' in line or 'float3 outputs:result' in line: continue
        line=line.replace('Fleece.outputs:result','Fleece.outputs:rgb')
        out.write(line)
subprocess.run(['usdcat','Mapped.usda','-o','Tide.usdc'],cwd=work,check=True)
subprocess.run(['usdzip',str(Path('Model/Tide.usdz').resolve()),'Tide.usdc','Pile.png'],cwd=work,check=True)
