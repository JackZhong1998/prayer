# Tapered jaw, shallow midface, and continuous cheek shading.
def skull(y):
 k=sqrt(max(0,1-(y/.145)**2))
 return .13*k*(1-.42*smooth((-y-.055)/.096)),.128*k,.064*smooth((-y-.059)/.086)
def skinZ(x,y):
 r,d,o=skull(y)
 return o+d*sqrt(max(0,1-(x/max(.0001,r))**2))+.006*ga(x/.011)*ga((y+.05)/.016)
def face(t,a):
 y=.145*cos(pi*t);w,d,o=skull(y);x=w*sin(a)
 return x,y,o+d*cos(a)+.006*ga(x/.011)*ga((y+.05)/.016)
def complexion(t,a):
 x,y,z=face(t,a)
 blush=ga((abs(x)-.071)/.032)*ga((y+.05)/.021)
 return mix(rgb(0xffdccc),rgb(0xff8290),.42*blush+.08*ga((y+.13)/.018))
grid('head','Jaw • sculpt',70,96,face,complexion)
oval('head','Occiput',(0,.026,-.042),(.157,.163,.149),0x393e64)
# Painted irises sit inside curved sclerae, with individually modelled lid edges.
for i,s in enumerate([-1,1]):
 eye='eye'+str(i);brow='brow'+str(i)
 cx=s*.057;cy=-.021;cz=skinZ(cx,cy)
 joint(eye,'head',(cx,cy,cz));joint(brow,'head',(cx,.026,skinZ(cx,.026)))
 def sclera(t,u):
  v=2*u-1;x=.036*v
  y=.001*s*v+(.0215-.038*t)*max(0,1-v*v)**.66-.002
  z=skinZ(cx+x,cy+y)-cz+.0012+.003*(1-v*v)*sin(t*pi)
  return (x,y,z)
 grid(eye,'Sclera',16,36,sclera,lambda t,u:mix(rgb(0xfff6fa),rgb(0xaba0c1),.74*ga(t/.27)),False)
 def pupil(t,a):
  x=.019*t*sin(a)-.0038*s;y=.022*t*cos(a)+.003
  y=max(-.0162,min(.017,y))
  return x,y,skinZ(cx+x,cy+y)-cz+.005+.002*(1-t*t)
 def enamel(t,a):
  x,y,z=pupil(t,a)
  base=mix(rgb(0x241637),rgb(0xa2ddff),smooth((.009-y)/.026))
  c=mix(base,rgb(0x302647),smooth((t-.79)*5))
  c=mix(c,rgb(0x292046),smooth((.49-t)/.18)*.78)
  c+=rgb(0x564e7d)*ga((t-.67)/.2)*(.5+.48*sin(a*33))
  c+=rgb(0xb9cafd)*ga((t-.72)/.093)*ga((y+.012)/.009)*(.44+.39*sin(17*a))
  c+=rgb(0xb595d7)*ga((x+.011)/.004)*ga((y-.004)/.005)*.48
  return c*(.71+.29*smooth((.015-y)/.009))
 grid(eye,'Iris • indigo',20,58,pupil,enamel,rev=True)
 for x,y,r in [(-.01,.009,.0032),(.009,-.008,.0017),(.002,-.011,.0012),(-.005,.012,.0012),(.011,.005,.00095),(-.011,-.006,.0011)]:
  oval(eye,'Catchlight',(x,y,skinZ(cx+x,cy+y)-cz+.007),(r,r*1.08,.001),0xfffaff)
 def eyePoint(x,y,d):return (x,y,skinZ(cx+x,cy+y)-cz+d)
 ribbon(eye,'Upper lash',[eyePoint(s*x,y,.006) for x,y in [(-.036,-.004),(-.025,.009),(-.006,.0175),(.014,.017),(.03,.011),(.045,.014)]],[.0003,.0019,.0034,.0043,.0041,.00012],0x381f35,.58,axis=(0,1,0))
 ribbon(eye,'Lower lash',[eyePoint(s*x,y,.003) for x,y in [(.036,.01),(.034,-.004),(.026,-.012),(.011,-.018)]],[.002,.0013,.0007,.0002],0x713944,.58,axis=(0,1,0))
 for j in range(3):
  x=.018+.006*j;y=.017-.002*j
  ribbon(eye,'Lash',[eyePoint(s*x,y,.005),eyePoint(s*(x+.008),y+.008,.004)],[.0013,.00012],dark)
 ribbon(brow,'Brow',[(s*x,y,skinZ(cx+s*x,.026+y)-skinZ(cx,.026)+.0015) for x,y in [(-.031,-.005),(-.012,.003),(.008,.005),(.034,0)]],[.0003,.0019,.0016,.0002],0x503352,.62,axis=(0,1,0))
 for j in range(6):
  x=s*(.052+j*.005)
  ribbon('head','Blush hatch',[(x,-.046,skinZ(x,-.046)+.0005),(x-.002,-.057,skinZ(x-.002,-.057)+.0006)],[.00042,.00015],0xf59992)
 ribbon('head','Ear fin',[(s*.11,.02,-.008),(s*.181,-.015,-.036),(s*.258,-.04,-.048)],[.046,.036,.001],0x34375f,.44,axis=(0,1,0))
 for j in range(5):
  x=.147+.016*j
  ribbon('head','Ear down',[(s*x,-.022-.004*j,-.034),(s*(x+.03),-.04-.001*j,-.036),(s*(x+.035),-.046,-.038)],[.012,.011,.0003],0xd2c9df,.48,axis=(1,0,0))
oval('head','Nose highlight',(-.003,-.048,.127),(.003,.002,.002),0xfff4e4)
# Guides are traced in reference pixels. Map each lock onto the skull at its own depth.
def fringe(left,right,depth,layer):
 L=list(map(V,left));R=list(map(V,right))
 def uv(t,u):
  x,y=interp(L,t).lerp(interp(R,t),u)
  return x+267,y+13
 def surf(t,u):
  a,b=uv(t,u);a-=463;b-=239
  x=(a*.951-b*.31)/737;y=(-a*.31-b*.951)/737-.021-.013*t*t
  z=.163*sqrt(max(.035,1-(x/.17)**2-((y-.022)/.178)**2))+.006*sin(pi*u)+depth
  return x,y,z
 grid('head',layer,36,16,surf,white,False,uv)
 for u in [0,1]:
  ribbon('head','Ink edge',[surf(t/18,u) for t in range(19)],[.00092]*17+[.00065,.00012],0x2c2344,.55,3,6)
fringe([(161,91),(198,128),(240,179),(263,199)],[(166,88),(219,114),(254,158),(263,199)],.001,'Right sweep')
fringe([(165,91),(212,116),(256,178),(263,225),(248,235)],[(176,80),(254,102),(289,166),(279,222),(248,235)],.004,'Temple')
fringe([(174,83),(246,116),(278,181),(274,227),(258,244)],[(185,78),(262,104),(299,171),(293,218),(258,244)],-.005,'Outer curl')
fringe([(155,90),(121,127),(105,191),(117,246),(146,270)],[(160,93),(138,135),(124,192),(128,246),(146,270)],.009,'Left temple')
fringe([(151,90),(104,121),(78,192),(89,248),(143,277)],[(153,93),(125,126),(103,194),(111,251),(143,277)],.003,'Left curl')
fringe([(163,88),(132,131),(146,197),(169,217)],[(166,90),(158,133),(166,188),(169,217)],.009,'Lock A')
fringe([(161,91),(145,140),(158,195),(180,215)],[(164,91),(174,139),(184,187),(180,215)],.014,'Lock B')
fringe([(162,90),(151,137),(164,186),(211,207)],[(164,90),(187,134),(191,183),(211,207)],.014,'Lock C')
fringe([(166,90),(181,121),(194,160),(195,202)],[(168,90),(198,127),(207,169),(195,202)],.009,'Lock D')
for s in [-1,1]:
 for j in range(4):
  hair('head',[(s*.054,.157,.018),(s*(.127+.006*j),.1,.04),(s*(.151+.004*j),-.006,.029),(s*(.128+.006*j),-.08,.056),(s*(.064+.012*j),-.083-.008*j,.122)],[.019,.026,.018,.008,.0002],j)
 for j in range(3):
  hair('head',[(s*.144,.025,.006),(s*(.132+j*.012),-.108,.049),(s*(.088+j*.012),-.161,.112),(s*(.12+j*.007),-.216,.145),(s*(.083+j*.014),-.244,.159)],[.014,.014,.011,.009,.0003],1+j)
# Thin, loose tips break the contour of the main locks.
for i,pts in enumerate([
 [(-.035,.148,.105),(-.064,.102,.136),(-.057,.021,.155),(-.035,-.008,.161),(-.011,-.015,.16)],
 [(-.031,.151,.11),(-.035,.082,.169),(-.013,.025,.176),(.017,-.006,.17),(.035,-.009,.162)],
 [(-.046,.147,.113),(-.091,.101,.115),(-.109,.03,.132),(-.098,-.043,.13),(-.074,-.069,.122)],
 [(.006,.159,.107),(.078,.112,.128),(.111,.05,.124),(.111,-.021,.122),(.089,-.064,.132)],
 [(-.095,.126,.074),(-.146,.072,.082),(-.171,.017,.065),(-.196,-.002,.06),(-.21,.007,.054)],
 [(.133,.061,.061),(.148,-.006,.053),(.128,-.068,.084),(.098,-.084,.11),(.077,-.08,.117)]]):
 ribbon('head','Wisp',pts,[.0027,.0024,.0019,.0011,.0002],0x373454,.52,8,8)
