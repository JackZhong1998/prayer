from pathlib import Path
import re, sys, subprocess
work=Path(sys.argv[1])
path=work/'Tide.usda'
subprocess.run(['usdcat','Model/Tide.usdz','-o',str(path)],check=True)
text=path.read_text()
materials=set()
for block in text.split('def Mesh ')[1:]:
    if 'primvars:displayColor' in block:
        materials.add(re.search(r'rel material:binding = </Tide/Materials/(\w+)>',block)[1])
assert materials
text=re.sub(r'(def Mesh "[^"]+")',r'\1 (prepend apiSchemas = ["MaterialBindingAPI"])',text)
text=text.replace('normal3f inputs:normal = (1, 1, 1)','normal3f inputs:normal = (0, 0, 1)')
for name in materials:
    start=text.index('def Material "'+name+'"')
    end=text.index('\n        }',start)
    block=text[start:end]
    block=block.replace('color3f inputs:diffuseColor = (1, 1, 1)',f'''color3f inputs:diffuseColor.connect = </Tide/Materials/{name}/Fleece.outputs:result>
                float inputs:roughness = 0.91''')
    block+='''
            def Shader "Fleece"
            {
                uniform token info:id = "UsdPrimvarReader_float3"
                string inputs:varname = "displayColor"
                float3 inputs:fallback = (0.35, 0.54, 0.81)
                float3 outputs:result
            }'''
    text=text[:start]+block+text[end:]
path.write_text(text)
subprocess.run(['usdcat','Tide.usda','-o','Tide.usdc'],cwd=work,check=True)
subprocess.run(['usdzip',str(Path('Model/Tide.usdz').resolve()),'Tide.usdc'],cwd=work,check=True)
