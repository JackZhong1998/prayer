# Face coordinates are in metres, based on a 737 px/m unrolled portrait.
# The jaw transitions from a rounded cheek to a short, tapered chin.
def skull(y):
 k=sqrt(max(0,1-(y/.146)**2))
 w=.129*k
 if y<-.056:
  u=clamp((-y-.056)/.09)
  w=.119*(1-u**1.72)**.88
 # Fit anterior depth separately from the posterior cranium.
 d=.129*k
 if y>=-.042:return w,d,0
 q=clamp((-y-.042)/.104)
 anterior=interp([.12355,.1215,.118,.115,.1125,.109,.105,.096,.074],q)
 return w,d,anterior-d
def relief(x,y):
 return .012*ga(x/.010)*ga((y+.05)/.014)+.004*ga(x/.014)*ga((y+.032)/.029)-.002*ga((abs(x)-.059)/.038)*ga((y+.021)/.026)
def skinZ(x,y):
 r,d,o=skull(y)
 return o+d*sqrt(max(0,1-(x/max(.00001,r))**2)) + relief(x,y)
def face(t,a):
 y=.146*cos(pi*t);w,d,o=skull(y);x=w*sin(a)
 return x,y,o+d*cos(a)+relief(x,y)*smooth(cos(a)*4)
def complexion(t,a):
 x,y,z=face(t,a)
 cheek=ga((abs(x)-.071)/.033)*ga((y+.054)/.025)
 eyeShade=ga((abs(x)-.061)/.034)*ga((y-.001)/.018)
 c=mix(rgb(0xffe1d6),rgb(0xff9398),.51*cheek+.19*eyeShade+.22*ga(x/.019)*ga((y+.053)/.017))
 c=mix(c,rgb(0xd28784),.27*smooth((abs(sin(a))-.6)*2.5)+.12*smooth((y-.004)*25))
 c=mix(c,rgb(0xad6862),.5*smooth((abs(sin(a))-.97)/.03)*smooth((-y-.059)/.045))
 return c*(1-.066*smooth((-y-.118)*38))
grid('head','Porcelain',112,160,face,complexion,kind='Portrait')
oval('head','Occiput',(0,.026,-.042),(.157,.163,.149),0x393e64)
def line(par,label,path,radii,c):
 ribbon(par,label,path,radii,c,.46,7,8,axis=(0,1,0),kind='Portrait')
def dot(par,center,w,h,c,angle=0):
 def disk(t,a):
  x=w*sin(a)*t;y=h*cos(a)*t
  return V(center)+V((x*cos(angle)-y*sin(angle),x*sin(angle)+y*cos(angle),.00024*(1-t*t)))
 grid(par,'Gleam',4,22,disk,c,kind='Portrait')
# Inset nose highlight and the small warm shadow under it.
for x,y,w,h,c in [(-.001,-.053,.0016,.0034,0xe49a91),(-.002,-.047,.0038,.0032,0xfffdf0),(-.0038,-.048,.0024,.0034,0xfffcf0)]:
 dot('head',(x,y,skinZ(x,y)+.00084),w,h,c,-.38)
for i,s in enumerate([-1,1]):
 eye='eye'+str(i);brow='brow'+str(i)
 cx=s*.057;cy=-.021;cz=.11354
 joint(eye,'head',(cx,cy,cz));joint(brow,'head',(cx,.026,.11273))
 def ep(x,y,d):
  return x,y,skinZ(cx+x,cy+y)-cz+d
 def lid(v):
  k=max(0,1-v*v)
  return -.0038*v+.020*k**.72-.0025,-.0038*v-.017*k**.57-.0025
 def sclera(t,u):
  v=2*u-1;x=.032*s*v
  top,low=lid(v);y=mix(top,low,t)
  return ep(x,y,.00082+.0021*(1-v*v)*sin(pi*t))
 grid(eye,'Sclera',22,54,sclera,lambda t,u:mix(rgb(0xfff5f4),rgb(0xafa0b6),.82*ga(t/.34)+.12*u),False,kind='Portrait')
 # The iris stops at both eyelids, including the slant at the outer canthus.
 def iris(t,u):
  x=.0189*(u*2-1)-.0028*s
  h=.024*sqrt(max(0,1-(2*u-1)**2))
  top,low=lid(x*s/.032)
  y=mix(min(top+.0005,h),max(low,-h),t)
  return ep(x,y,.00355+.0015*(1-(2*u-1)**2)*sin(pi*t))
 def enamel(t,u):
  x,y,z=iris(t,u);a=(x+.0028*s)/.0189;b=y/.024
  r=hypot(a,b);q=atan2(b,a)
  c=mix(rgb(0x343264),rgb(0x7498d7),smooth((.56-b)/.98))
  c=mix(c,rgb(0xb9e5ff),smooth((-b-.16)/.59)*.92)
  c*=.9+.11*cos(31*q+3*r)+.062*sin(67*q-r*4)
  c=mix(c,rgb(0xffe2b6),ga((a+.02)/.44)*ga((b+.54)/.39)*.94)
  c=mix(c,rgb(0x35345c),smooth((r-.78)/.21)*.97)
  c=mix(c,rgb(0x30223e),.66*smooth((b-.26)/.47))
  c=mix(c,rgb(0x39293f),smooth((1-hypot((a+.016)/.246,(b-.12)/.433))/.23)*.96)
  return c
 grid(eye,'Iris',68,80,iris,enamel,False,kind='Portrait')
 for x,y,w,h,col in [(-.004,.012,.00265,.0031,0xfff8e5),(.005,.009,.0018,.0014,0xc2cffc),(-.011,-.006,.0018,.0032,0xc8edff),(.011,-.01,.0013,.0015,0xfff8ea),(-.007,.009,.00074,.0008,0xffffff)]:
  dot(eye,ep(x,y,.0058),w,h,col,-.22)
 def trace(label,pts,width,c,d=.0056):
  line(eye,label,[ep(s*x*.001,y*.001,d) for x,y in pts],[r*.001 for r in width],c)
 trace('Upper lid',[(-32,1),(-25,10),(-13,16),(0,18),(13,15),(26,9),(33,1),(39,-1),(44,1)],[.25,1.3,2.5,3.45,3.8,4.4,4,1.9,.1],0x381c2a)
 trace('Outer lash',[ (24,9),(31,4),(32,-6),(28,-13)],[2.2,4.1,2,.12],0x612d32)
 trace('Lower lid', [(-16,-15),(-4,-18.8),(8,-20.1),(17,-19.8),(21,-20.4)],[.08,.74,.86,.62,.08],0xa75c58,.0044)
 trace('Crease',[(-32,9),(-19,19),(-6,23),(8,24)],[.1,.94,.89,.09],0xb66c5a,.001)
 trace('Eyelid light',[(-30,5),(-16,15),(-3,19)],[.1,.68,.05],0xffdfc8)
 for x,y,l in [(2,19,4),(17,14,7),(28,8,8),(34,1,10)]:
  trace('Lash',[(x-3,y-2),(x,y),(x+l,y+4)],[1.1,1.38,.055],0x3a1c2a)
 line(brow,'Brow',[(s*x,y,skinZ(cx+s*x,.026+y)-.11273+.0014) for x,y in [(-.036,.005),(-.015,.012),(.001,.012),(.019,.006),(.036,-.005)]],[.0002,.0021,.0023,.0014,.0001],0x51405b)
 for j in range(9):
  x=s*(.048+j*.0042);h=.0075*ga((j-4)/4)
  pts=[(x+.002*u,-.055+u*h) for u in [-1,0,1]]
  line('head','Flush',[(a,b,skinZ(a,b)+.0004) for a,b in pts],[.00004,.00046,.00003],0xfa9a97)
