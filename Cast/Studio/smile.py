joint('mouth','head',(0,-.083,.115))
def smile(t,u):
 v=2*u-1
 x=.0222*v;y=.004-.005*v*v-.0308*t*max(0,1-v*v)**.54
 return x,y,skinZ(x,y-.083)-.115+.0012
def lipColor(t,u):
 x,y,z=smile(t,u)
 c=mix(rgb(0x943b43),rgb(0xf78e88),smooth(t*2.3))
 c=mix(c,rgb(0xffaba0),.84*smooth((t-.258-1.07*(u-.57)**2)*32))
 c=mix(c,rgb(0x892b35),.79*smooth((.075-abs(u-.5+0.45))/.045)*ga((t-.3)/.36))
 if t<.112 and .14<u<.81:return rgb(0xfff6ee)
 return c
grid('mouth','Smile',48,68,smile,lipColor,False,kind='Portrait')
for t in [0,1]:
 pts=[V(smile(t,j/24))+V((0,0,.00041)) for j in range(25)]
 line('mouth','Vermilion',pts,[.00094 if t==0 else .00052]*25,0x843137 if not t else 0xdf736c)
joint('grin','head',(0,-.083,.115))
line('grin','Lip',[(x,y,skinZ(x,y-.083)-.1135) for x,y in [(-.019,.003),(-.006,-.003),(.004,-.004),(.021,.003)]],[.0002,.001,.001,.0002],0xa34a48)

# Key each face part in its own joint space. Eyelid arcs and lip edges
# follow the cheek surface even when the head is viewed in profile.
for part in list(sc.objects):
 if part.type!='MESH' or not part.parent:continue
 par=part.parent.name
 if par not in ('eye0','eye1','mouth'):continue
 part.shape_key_add(name='Rest')
 key=part.shape_key_add(name='Closed' if par!='mouth' else 'Soft smile')
 x0,y0,z0=part.parent.location.x,part.parent.location.z,-part.parent.location.y
 for v in key.data:
  x,negz,y=v.co
  if par=='mouth':
   newY=.0045*(x/.0222)**2-.003+y*.045
   lift=.00036 if part.name.startswith('Smile') else .00097
  else:
   v0=x*(1 if par=='eye1' else -1)/.032
   newY=-.009+.008*v0*v0-.003*v0
   lift=-.001
   if part.name.startswith(('Upper lid','Lash','Outer lash')):
    newY+=.28*(y-lid(v0)[0])
    lift=.002
   elif part.name.startswith('Crease'):
    newY+=.005
    lift=.00048
   else:
    newY+=.015*y
  v.co=xyz((x,newY,skinZ(x+x0,newY+y0)-z0+lift))
