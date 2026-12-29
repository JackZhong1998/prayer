skin=0xffcfbc;dark=0x26213e;dress=0x36335a;white=0xffecec;gold=0xf1b373
joint('hips',None,(0,.86,0),(0,-.17,0));joint('torso','hips',(0,0,0),(0,-.09,.045));joint('head','torso',(0,.59,.008),(0,.18,.22));joint('train','torso',(0,.52,-.065));joint('tail','hips',(0,.04,-.13))
def face(t,a):
 y=.145*cos(t*pi);x=.134*sin(t*pi)*(1+min(0,y+.038)*3.1)*sin(a)
 return (x,y,.129*sin(t*pi)*cos(a)+.009*ga(x/.016)*ga((y+.052)/.018))
def cheek(t,a):
 x,y,z=face(t,a);return mix(rgb(0xffd7c6),rgb(0xff8b92),.49*ga((abs(x)-.072)/.035)*ga((y+.051)/.022))
grid('head','Cheeks',50,80,face,cheek)
oval('head','Crown',(0,.031,-.04),(.16,.162,.139),0x303359)
def bow(par,p,r,c):
 for s in [-1,1]:
  ribbon(par,'Ribbon loop',[V(p)+V((s*x*r,y*r,z*r)) for x,y,z in [(0,0,0),(.64,.2,.12),(.93,.18,0),(.70,.1,-.13),(0,0,0)]],[.11*r,.41*r,.36*r,.27*r,.13*r],c,.35,axis=(0,1,0))
  ribbon(par,'Ribbon end',[V(p)+V((s*x*r,y*r,z*r)) for x,y,z in [(0,0,0),(.32,-.61,0),(.72,-1.18,.18)]],[.15*r,.19*r,.23*r],c,.17)
 oval(par,'Clasp',p,(r*.19,r*.21,r*.24),gold)
 oval(par,'Sapphire',V(p)+V((0,0,r*.15)),(r*.145,r*.15,r*.13),0x4563ae)
def hair(par,pts,width,phase=0,dep=.47):
 def tint(t,a):
  light=ga((t-.28-.04*cos(a)-.018*sin(phase))/.045)
  c=mix(rgb(0x35365e),rgb(0x91b7e0),.85*smooth((t-.44)/.55))
  c=mix(c,rgb(0x94a9eb),light*.42+.07*sin(a)**2)
  return c*(.66+.38*abs(sin(a))+.05*cos(9*a+phase)+.04*sin(a*18+t*5))
 ribbon(par,'Indigo • strand',pts,width,tint,dep,7,20)
for i,s in enumerate([-1,1]):
 eye='eye'+str(i);brow='brow'+str(i)
 joint(eye,'head',(s*.058,-.023,.115),(0,s*.435,0))
 joint(brow,'head',(s*.058,.022,.118),(0,s*.435,0))
 def ocular(t,u):
  x=(u-.5)*.085;y=(.5-t)*.051*sqrt(max(.001,1-(2*u-1)**2))+.005*(2*u-1)**2
  return (x,y,.003-(x*x+y*y)*3.9+y*.16)
 def iris(t,u):
  x,y,z=ocular(t,u)
  return (505+x*650-y*182,223-y*650-x*182) if s>0 else (421+x*612-y*206,251-y*612-x*206)
 grid(eye,'Painted lashes and iris',15,28,ocular,white,False,iris)
 ribbon(brow,'Eyebrow',[(-s*.035,0,0),(0,.009,.005),(s*.027,.007,.003)],[.0006,.0023,.0003],0x5a3549)
 for j in range(3):
  x=s*(.055+j*.008)
  ribbon('head','Flush',[(x,-.049,.111-j*.004),(x-.003,-.056,.11-j*.004)],[.0007,.0003],0xfe9493)
 ribbon('head','Ear fin',[(s*.11,.02,-.008),(s*.181,-.015,-.036),(s*.258,-.04,-.048)],[.046,.036,.001],0x34375f,.44,axis=(0,1,0))
 ribbon('head','Ear down',[(s*.122,-.016,0),(s*.18,-.038,-.023),(s*.252,-.041,-.046)],[.018,.011,.0005],0xd2c9df,.48,axis=(0,1,0))
 for j in range(3):
  hair('head',[(s*.035,.167,.038),(s*(.116+j*.014),.094,.069),(s*(.129+j*.012),-.015,.079-j*.014),(s*(.104+j*.017),-.081,.104-j*.023),(s*(.066+j*.022),-.094-j*.028,.12-j*.015)],[.028,.036,.026,.011,.0003],j)
 hair('head',[(s*.144,.025,.024),(s*.138,-.103,.051),(s*.092,-.159,.106),(s*.12,-.217,.135),(s*.085,-.235,.159)],[.019,.023,.021,.013,.0003],1)
for j in range(7):
 x=(j-3)*.034
 hair('head',[(x*.27-.02,.177,.058),(x*.69-.02,.123,.112-abs(x)*.22),(x,.066,.141-abs(x)*.31),(x+.012,.018+abs(x)*.33,.144-abs(x)*.31),(x+.031,-.021+abs(x)*.71,.144-abs(x)*.28)],[.019,.024,.02,.009,.0002],j)
grid('head','Pleated headpiece',10,112,lambda t,u:((.162+.034*t+.005*cos(106*u))*sin(2.92*(u-.5)),.031+(.168+.035*t+.005*cos(106*u))*cos(2.92*(u-.5)),.048+.014*t*sin(106*u)),white,False)
ribbon('head','Headband',[(.162*sin(i*.14),.03+.166*cos(i*.14),.055) for i in range(-10,11)],[.008]*21,0xf4dce3,.95,axis=(0,1,0))
hair('head',[(-.022,.166,.061),(-.065,.238,.03),(-.136,.225,.022),(-.184,.156,.01),(-.163,.137,.008)],[.005,.004,.003,.002,.0004])
bow('head',(.154,.053,.09),.036,0x75aedc)
joint('mouth','head',(0,-.084,.105),(.58,0,0))
grid('mouth','Smile',14,20,lambda t,u:((u-.5)*.052,(.5-t)*.035*sqrt(max(.001,1-(2*u-1)**2))+.005*(2*u-1)**2,.003),white,False,lambda t,u:(459+34*u+5*t,284-10*u+24*t))
joint('grin','head',(0,-.083,.108));ribbon('grin','Lip',[(-.021,.004,0),(0,-.002,0),(.021,.004,0)],[.0006,.0014,.0006],0xb25156)
nodes['grin'].hide_render=True
for j in range(20):
 u=j/19;q=2*u-1;r=sin(j*2.7);d=cos(1.7*j)
 pts=[(.125*q,.112,-.014),(.161*q,-.056,-.056),(.219*q-.066,-.213+.034*r,-.107+.05*d),(.326*q-.19+.048*r,-.35+.06*d,-.169+.069*r),(.34*q-.235-.06*d,-.484+.045*r,-.215+.094*d),(.34*q-.237+.054*d,-.628+.093*r,-.248+.057*d),(.35*q-.166+.075*r,-.609+.112*r,-.225+.058*d)]
 hair('train',pts,[.03,.043,.041,.035,.028,.018,.001],j)
 hair('train',[(x*1.13,y+.028*r,z+.016) for x,y,z in pts],[.004,.006,.004,.006,.004,.003,.0002],j)
setup((0,1.44,1.02),(0,1.43,0),62,(950,950))
light((-2,3,2),(1,.82,.75),56,2)
light((1.5,2,-1),(1,.72,.59),130,1)
def lathe(par,label,sections,c,flute=0):
 rings=list(map(V,sections))
 def fn(t,a):
  y,r,d,z=interp(rings,t)
  return ((r+flute*sin(16*a))*sin(a),y,z+(d+flute*sin(16*a))*cos(a))
 grid(par,label,len(rings)*4,48,fn,c)
lathe('torso','Neck',[(.54,.047,.044,0),(.435,.045,.04,0),(.36,.14,.071,0),(.29,.14,.078,0)],skin)
lathe('torso','Bodice',[(.389,.107,.075,0),(.33,.162,.108,.011),(.26,.158,.118,.015),(.21,.136,.092,.009),(.135,.121,.085,0),(.079,.14,.101,0)],dark)
grid('torso','Pintuck blouse',36,44,lambda t,u:(.108*sin((u-.5)*2.64),.362-.145*t+.008*sin(u*7),.058+(.062+.054*sin(pi*t)+.002*sin(74*u))*cos((u-.5)*2.25)),white,False,lambda t,u:(484+144*u,429+69*t))
for s in [-1,1]:
 grid('torso','Shoulder lace',42,8,lambda t,u:(s*(.101+.036*t+.034*u),.24+.185*t+.016*u*sin(t*50),.12-.097*t*t+.011*u*cos(t*50)),white,False)
 ribbon('torso','Bodice piping',[(s*.106,.244,.117),(s*.119,.326,.104),(s*.126,.414,.018),(s*.113,.35,-.071)],[.014,.013,.011,.01],dress)
 for y in [.14,.19]:oval('torso','Brass stud',(s*.052,y,.092+(y-.14)*.21),(.008,.008,.006),gold)
lathe('torso','Choker',[(.465,.055,.049,0),(.438,.052,.049,0),(.412,.064,.062,0)],white,.003)
bow('torso',(0,.394,.146),.067,dark)
lathe('hips','Sash',[(.124,.128,.096,0),(.107,.132,.102,0),(.086,.147,.119,0)],white,.002)
def skirt(label,c,begin,end,span,extra,tex=None,lace=False,bib=False):
 def cut(t,u,sit=False):
  a=(u-.5)*span*2;v=mix(begin,end,t)
  k=abs(2*u-1)
  if bib:v*=1-.35*k**3
  rip=.022*sin(17*a+v*1.8)+.012*cos(26*a-v)
  lift=ga((a+1.27)/.55)
  r=.135+.284*v**.77+extra+v*rip+.128*lift*sin(v*2.6)
  if lace:r+=.013*sin(59*a)*t
  if bib:r+=.009*sin(30*v-6*k)+.005*cos(13*a)
  y=.094-.695*v+.012*v*cos(14*a)+.222*lift*sin(v*2)
  x=r*sin(a);z=(r-.026*(1-v))*cos(a)
  if sit:
   lap=min(1,v*2.35);f=max(0,cos(a))
   x*=1-.27*v;z=z*(1-.44*lap)+f*lap*.343
   y=.094-.12*lap-.388*max(0,(v-.42)/.58)+.099*f*lap+.35*extra
  return x,y,z
 grid('hips',label,34 if not lace else 9,192 if span>2 else 72,cut,c,False,tex,seat=lambda t,u:cut(t,u,True))
skirt('Navy overskirt',dark,0,.956,pi,0)
skirt('Petticoat',white,.923,1.029,pi,.006,lace=True)
skirt('Scallop',0xe8cdd6,.935,1.055,pi,-.021,lace=True)
skirt('Pinstripes',dress,.04,.954,.54,.008,lambda t,u:(464+218*u,1019+396*t-54*(1-u)**2))
for j in [.91,.921]:skirt('Gold edging',gold,j,j+.003,pi,.007)
skirt('Apron',white,0,.583,.65,.041,lambda t,u:(554+2*(u-.5)*(60+62*sin(t*pi*.78)),606+363*t-112*t*abs(2*u-1)**3),bib=True)
skirt('Apron frill',white,.581,.654,.65,.041,lace=True,bib=True)
for s in [-1,1]:
 def edge(t,u):
  a=s*(.61+.113*u);v=.38*t
  r=.181+.284*v**.77+v*(.022*sin(17*a+v*1.8)+.012*cos(26*a-v))+.128*ga((a+1.27)/.55)*sin(v*2.6)+.012*u*sin(59*t)+.009*sin(30*v-6)
  return (r*sin(a),.094-.695*v+.222*ga((a+1.27)/.55)*sin(v*2),(r-.026*(1-v))*cos(a))
 grid('hips','Apron lace',68,7,edge,white,False,seat=lambda t,u:(edge(t,u)[0],.094-.04*t,edge(t,u)[2]*(1-.38*t)+.265*t))
ribbon('tail','Whale tail',[(0,0,0),(.274,-.25,-.094),(.432,-.211,-.136),(.502,-.041,-.16),(.481,.047,-.165)],[.085,.079,.054,.032,.021],0x414066,.69)
for s in [-1,1]:
 ribbon('tail','Fluke',[(.49,.013,-.165),(.49+s*.058,.097,-.165),(.49+s*.11,.18,-.164),(.49+s*.104,.228,-.161)],[.014,.046,.031,.001],0x39395f,.39)
for i,s in enumerate([-1,1]):
 arm='arm'+str(i);low='low'+str(i);leg='leg'+str(i);knee='knee'+str(i)
 joint(arm,'torso',(s*.164,.352,0),(-.17,0,.63 if i else -.36))
 joint(low,arm,(0,-.255,0),(-.37,0,2.08 if i else -.55))
 oval(arm,'Shoulder',(0,-.029,0),(.051,.088,.052),skin)
 lathe(arm,'Puffed sleeve',[(-.025,.048,.05,0),(-.08,.081,.079,0),(-.124,.069,.07,0),(-.134,.047,.046,0),(-.211,.042,.04,0),(-.266,.044,.043,0),(-.282,.031,.032,0)],dark,.004)
 lathe(low,'Sleeve',[(.032,.036,.036,0),(0,.048,.045,0),(-.081,.047,.045,0),(-.176,.038,.039,0),(-.22,.059,.057,0)],dress,.002)
 for y in [-.176,-.211]:lathe(low,'Braid',[(y,.044 if y>-.2 else .059,.045 if y>-.2 else .059,0),(y-.004,.046 if y>-.2 else .061,.047 if y>-.2 else .061,0)],gold)
 lathe(low,'Cuff',[(-.21,.048,.046,0),(-.232,.064,.064,0),(-.251,.065,.065,0)],white,.008)
 ribbon(low,'Palm',[(0,-.211,0),(0,-.26,0),(0,-.299,.004),(0,-.316,.004)],[.025,.022,.036,.028],skin,.48)
 for j in range(4):
  d=s*(j-1.5);y=-.385+abs(j-1)*.012
  ribbon(low,'Finger',[(.016*d,-.302,.006),(.021*d,-.336,.009),(.029*d,y+.009,.016),(.03*d,y,.022)],[.009,.0078,.006,.002],skin,.95,4,8)
 ribbon(low,'Thumb',[(0,-.27,.003),(s*.032,-.294,.014),(s*.051,-.325,.026)],[.017,.012,.004],skin,.8)
 joint(leg,'hips',(s*.078,0,0),(-.095*s,0,-s*.011));joint(knee,leg,(0,-.395,0))
 lathe(leg,'Stocking',[(.041,.064,.067,0),(-.22,.072,.07,0),(-.417,.051,.051,0)],white)
 lathe(knee,'Calf',[(.03,.05,.05,0),(-.095,.056,.052,-.005),(-.33,.031,.036,0),(-.41,.039,.044,.02)],white)
 oval(knee,'Mary Jane',(0,-.424,.044),(.051,.038,.103),dark)
 oval(knee,'Sole',(0,-.448,.044),(.052,.017,.106),0x201627)
 oval(knee,'Strap',(0,-.394,.019),(.048,.026,.016),dress)
 oval(knee,'Buckle',(s*.046,-.396,.021),(.006,.013,.013),gold)
sc.camera.location=xyz((0,1.05,3));sc.camera.data.lens=57
sc.camera.rotation_euler=(V(xyz((-.002,.85,0)))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
sc.render.resolution_x=1000;sc.render.resolution_y=1520
nodes['grin'].hide_viewport=True
for i,s in enumerate([-1,1]):
 par='hem'+str(i)
 joint(par,'hips',(s*.202,-.496,.373))
 bow(par,(0,0,0),.033,0xd79f65)
nodes['low0'].rotation_euler.z=-.31
nodes['low0'].rotation_euler.x=-.59
sc.camera.data.lens=55
nodes['tail'].rotation_euler.y=-.29
nodes['tail'].rotation_euler.z=.03
# More fine separated curls along the backlit side.
for j in range(6):
 v=j/5
 hair('train',[(-.11,.046,-.015),(-.247,-.22+v*.09,-.06),(-.423,-.21-v*.22,-.127),(-.505+v*.079,-.32-v*.24,-.12),(-.467,-.396-v*.24,-.113),(-.386,-.338-v*.24,-.127)],[.009,.014,.009,.006,.004,.0003],j)
# A second view for inspecting hair and skin.
if 'detail' in sys.argv:
 sc.camera.location=xyz((-.12,1.43,1.09));sc.camera.data.lens=54
 sc.camera.rotation_euler=(V(xyz((-.045,1.372,0)))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
 sc.render.resolution_x=sc.render.resolution_y=950
