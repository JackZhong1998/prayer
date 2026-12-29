# Sewn folds and beaded piping in the same joint space as each garment.
def welt(par,points,r,c):
 ribbon(par,'Piping',points,[r]*len(points),c,.94,2,6,axis=(0,0,1))
def bow(par,p,r,c):
 p=V(p)
 ink=0x29223c if par!='head' else 0x31406b
 for s in [-1,1]:
  def loop(t,a):
   u=sin(a)
   width=.115+.37*sin(t*pi*.65)**.86
   x=.065+t*(.90-.1*u*u+.024*sin(4*u))
   y=.14*t+width*u
   z=.20*cos(a)*(.3+.7*t)+.068*sin(5*u+t)*sin(t*pi)+.05
   return p+r*V((s*x,y,z))
  def satin(t,a):
   return rgb(c)*(.49+.55*sin(a*2.6+t)**2+.55*ga((t-.77)/.16)+.48*ga((sin(a)-.67)/.19))
  grid(par,'Double satin',14,28,loop,satin,kind='Satin')
  welt(par,[loop(1,j*tau/36) for j in range(37)],r*.014,ink)
  for a in [pi/2,-pi/2]:
   welt(par,[loop(j/12,a) for j in range(13)],r*.012,ink)
  if par!='head':
   def tie(t,u):
    return p+r*V((s*(.04+.35*t+.25*t*t+(u-.5)*(.235+.16*t)),.01-1.17*t+.115*u*t,.01+.17*t+.058*sin(u*5+t*4)))
   grid(par,'Tail satin',20,12,tie,lambda t,u:rgb(c)*(.68+.74*u+.25*sin(u*9+t*3)),False)
   welt(par,[tie(.91,j/9) for j in range(10)],.012*r,gold)
   welt(par,[tie(j/14,.9) for j in range(15)],.009*r,gold)
 oval(par,'Filigree',p,(.202*r,.227*r,.169*r),0xa65c31)
 oval(par,'Gold setting',p+V((0,0,.07*r)),(.181*r,.212*r,.145*r),gold)
 oval(par,'Cabochon',p+V((0,0,.157*r)),(.147*r,.179*r,.126*r),0x3e5399)
 oval(par,'Glint',p+V((-.045,.072,.269))*r,(.035*r,.048*r,.014*r),0xfff8df)
def lace(par,label,fn,count):
 def shade(t,u):
  a=t*tau*count
  return mix(rgb(0xbca2bb),rgb(0xfff5ed),.21+.68*(.5+.5*cos(a+.55*u))+.04*sin(3*a))
 grid(par,label,count*12,10,fn,shade,False)
 for u,r,c in [(0,.0016,0x8c7188),(.9,.0008,0xfdf1ec),(1,.0009,0x76566f)]:
  welt(par,[fn(i/(count*9),u) for i in range(count*9+1)],r,c)
def bonnet(t,u):
 a=(t-.5)*2.89;b=18*t*tau
 w=.149+(.035+.004*cos(2*b)+.003*sin(b))*u
 return (w*sin(a),.026+(w+.004)*cos(a),.072+.013*sin(b+.3*u)*u+.005*u)
lace('head','Bonnet • double hem',bonnet,18)
for s in [-1,1]:
 def shoulder(t,u):
  b=t*tau*7
  return (s*(.087+.031*t+(.034+.007*cos(2*b))*u+.008*u*sin(b)),.212+.193*t-.014*u*cos(b),.083+.044*sin(t*pi)-.059*t*t+.015*u*sin(b+.42*u))
 grid('torso','Pinafore strap',36,8,lambda t,u:V(shoulder(t,0))+V((-.017*s*u,0,-.028*u)),dark,False)
 lace('torso','Gathered strap',shoulder,7)
 welt('torso',[shoulder(j/22,0) for j in range(23)],.0036,dark)
 def seam(t):
  return V((s*(.087+.007*cos(pi*t)),.115+.111*t,.079+.021*t))
 welt('torso',[seam(j/14) for j in range(15)],.002,0x17152c)
 for y in [.143,.191]:
  p=V((s*.052,y,.097+(y-.143)*.21))
  oval('torso','Bezel',p,(.0095,.0095,.005),0x845136)
  oval('torso','Button',p+V((0,0,.0025)),(.0079,.0079,.0056),gold)
  oval('torso','Spark',p+V((-.002,.003,.008)),(.002,.002,.001),white)
# Soft fluted collar and its satin base.
def collar(t,u):
 a=(t-.5)*tau
 h=.024+.004*cos(24*a)
 r=.055+.008*u+.004*u*sin(24*a)
 return r*sin(a),.416+h*u-.012*cos(a),r*cos(a)
lace('torso','Neck ruff',collar,24)
