skin=0xffcfbc;dark=0x302a50;dress=0x36335a;white=0xf6e0e2;gold=0xf1b373
joint('hips',None,(0,.86,0),(0,.245,0));joint('torso','hips',(0,0,0),(.025,.064,.073));joint('head','torso',(0,.59,.008),(-.025,-.34,.245));joint('train','torso',(0,.52,-.065));joint('tail','hips',(0,.04,-.13))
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
exec((base/'Cast/Studio/smile.py').read_text())
nodes['grin'].hide_render=True
exec((base/'Cast/Studio/flow.py').read_text())
setup((0,1.44,1.02),(0,1.43,0),62,(950,950))
light((-2,3,2),(1,.84,.78),40,2)
light((1.5,2,-1),(1,.72,.59),76,1.4)
def lathe(par,label,sections,c,flute=0):
 rings=list(map(V,sections))
 def fn(t,a):
  y,r,d,z=interp(rings,t)
  return ((r+flute*sin(16*a))*sin(a),y,z+(d+flute*sin(16*a))*cos(a))
 grid(par,label,len(rings)*4,48,fn,c)
lathe('torso','Neck',[(.54,.041,.041,0),(.437,.043,.041,0),(.397,.092,.055,0),(.368,.15,.064,0),(.32,.155,.075,0),(.28,.132,.076,0)],skin)
lathe('torso','Bodice',[(.36,.116,.073,0),(.315,.151,.103,.013),(.27,.151,.111,.014),(.224,.13,.096,.014),(.138,.112,.086,.005),(.088,.128,.092,0)],dark)
grid('torso','Pintuck blouse',36,44,lambda t,u:((.095+.029*sin(pi*t))*sin((u-.5)*2.54),.353-.135*t+.009*sin(u*7),.056+(.059+.048*sin(pi*t)+.003*sin(74*u)+.009*sin(pi*u*2)**2)*cos((u-.5)*2.16)),white,False,lambda t,u:(484+144*u,429+69*t))
lathe('torso','Choker',[(.421,.055,.055,0),(.41,.057,.057,0),(.395,.067,.065,0)],dark,.001)
ribbon('torso','Tie knot',[(0,.392,.046),(0,.392,.088),(0,.392,.124)],[.024,.017,.011],dark)
bow('torso',(0,.392,.119),.069,0x353055)
lathe('hips','Sash',[(.128,.127,.103,.005),(.11,.131,.111,.005),(.081,.147,.128,.005)],lambda t,a:mix(rgb(0xd1b6c7),rgb(0xffede5),.53+.32*sin(8*t+sin(4*a))),.0008)
lathe('hips','Sash binding',[(.13,.128,.104,.005),(.127,.128,.105,.005)],0xc9a8b8)
def skirt(label,c,begin,end,span,extra,tex=None,lace=False,bib=False):
 def cut(t,u,sit=False):
  free=sit==2
  sit=sit==1
  a=(u-.5)*span*2;v=mix(begin,end,t)
  k=abs(2*u-1)
  if bib:v*=1-.35*k**3
  rip=.022*sin(17*a+v*1.8)+.012*cos(26*a-v)
  lift=ga((a+1.27)/.55)*(0.06 if free or sit else 1)
  r=.126+.242*v**.79+extra+v*rip+.157*lift*sin(v*2.8)
  # Compression folds radiate from the gathered left side.
  gather=0
  if not bib and not free and not sit:
   gather=ga((a+1.17)/.47)*smooth(v*7)
   r+=gather*(.044+.031*cos((a+1.20)*15+v*2)+.014*sin(27*a+3*v))
   r+=.016*ga((a+.865)/.215)*sin(45*v+14*(a+.9)**2)*smooth(7*v)
  if lace:r+=.013*sin(59*a)*t
  if bib:r+=.009*sin(30*v-6*k)+.005*cos(13*a)
  y=.094-.639*v+.012*v*cos(14*a)+.217*lift*sin(v*2.05)
  if not bib:y+=.045*gather*sin(3.2*v)
  x=r*sin(a);z=(r-.026*(1-v))*cos(a)
  if sit:
   lap=min(1,v*2.35);f=max(0,cos(a))
   x*=1-.20*v;z=z*(1-.44*lap)+f*lap*.401
   y=.094-.12*lap-.377*max(0,(v-.42)/.58)+.099*f*lap+.35*extra
  return x,y,z
 if label=='Navy overskirt':
  for side in [-1,1]:
   def thread(t,u,sit=False):
    a=side*(.55+t*1.55)
    v=.887+.011*sin(t*26)+.017*sin(t*26)**6*sin(105*t)+.003*u
    x,y,z=cut(v/.956,.5+a/tau,sit)
    return x+.013*sin(a),y,z+.013*cos(a)
   grid('hips','Satin vine',240,1,thread,gold,False,seat=lambda t,u:thread(t,u,True),release=lambda t,u:thread(t,u,2))
   for k in range(16):
    def leaf(t,u,sit=False):
     a=side*(.582+.098*k+.037*t)
     v=.884+.011*sin((a*side-.55)*26/1.55)-.019*t-.008*sin(t*pi)*(2*u-1)
     x,y,z=cut(v/.956,.5+a/tau,sit)
     return x+.014*sin(a),y,z+.014*cos(a)
    grid('hips','Leaf',7,2,leaf,gold,False,seat=lambda t,u:leaf(t,u,True),release=lambda t,u:leaf(t,u,2))
 grid('hips',label,34 if not lace else 9,192 if span>2 else 72,cut,c,False,tex,seat=lambda t,u:cut(t,u,True),release=lambda t,u:cut(t,u,2))
skirt('Navy overskirt',lambda t,u:rgb(dark)*(.76+.36*cos(u*tau*17+t*2)+.18*sin(u*tau*9)+.2*t),0,.956,pi,0)
skirt('Petticoat',lambda t,u:mix(rgb(0xbc9daf),rgb(0xffeee8),.54+.38*cos(u*tau*59)),.923,1.029,pi,.006,lace=True)
skirt('Scallop',0xe8cdd6,.935,1.055,pi,-.021,lace=True)
skirt('Pinstripes',dress,.04,.954,.54,.008,lambda t,u:(464+218*u,1019+396*t-54*(1-u)**2))
for j in [.91,.921]:skirt('Gold edging',gold,j,j+.003,pi,.012)
skirt('Apron',white,0,.583,.65,.041,lambda t,u:(554+2*(u-.5)*(60+62*sin(t*pi*.78)),606+363*t-112*t*abs(2*u-1)**3),bib=True)
skirt('Apron frill',lambda t,u:mix(rgb(0xbc9daf),rgb(0xffeee8),.51+.44*cos((u-.5)*76.7)),.581,.654,.65,.041,lace=True,bib=True)
for s in [-1,1]:
 def edge(t,u,sit=False):
  lift=ga((s*.65+1.27)/.55)*(0.06 if sit else 1)
  sit=sit==1
  # Continue from the apron seam in its tangent frame, independent of the underskirt.
  a=s*.65
  v=.379*t
  f=42*t
  w=(.025+.014*t+.0035*cos(f*2))*u-.003
  r=.167+.242*v**.79+v*(.022*sin(17*a+v*1.8)+.012*cos(26*a-v))+.157*lift*sin(v*2.8)+.009*sin(30*v-6)+.005*cos(13*a)
  r+=.010*u*sin(f)+.012*u
  x=r*sin(a)+s*w*cos(a)
  z=(r-.026*(1-v))*cos(a)-w*sin(abs(a))
  dy=.004*u*cos(f)
  if sit:return x*(1-.20*v),.108-.041*t+dy,z*(1-.44*v*2.35)+cos(a)*v*2.35*.401
  return x,.094-.639*v+.012*v*cos(14*a)+.217*lift*sin(v*2.05)+dy,z
 grid('hips','Apron lace',88,8,edge,lambda t,u:mix(rgb(0xb496aa),rgb(0xffeee9),.5+.44*cos(42*t)),False,seat=lambda t,u:edge(t,u,True),release=lambda t,u:edge(t,u,2))
ribbon('tail','Whale tail',[(0,0,0),(.284,-.325,-.094),(.446,-.297,-.136),(.51,-.145,-.16),(.489,-.072,-.165)],[.085,.079,.054,.032,.021],0x414066,.69)
for s in [-1,1]:
 ribbon('tail','Fluke',[(.495,-.109,-.165),(.49+s*.058,-.035,-.165),(.49+s*.11,.05,-.164),(.49+s*.104,.098,-.161)],[.014,.046,.031,.001],0x39395f,.39)
for i,s in enumerate([-1,1]):
 arm='arm'+str(i);low='low'+str(i);leg='leg'+str(i);knee='knee'+str(i)
 joint(arm,'torso',(s*.164,.352,0),(-.28,0,.54 if i else -.31))
 joint(low,arm,(0,-.255,0),(-.35,0,2.08 if i else -.55))
 oval(arm,'Shoulder',(0,-.029,0),(.051,.088,.052),skin)
 lathe(arm,'Puffed sleeve',[(-.046,.047,.049,0),(-.088,.078,.076,0),(-.12,.068,.069,0),(-.135,.046,.045,0),(-.211,.042,.04,0),(-.266,.044,.043,0),(-.282,.031,.032,0)],dark,.004)
 lathe(low,'Sleeve',[(.032,.038,.038,0),(0,.048,.045,0),(-.081,.047,.045,0),(-.176,.038,.039,0),(-.22,.059,.057,0)],dress,.002)
 for y in [-.176,-.211]:lathe(low,'Braid',[(y,.044 if y>-.2 else .059,.045 if y>-.2 else .059,0),(y-.004,.046 if y>-.2 else .061,.047 if y>-.2 else .061,0)],gold)
 lathe(low,'Cuff',[(-.21,.048,.046,0),(-.232,.064,.064,0),(-.251,.065,.065,0)],white,.008)
 wrist='wrist'+str(i)
 joint(wrist,low,(0,-.232,0),(.06,-.14,-.18) if i else (.49,-.55,.36))
 lathe(wrist,'Carpus',[(.026,.023,.022,0),(-.016,.021,.017,0),(-.046,.031,.015,.002),(-.071,.034,.014,.003),(-.085,.028,.011,.004),(-.09,.017,.004,.002)],skin)
 for j in range(4):
  d=s*(j-1.5)
  length=[.074,.082,.074,.059][j]
  flex=.13+j*.045 if i else [.53,.75,.92,1.06][j]
  spread=[-.32,-.055,.13,.37][j]*s*(1 if i else .42)
  p=V((.016*d,-.078,.003))
  path=[p]
  for k,part in enumerate([.45,.32,.20,.03]):
   a=flex*(.44+.66*k)
   p=p+length*part*V((sin(spread),-cos(spread)*cos(a),sin(a)*cos(spread)))
   path.append(p)
  radius=.0084-j*.00045
  ribbon(wrist,'Finger',path,[radius*1.13,radius,radius*.91,radius*.75,.0005],skin,.91,5,10)
  if i:oval(wrist,'Nail',path[-2]+V((0,.004,-.004)),(.004,.006,.0015),0xf5b5b0)
 ribbon(wrist,'Thenar',[(0,-.025,.002),(s*.022,-.043,.01),(s*.039,-.061,.016),(s*.052,-.078,.023),(s*.053,-.081,.024)],[.016,.013,.009,.007,.001],skin,.85)
 joint(leg,'hips',(s*.078,0,0),(-.12*s,.075*s,-s*.025));joint(knee,leg,(0,-.395,0))
 lathe(leg,'Stocking',[(.041,.064,.067,0),(-.22,.072,.07,0),(-.417,.051,.051,0)],white)
 lathe(knee,'Calf',[(.03,.05,.05,0),(-.095,.056,.052,-.005),(-.33,.031,.036,0),(-.41,.039,.044,.02)],white)
 oval(knee,'Mary Jane',(0,-.424,.044),(.048,.033,.103),0x27213f)
 oval(knee,'Sole',(0,-.448,.044),(.047,.013,.103),0x201627)
 oval(knee,'Instep',(0,-.402,.047),(.038,.019,.058),0xf6e0e2)
 oval(knee,'Strap',(0,-.394,.019),(.045,.017,.013),0x453c69)
 oval(knee,'Buckle',(s*.046,-.396,.052),(.007,.012,.011),gold)
sc.camera.location=xyz((0,1.05,3));sc.camera.data.lens=57
sc.camera.rotation_euler=(V(xyz((-.048,.85,0)))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
sc.render.resolution_x=1000;sc.render.resolution_y=1520
nodes['grin'].hide_viewport=True
for i,s in enumerate([-1,1]):
 par='hem'+str(i)
 joint(par,'hips',(s*.183,-.449,.335))
 bow(par,(0,0,0),.033,0xd79f65)
nodes['low0'].rotation_euler.z=-.58
nodes['low0'].rotation_euler.x=-.71
sc.camera.data.lens=55
nodes['tail'].rotation_euler.y=-.06
nodes['tail'].rotation_euler.z=-.33
for s in [-1,1]:
 par='knee'+str(int(s>0))
 welt(par,[(.046*sin(a*.17),-.398+.019*cos(a*.17),.051) for a in range(-9,10)],.008,0x292441)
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
# Use a long portrait lens for a direct comparison with the illustration.
if 'detail' in sys.argv:
 sc.camera.location=xyz((-.112,1.484,1.28))
 sc.camera.data.lens=82
 sc.camera.rotation_euler=(V(xyz((-.04,1.44,.028)))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
 sc.render.resolution_x=sc.render.resolution_y=1440
 sc.cycles.samples=10
