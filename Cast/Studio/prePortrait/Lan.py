skin=0xffcfbc;dark=0x302a50;dress=0x36335a;white=0xf6e0e2;gold=0xf1b373
joint('hips',None,(0,.86,0),(0,-.17,0));joint('torso','hips',(0,0,0),(0,-.09,.045));joint('head','torso',(0,.59,.008),(0,.18,.22));joint('train','torso',(0,.52,-.065));joint('tail','hips',(0,.04,-.13))
nodes['head'].scale=(.91,.91,.925)
exec((base/'Cast/Studio/finery.py').read_text())
def hair(par,pts,width,phase=0,dep=.47):
 def tint(t,a):
  light=ga((t-.28-.04*cos(a)-.018*sin(phase))/.045)
  c=mix(rgb(0x35365e),rgb(0x91b7e0),.85*smooth((t-.44)/.55))
  c=mix(c,rgb(0x94a9eb),light*.42+.07*sin(a)**2)
  shine=ga((sin(a)-.76)/.18)
  return c*(.46+.59*abs(sin(a))+.11*cos(7*a+phase)+.06*sin(a*14+t*5)) + rgb(0x8ca6eb)*shine*(.07+.26*ga((t-.67)/.12))
 ribbon(par,'Indigo • strand',pts,width,tint,dep,7,20)
exec((base/'Cast/Studio/portrait.py').read_text())
ribbon('head','Headband',[(.153*sin(i*.14),.026+.153*cos(i*.14),.075) for i in range(-10,11)],[.006]*21,0xe4cad9,.95,axis=(0,1,0))
hair('head',[(-.022,.166,.061),(-.065,.238,.03),(-.136,.225,.022),(-.184,.156,.01),(-.163,.137,.008)],[.005,.004,.003,.002,.0004])
bow('head',(.149,.045,.098),.035,0x75aedc)
joint('mouth','head',(0,-.083,.124))
def smile(t,u):
 x=(u-.5)*.046;y=.009+.004*(1-(2*u-1)**2)-.031*t*max(0,1-(2*u-1)**2)**.59
 return x,y,skinZ(x,y-.083)-.124+.002
def lipColor(t,u):
 c=mix(rgb(0xa7444e),rgb(0xff9b92),smooth((t-.11)/.47))
 if t<.08 or t>.96 or abs(u-.5)>.47:return rgb(0x863d4c)
 if t<.15 and .24<u<.76:return rgb(0xffedda)
 return c
grid('mouth','Open smile',22,32,smile,lipColor,False)
joint('grin','head',(0,-.083,.124));ribbon('grin','Lip',[(-.021,.004,-.003),(0,-.002,.001),(.021,.004,-.003)],[.0006,.0014,.0006],0xb25156)
nodes['grin'].hide_render=True
for j in range(20):
 u=j/19;q=2*u-1;r=sin(j*2.7);d=cos(1.7*j)
 pts=[(.125*q,.112,-.014),(.161*q,-.056,-.056),(.219*q-.066,-.213+.034*r,-.107+.05*d),(.333*q-.221+.048*r,-.35+.06*d,-.128+.083*r),(.36*q-.249-.06*d,-.484+.045*r,-.161+.094*d),(.34*q-.237+.054*d,-.628+.093*r,-.248+.057*d),(.38*q-.18+.075*r,-.609+.112*r,-.225+.058*d)]
 hair('train',pts,[.03,.043,.041,.035,.028,.018,.001],j)
 hair('train',[(x*1.13,y+.028*r,z+.016) for x,y,z in pts],[.004,.006,.004,.006,.004,.003,.0002],j)
setup((0,1.44,1.02),(0,1.43,0),62,(950,950))
light((-2,3,2),(1,.84,.78),40,2)
light((1.5,2,-1),(1,.72,.59),76,1.4)
def lathe(par,label,sections,c,flute=0):
 rings=list(map(V,sections))
 def fn(t,a):
  y,r,d,z=interp(rings,t)
  return ((r+flute*sin(16*a))*sin(a),y,z+(d+flute*sin(16*a))*cos(a))
 grid(par,label,len(rings)*4,48,fn,c)
lathe('torso','Neck',[(.54,.047,.044,0),(.435,.045,.04,0),(.36,.14,.071,0),(.29,.14,.078,0)],skin)
lathe('torso','Bodice',[(.36,.112,.067,0),(.33,.162,.108,.011),(.26,.158,.118,.015),(.21,.136,.092,.009),(.135,.121,.085,0),(.079,.14,.101,0)],dark)
grid('torso','Pintuck blouse',36,44,lambda t,u:(.108*sin((u-.5)*2.64),.362-.145*t+.008*sin(u*7),.058+(.062+.054*sin(pi*t)+.002*sin(74*u))*cos((u-.5)*2.25)),white,False,lambda t,u:(484+144*u,429+69*t))
lathe('torso','Choker',[(.421,.055,.055,0),(.41,.057,.057,0),(.395,.067,.065,0)],dark,.001)
bow('torso',(0,.392,.154),.069,0x353055)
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
 if label=='Navy overskirt':
  for side in [-1,1]:
   def thread(t,u,sit=False):
    a=side*(.55+t*1.55)
    v=.887+.011*sin(t*26)+.017*sin(t*26)**6*sin(105*t)+.003*u
    x,y,z=cut(v/.956,.5+a/tau,sit)
    return x+.013*sin(a),y,z+.013*cos(a)
   grid('hips','Satin vine',240,1,thread,gold,False,seat=lambda t,u:thread(t,u,True))
   for k in range(16):
    def leaf(t,u,sit=False):
     a=side*(.582+.098*k+.037*t)
     v=.884+.011*sin((a*side-.55)*26/1.55)-.019*t-.008*sin(t*pi)*(2*u-1)
     x,y,z=cut(v/.956,.5+a/tau,sit)
     return x+.014*sin(a),y,z+.014*cos(a)
    grid('hips','Leaf',7,2,leaf,gold,False,seat=lambda t,u:leaf(t,u,True))
 grid('hips',label,34 if not lace else 9,192 if span>2 else 72,cut,c,False,tex,seat=lambda t,u:cut(t,u,True))
skirt('Navy overskirt',lambda t,u:rgb(dark)*(.76+.36*cos(u*tau*17+t*2)+.18*sin(u*tau*9)+.2*t),0,.956,pi,0)
skirt('Petticoat',lambda t,u:mix(rgb(0xbc9daf),rgb(0xffeee8),.54+.38*cos(u*tau*59)),.923,1.029,pi,.006,lace=True)
skirt('Scallop',0xe8cdd6,.935,1.055,pi,-.021,lace=True)
skirt('Pinstripes',dress,.04,.954,.54,.008,lambda t,u:(464+218*u,1019+396*t-54*(1-u)**2))
for j in [.91,.921]:skirt('Gold edging',gold,j,j+.003,pi,.012)
skirt('Apron',white,0,.583,.65,.041,lambda t,u:(554+2*(u-.5)*(60+62*sin(t*pi*.78)),606+363*t-112*t*abs(2*u-1)**3),bib=True)
skirt('Apron frill',lambda t,u:mix(rgb(0xbc9daf),rgb(0xffeee8),.51+.44*cos((u-.5)*76.7)),.581,.654,.65,.041,lace=True,bib=True)
for s in [-1,1]:
 def edge(t,u,sit=False):
  # Continue from the apron seam in its tangent frame, independent of the underskirt.
  a=s*.65
  v=.379*t
  f=42*t
  w=(.025+.014*t+.0035*cos(f*2))*u-.003
  r=.176+.284*v**.77+v*(.022*sin(17*a+v*1.8)+.012*cos(26*a-v))+.128*ga((a+1.27)/.55)*sin(v*2.6)+.009*sin(30*v-6)+.005*cos(13*a)
  r+=.010*u*sin(f)+.012*u
  x=r*sin(a)+s*w*cos(a)
  z=(r-.026*(1-v))*cos(a)-w*sin(abs(a))
  dy=.004*u*cos(f)
  if sit:return x*(1-.27*v),.108-.041*t+dy,z*(1-.44*v*2.35)+cos(a)*v*2.35*.343
  return x,.094-.695*v+.012*v*cos(14*a)+.222*ga((a+1.27)/.55)*sin(v*2)+dy,z
 grid('hips','Apron lace',88,8,edge,lambda t,u:mix(rgb(0xb496aa),rgb(0xffeee9),.5+.44*cos(42*t)),False,seat=lambda t,u:edge(t,u,True))
ribbon('tail','Whale tail',[(0,0,0),(.274,-.25,-.094),(.432,-.211,-.136),(.502,-.041,-.16),(.481,.047,-.165)],[.085,.079,.054,.032,.021],0x414066,.69)
for s in [-1,1]:
 ribbon('tail','Fluke',[(.49,.013,-.165),(.49+s*.058,.097,-.165),(.49+s*.11,.18,-.164),(.49+s*.104,.228,-.161)],[.014,.046,.031,.001],0x39395f,.39)
for i,s in enumerate([-1,1]):
 arm='arm'+str(i);low='low'+str(i);leg='leg'+str(i);knee='knee'+str(i)
 joint(arm,'torso',(s*.164,.352,0),(-.17,0,.63 if i else -.36))
 joint(low,arm,(0,-.255,0),(-.37,0,2.08 if i else -.55))
 oval(arm,'Shoulder',(0,-.029,0),(.051,.088,.052),skin)
 lathe(arm,'Puffed sleeve',[(-.046,.047,.049,0),(-.088,.078,.076,0),(-.12,.068,.069,0),(-.135,.046,.045,0),(-.211,.042,.04,0),(-.266,.044,.043,0),(-.282,.031,.032,0)],dark,.004)
 lathe(low,'Sleeve',[(.032,.036,.036,0),(0,.048,.045,0),(-.081,.047,.045,0),(-.176,.038,.039,0),(-.22,.059,.057,0)],dress,.002)
 for y in [-.176,-.211]:lathe(low,'Braid',[(y,.044 if y>-.2 else .059,.045 if y>-.2 else .059,0),(y-.004,.046 if y>-.2 else .061,.047 if y>-.2 else .061,0)],gold)
 lathe(low,'Cuff',[(-.21,.048,.046,0),(-.232,.064,.064,0),(-.251,.065,.065,0)],white,.008)
 ribbon(low,'Palm',[(0,-.211,0),(0,-.26,0),(0,-.299,.004),(0,-.316,.004)],[.025,.022,.036,.028],skin,.48)
 for j in range(4):
  d=s*(j-1.5);y=-.384+abs(j-1)*.009+.01*(j==3)
  ribbon(low,'Finger',[(.016*d,-.302,.006),(.019*d,-.336,.009),(.024*d,y+.009,.016+.004*j),(.025*d,y,.022+.004*j)],[.009,.008,.0065,.0036],skin,.95,4,8)
 ribbon(low,'Thumb',[(0,-.27,.003),(s*.032,-.294,.014),(s*.051,-.325,.026)],[.017,.012,.004],skin,.8)
 joint(leg,'hips',(s*.078,0,0),(-.109*s,.13*s,-s*.024));joint(knee,leg,(0,-.395,0))
 lathe(leg,'Stocking',[(.041,.064,.067,0),(-.22,.072,.07,0),(-.417,.051,.051,0)],white)
 lathe(knee,'Calf',[(.03,.05,.05,0),(-.095,.056,.052,-.005),(-.33,.031,.036,0),(-.41,.039,.044,.02)],white)
 oval(knee,'Mary Jane',(0,-.424,.044),(.048,.033,.099),0x27213f)
 oval(knee,'Sole',(0,-.448,.044),(.052,.017,.106),0x201627)
 oval(knee,'Strap',(0,-.394,.019),(.046,.022,.013),0x453c69)
 oval(knee,'Buckle',(s*.046,-.396,.021),(.006,.013,.013),gold)
sc.camera.location=xyz((0,1.05,3));sc.camera.data.lens=57
sc.camera.rotation_euler=(V(xyz((-.002,.85,0)))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
sc.render.resolution_x=1000;sc.render.resolution_y=1520
nodes['grin'].hide_viewport=True
for i,s in enumerate([-1,1]):
 par='hem'+str(i)
 joint(par,'hips',(s*.202,-.496,.373))
 bow(par,(0,0,0),.033,0xd79f65)
nodes['low0'].rotation_euler.z=-.08
nodes['low0'].rotation_euler.x=-.71
sc.camera.data.lens=54
nodes['tail'].rotation_euler.y=-.29
nodes['tail'].rotation_euler.z=.03
# More fine separated curls along the backlit side.
for j in [0,2,4,5]:
 v=j/5
 hair('train',[(-.11,.046,-.015),(-.228,-.121+v*.12,-.045),(-.413,-.165-v*.29,-.09),(-.508+v*.12,-.109-v*.44,-.057),(-.468,-.062-v*.52,-.051),(-.419,-.095-v*.43,-.048)],[.009,.014,.009,.006,.004,.0003],j)
# A second view for inspecting hair and skin.
if 'detail' in sys.argv:
 sc.camera.location=xyz((-.12,1.43,1.09));sc.camera.data.lens=56
 sc.camera.rotation_euler=(V(xyz((-.045,1.372,0)))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
 sc.render.resolution_x=sc.render.resolution_y=950
for j in range(5):
 v=j/4
 path=[(-.115,.056,-.015),(-.198,-.103,-.08),(-.342,-.136-v*.18,-.115),(-.476+.06*v,-.189-v*.23,-.116),(-.492+.058*v,-.3-v*.19,-.073),(-.414,-.372-v*.183,-.05),(-.386,-.315-v*.19,-.02)]
 hair('train',path,[.011,.029,.026,.02,.014,.009,.0002],j,.36)
 hair('train',[(x-.017,y+.015,z+.016) for x,y,z in path],[.003,.005,.004,.003,.003,.002,.0002],j)
for j in range(3):
 v=j/2
 hair('train',[(.11,.063,-.017),(.181,-.105,-.047),(.224+.047*v,-.189,-.088),(.237+.051*v,-.285,-.082),(.203,-.353-v*.055,-.022),(.167,-.321-v*.038,-.025)],[.011,.024,.017,.012,.007,.0001],j)
for s in [-1,1]:
 par='knee'+str(int(s>0))
 welt(par,[(.047*sin(a*.17),-.393+.014*cos(a*.17),.023) for a in range(-9,10)],.004,0x292441)
 oval(par,'Pearly shoe highlight',(-.017,-.402,.11),(.009,.002,.006),0x9083a9)
# A warm cyclorama only in Blender. Mesh export skips objects without a parent.
profile=[(-4,-.009),(.6,-.009)]+[(.6+1.1*sin(i*pi/40),1.091-1.1*cos(i*pi/40)) for i in range(1,21)]+[(1.7,5)]
me=B.data.meshes.new('Studio sweep')
me.from_pydata([(x,y,z) for y,z in profile for x in [-5,5]],[],[(i,i+1,i+3,i+2) for i in range(0,2*len(profile)-2,2)])
back=B.data.objects.new('Studio • backdrop',me);sc.collection.objects.link(back)
paper=B.data.materials.new('Oyster');paper.use_nodes=True
paper.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.57,.51,.49,1)
me.materials.append(paper)
light((-1,2,-.8),(1,.64,.41),26,1.6)
sc.cycles.samples=7
