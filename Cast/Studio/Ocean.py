joint('body');joint('tail','body',(0,-.04,.51));joint('flukes','tail',(0,.07,1.19))
stations=list(map(V,[(-2.07,.012,.001,.001),(-2.055,.014,.10,.071),(-2.014,.017,.17,.12),(-1.91,.023,.239,.183),(-1.72,.028,.303,.242),(-1.44,.034,.352,.298),(-1.14,.022,.38,.344),(-.88,.004,.397,.37),(-.58,-.018,.391,.385),(-.22,-.033,.343,.349),(.14,-.04,.277,.289),(.48,-.046,.201,.226),(.84,-.027,.146,.175),(1.17,.013,.094,.123),(1.48,.033,.067,.091),(1.68,.037,.084,.065),(1.79,.031,.089,.044),(1.86,.027,.002,.002)]))
def section(t,a):
 z,y,w,h=interp(stations,t)
 b=acos(cos(a));line=2.03-.30*ga((z+1.02)/.34)+.50*smooth((z+.94)/.7)
 line-=.33*ga((z+2.07)/.165)
 d=b-line;lip=ga(d/.048)*smooth((-.61-z)/.25);socket=ga((z+1.008)/.08)*ga((d-.035)/.09)
 v=clamp((pi-b)/(pi-line))
 strength=smooth(d*10)*smooth((-.26-z)/.67)*smooth((z+2.05)*4)
 phase=(v*16+.006*sin(31*z+v*13)+.004*sin(69*z+v*39))*tau
 pleat=(.5+.5*cos(phase))**3*strength
 r=1-.026*lip-.045*socket-.008*pleat+.002*sin(phase)*strength
 p=V((w*sin(a)*r,y+h*cos(a)*r,z))
 pale=smooth(d*7+.15)*smooth((.94-z)*.78)
 c=mix(rgb(0x405778),rgb(0x9daec2),pale)
 spots=noise.fractal(p*8,1,2,5)
 c*=max(.22,1+.52*spots+.21*noise.noise(p*51)-.6*pleat-.68*lip-.68*socket)
 return p,c
grid('body','Balaenoptera • 32 ventral pleats',238,384,lambda t,a:section(t,a)[0],lambda t,a:section(t,a)[1],kind='Cetacean')
for s,par in [(-1,'port'),(1,'starboard')]:
 joint(par,'body',(s*.326,-.046,-.67))
 # Keep a symmetric neutral mesh. Pose the fins independently for the cover.
 direction=V((s*.21,-.69,-.63) if s<0 else (.04,.96,.16)).normalized()
 x=direction*s
 z=V((0,0,1));y=z.cross(x).normalized();z=x.cross(y)
 from mathutils import Matrix
 nodes[par].rotation_mode='QUATERNION'
 nodes[par].rotation_quaternion=Matrix([xyz(x),xyz(-z),xyz(y)]).transposed().to_quaternion()
 def fin(t,a):
  chord=(.127+.049*sin(pi*t))*(1-t**1.45)**.66
  return (s*.91*t,.052*(1-t)**.58*cos(a)+.024*sin(t*pi),.064*t*t+chord*sin(a))
 grid(par,'Pectoral',54,38,fin,lambda t,a:mix(rgb(0x405778),rgb(0x839ab6),smooth(-cos(a)*3)),kind='Cetacean',rev=s<0)
 def lobe(t,a):
  chord=(.125+.062*sin(t*pi))*(1-t**2)**.59
  return (s*.74*t,.057*cos(a)*(1-t**1.7)+.092*t**3,.023+.31*t*t-.054*sin(pi*t)+chord*sin(a))
 grid('flukes','Swept fluke',62,40,lobe,0x435978,kind='Cetacean',rev=s<0)
 oval('body','Eye',(s*.378,-.055,-1.008),(.012,.016,.022),0x09121e)
 oval('body','Blowhole',(s*.036,.369,-.996),(.018,.009,.051),0x1e3141)
grid('tail','Dorsal',20,32,lambda t,a:(.027*(1-t)*sin(a),.175+.09*t-.031*cos(a),.33+.14*t*t+.14*(1-t)*cos(a)),0x435978,kind='Cetacean')
setup((-1.62,-.71,-2.98),(0,0,-.715),37,(1000,1320),-1.29)
light((-3,3,0),(.99,.91,.82),115,3)
light((1,-3,-2),(.66,.8,1),30,5)
light((1,1,3),(.76,.89,1),115,3)
world=sc.world.node_tree
ray=world.nodes.new('ShaderNodeLightPath')
sky=world.nodes.new('ShaderNodeTexNoise');sky.inputs['Scale'].default_value=4;sky.inputs['Detail'].default_value=8
tc=world.nodes.new('ShaderNodeTexCoord');world.links.new(tc.outputs['Normal'],sky.inputs[0])
ramp=world.nodes.new('ShaderNodeValToRGB');world.links.new(sky.outputs[0],ramp.inputs[0])
for e,u,c in zip(ramp.color_ramp.elements,[.56,.98],[(.18,.38,.76,1),(.64,.81,1,1)]):e.position=u;e.color=c
mixsky=world.nodes.new('ShaderNodeMixRGB');mixsky.inputs[1].default_value=(.53,.61,.72,1)
world.links.new(ray.outputs[0],mixsky.inputs[0]);world.links.new(ramp.outputs[0],mixsky.inputs[2]);world.links.new(mixsky.outputs[0],bg.inputs[0]);bg.inputs[1].default_value=1
nodes['flukes'].rotation_euler.x=.77
nodes['flukes'].rotation_euler.y=1.89
