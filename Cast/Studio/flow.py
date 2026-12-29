# Closed tapered locks. The frame follows the projected tangent so the broad
# face of each lock stays continuous around even the tightest curls.
def wave(path,phase,scale=1.0,accent=False):
 pts=[V(p) for p in path]
 rows=(len(pts)-1)*8
 frames={}
 for i in range(rows+1):
  t=i/rows
  p=interp(pts,t)
  tang=(interp(pts,t+.001)-interp(pts,t-.001)).normalized()
  a=tang.cross(V((0,0,1))).normalized()
  b=a.cross(tang)
  roll=.40*sin(t*8+phase)+.24*sin(t*13)
  w=scale*max(.00028,interp([.019,.04,.037,.032,.028,.021,.0003],t))
  frames[t]=p,w*(a*cos(roll)+b*sin(roll)),w*(b*cos(roll)-a*sin(roll))
 def surface(t,a):
  p,r,n=frames[t]
  return p+r*sin(a)+n*(.46*cos(a))
 def breeze(t,a):
  p=surface(t,a)
  f=smooth((.022-p.y)/.52)
  return p+f*V((.042*sin(phase*.39+t*3)-.044,.052*cos(phase*.4+t*2.7),-.042-.04*sin(t*3+phase)))
 def enamel(t,a):
  q=sin(a)
  h=ga((t-.38-.06*q-.04*sin(phase))/.045)+.68*ga((t-.76+.047*q)/.081)
  k=.92*smooth((t-.21)/.64)+.15*sin(phase)
  base=mix(rgb(0x383966),rgb(0x90b7e2),clamp(k))
  if accent:base=mix(base,rgb(0x92ade1),.31)
  streak=.12*sin(24*q+3*t+phase)+.08*cos(13*q-t*4)
  c=base*(.48+.55*abs(cos(a))+streak)+rgb(0x8ba7ee)*h*(.24+.1*q)
  return mix(c,rgb(0x282041),smooth((abs(q)-.91)/.09)*.84)
 ob=grid('train','Silk • curl',rows,20,surface,enamel,kind='Satin',seat=breeze)
 ob.data.shape_keys.key_blocks[0].name='Rest'
 ob.data.shape_keys.key_blocks[1].name='Drift'
# Crossed back layers keep the silhouette filled during a turn.
for j in range(11):
 q=j/5-1;r=cos(j*2.4)
 wave([(.113*q,.143,-.027),(.152*q,.015,-.092),(.196*q-.036,-.121,-.126),(.25*q-.076,-.247,-.163+.03*r),(.247*q-.095+.034*r,-.365,-.21),(.236*q-.099,-.52+.051*r,-.265),(.24*q-.06,-.603+.094*r,-.271),(.24*q-.016+.051*r,-.591+.087*r,-.225+.03*r)],j,1.24)
# Flow lines authored in the reference image's coordinate system.
curls=[
 [(378,242),(334,350),(243,391),(181,380),(170,345),(202,315),(258,321)],
 [(382,250),(316,380),(224,436),(154,423),(137,391),(159,364),(202,358)],
 [(381,253),(325,397),(221,466),(128,445),(86,470),(98,504),(145,517)],
 [(370,266),(329,405),(254,477),(179,493),(119,532),(101,600),(145,647),(220,646),(259,617)],
 [(368,273),(297,440),(221,499),(112,535),(56,591),(51,636),(72,655),(94,632)],
 [(369,271),(334,410),(230,516),(134,543),(133,609),(184,680),(171,724),(139,743)],
 [(374,270),(338,440),(246,550),(158,566),(180,632),(256,654),(326,625)],
 [(385,270),(340,453),(287,549),(208,623),(155,674),(151,747),(104,785),( 50,766),(56,725),(91,708)],
 [(381,270),(341,444),(276,573),(178,674),(157,769),(102,805),(44,792),(31,747),(65,714)],
 [(376,261),(346,448),(247,614),(145,745),(95,805),(46,816),(43,843),(93,860),(154,825)],
 [(562,264),(615,347),(661,415),(675,490),(644,561),(654,628),(699,648),(731,620)],
 [(567,274),(627,379),(670,478),(720,536),(746,594),(729,624),(707,621)],
 [(569,261),(609,338),(669,390),(688,431),(678,453),(655,456)]]
for j,path in enumerate(curls):
 pts=[]
 for i,(x,y) in enumerate(path):
  q=i/(len(path)-1)
  z=-.066+.026*sin(pi*q)+.036*cos(j*2.7)-.049*smooth((y-590)/140)
  pts.append(((x-471)*.00119-.003,y*-.00106+.332,z))
 wave(pts,j*1.82,[.38,.5,.67,1,.63,.95,.9,.79,.79,.31,.76,.43,.43][j],j in (3,5,7,11))
 for k in [-1,1]:
  fly=[(x+k*.018*sin(i*.71),y+k*(.009+.02*sin(i*1.8+j)),z+.027) for i,(x,y,z) in enumerate(pts)]
  wave(fly,j*1.82,.074 if k<0 else .125,k>0)
# Continue over the occiput. The roots turn with the head, while the long
# sections below the nape are independently driven by the torso.
for j in range(15):
 a=(j-7)*.208
 p=[]
 for i in range(8):
  q=i/7
  arc=.16+(1.92+.16*sin(j*2.23))*q
  r=.159*sin(arc)+.043*smooth((q-.67)/.32)
  phi=a+.045*sin(j*.86+q*4)
  p.append((r*sin(phi),.026+.164*cos(arc)-.069*q**5,-.041-r*cos(phi)))
 def roots(t,a):
  light=ga((t-.36-.035*cos(a)+.018*sin(j))/.055)
  base=mix(rgb(0x383963),rgb(0x59669b),.32+.33*light+.19*abs(sin(a)))
  return base*(.66+.32*abs(sin(a))+.07*sin(11*a+2*t+j))
 ribbon('head','Crown lock',p,[.006,.016,.024,.031,.034,.032,.022,.0003],roots,.35,7,14)
