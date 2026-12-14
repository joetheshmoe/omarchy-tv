"""Night Drive. Original vector artwork for the Omarchy TV trailer."""
from functools import lru_cache
from math import pi, sin, cos, exp
import random
import cairo as cr

W,H=1920,1080
ink,ice,lime,iris,salmon='100d21','fff8e9','deff53','9c8eff','ff765b'


@lru_cache(None)
def rgb(s):
    return tuple(int(s[i:i+2],16)/255 for i in (0,2,4))


def paint(c,color,a=1):
    if isinstance(color,str): c.set_source_rgba(*rgb(color),a)
    else: c.set_source(color)


def grad(y,h,*colors):
    g=cr.LinearGradient(0,y,0,y+h)
    for i,s in enumerate(colors): g.add_color_stop_rgb(i/(len(colors)-1),*rgb(s))
    return g


def box(c,x,y,w,h,color,a=1,r=0):
    if r:
        r=min(r,min(w,h)/2)
        for i,(u,v) in enumerate(((x+w-r,y+r),(x+w-r,y+h-r),(x+r,y+h-r),(x+r,y+r))):
            c.arc(u,v,r,(i-1)*pi/2,i*pi/2)
        c.close_path()
    else: c.rectangle(x,y,w,h)
    paint(c,color,a); c.fill()


def line(c,pts,color,w=1,a=1):
    c.move_to(*pts[0])
    for p in pts[1:]: c.line_to(*p)
    paint(c,color,a); c.set_line_width(w); c.stroke()


def poly(c,pts,color,a=1):
    c.move_to(*pts[0])
    for p in pts[1:]: c.line_to(*p)
    c.close_path(); paint(c,color,a); c.fill()


def disk(c,x,y,r,color,a=1):
    c.arc(x,y,r,0,2*pi); paint(c,color,a); c.fill()


def halo(c,x,y,r,color,a):
    g=cr.RadialGradient(x,y,0,x,y,r)
    for d,f in ((0,1),(.28,.66),(.64,.21),(1,0)):
        g.add_color_stop_rgba(d,*rgb(color),a*f)
    box(c,x-r,y-r,2*r,2*r,g)


def text(c,s,x,y,sz,col=ice,anchor=.5,mono=False,tracking=None,weight=875):
    c.save()
    c.select_font_face("JetBrainsMono Nerd Font" if mono else "Adwaita Sans",cr.FONT_SLANT_NORMAL,cr.FONT_WEIGHT_BOLD)
    opts=cr.FontOptions(); opts.set_variations("wght="+str(weight))
    opts.set_hint_style(cr.HINT_STYLE_NONE); opts.set_hint_metrics(cr.HINT_METRICS_OFF)
    c.set_font_options(opts); c.set_font_size(sz)
    gap=sz*(.058 if mono else -.052) if tracking is None else tracking
    advances=[c.text_extents(i).x_advance+gap for i in s]
    width=sum(advances)-gap
    x-=width*anchor
    paint(c,col)
    for i,step in zip(s,advances):
        c.move_to(x,y); c.show_text(i); x+=step
    c.new_path()  # Do not connect the pen after the last glyph to the next arc.
    c.restore()
    return width


def clamp(x): return min(1,max(0,x))
def ease(x): return 1-(1-clamp(x))**4
def smooth(x):
    x=clamp(x)
    return x*x*(3-2*x)


def center(c,x,y,s=1,angle=0):
    c.translate(x,y); c.rotate(angle); c.scale(s,s)


def spark(c,x,y,r,color):
    poly(c,[(x+cos(i*pi/4)*r*(.21 if i%2 else 1),y+sin(i*pi/4)*r*(.21 if i%2 else 1)) for i in range(8)],color)


def logo(c,x,y,size=1,pop=1):
    c.save(); center(c,x,y,size)
    w=text(c,'Omarchy',-157,67,218,ice,weight=930)
    c.save(); center(c,w/2-157+175,0,max(.001,pop),-.098-.27*(1-pop))
    box(c,-137,-92,274,184,lime,r=38)
    text(c,"TV",0,55,154,ink,weight=1000)
    c.restore(); c.restore()


rng=random.Random(671)
stars=[(rng.random(),rng.random(),rng.uniform(.65,2.2),rng.random()) for _ in range(185)]
ridges=[]
for i in range(4):
    z=[0,0]
    for j in range(10):
        z=[v for a,b in zip(z,z[1:]) for v in (a,(a+b)/2+rng.uniform(-1,1)*.58**j)]+[z[-1]]
    ridges.append(z)


def sky(c,t,van=1080,h=600,palette=0):
    """The road is projected from a moving eye above parallel lane markers."""
    schemes=[('090720','372378','ac4692','ff9369','ffe391','ff586b','503185','261948','170f35','0e0a22','bb7ffa'),
             ('30200f','974128','d68438','f6d99e','fffbc8','ff9c3d','874427','65291d','30170f','19110e','ffcb66'),
             ('cad8ee','ffe6df','ffcab3','ffc698','fffbdd','ff9467','8c839e','5d658b','3e5374','25324b','fbcc9a'),
             ('090b24','233776','2966a0','88e2d8','f4ecb0','8affdd','284672','272957','181739','0d0e21','91bcff')]
    s=schemes[palette]
    box(c,0,0,W,H,grad(0,h,*s[:4]))
    for x,y,r,p in stars:
        xx=(x*W-6*t*r)%W; yy=y*h*.78
        disk(c,xx,yy,r,ice,(.60+.34*sin(t*2+p*42))*(1-y*.68))
        if r>2.1: spark(c,xx,yy,r*(2+sin(t+p*17)),ice)
    for k in range(2):
        u=((t+3*k)%6)/.94
        if u<1:
            x=W*.87-1040*u; y=-140+490*u
            line(c,[(x,y),(x+145,y-69)],ice,2,sin(u*pi)*.8)
            disk(c,x,y,3,ice)
    cy=h-106
    halo(c,van,cy,570,'ff7154',.52)
    c.save(); c.arc(van,cy,243,0,2*pi); c.clip()
    box(c,van-250,cy-250,500,500,grad(cy-250,420,*s[4:6]))
    for j in range(12):
        box(c,van-254,cy-38+j*18,510,2+j*.87,s[2],.72)
    c.restore()
    for i,z in enumerate(ridges):
        points=[]
        for j in range(0,1025,2):
            x=(j-512)*5+van-(t-16)*2**i*2.8
            k=min(1,abs(x-van)/975)
            y=h-42+20*i-(150+i*41)*(k**.8)*(.62+.65*z[j]+.24*sin(j*.033+i*12))
            points.append((x,y))
        poly(c,points+[(points[-1][0],H),(points[0][0],H)],s[6+i])
        line(c,points,s[4],1.2,.23)
    box(c,0,h,W,H-h,grad(h,H-h,s[8],s[9],ink))
    for side in (-1,1):
        for j in range(13):
            v=side*(1.8+j*.46)
            line(c,[(van,h),(van+v*650,h+650)],s[10],1,.18)
        for v,width,a in [(1.59,.018,.94),(1.66,.01,.55),(.51,.02,.55)]:
            poly(c,[(van,h),(van+side*(v-width)*650,h+650),(van+side*v*650,h+650)],s[10],a)
    for j in reversed(range(32)):
        z=1+j-(t*2.65)%1
        d=385/z
        if h+d>H+400: continue
        for side in [-1,1]:
            xa=van+side*1.04*d
            d2=385/(z+.51)
            poly(c,[(xa-d*.022,h+d),(xa+d*.022,h+d),(van+side*1.04*d2+d2*.022,h+d2),(van+side*1.04*d2-d2*.022,h+d2)],ice,.77)
            x=van+side*d*2.25
            if x<-80 or x>2000: continue
            line(c,[(x,h+d),(x,h+d*.20)],s[8],max(1,d*.031))
            line(c,[(x,h+d*.2),(x,h+d*.33)],s[4],max(1,d*.034))
            halo(c,x,h+d*.26,d*.15,s[5],.52)
        for side in [-1,1]:
            line(c,[(van+side*1.72*d,h+d),(van+side*10*d,h+d)],s[10],1.6,.32)
    halo(c,van,h-14,158,s[5],.55)
    disk(c,van,h-5,5,ice)
    line(c,[(van-195,h-5),(van+195,h-5)],s[4],1.7,.57)


def controller(c,b):
    c.save(); c.rotate(-.19+.03*sin(b*2))
    for d in (-1,1):
        box(c,d*248-99,-244,198,100,'09081b',r=39)
        box(c,d*248-84,-229,168,58,'534e74',r=28)

    def shell(y,col):
        c.save(); c.translate(0,y); c.move_to(0,-180)
        c.curve_to(155,-180,307,-298,385,-90)
        c.curve_to(500,207,451,334,333,296)
        c.curve_to(277,278,238,167,180,144)
        c.curve_to(130,131,48,128,0,128)
        c.curve_to(-48,128,-130,131,-180,144)
        c.curve_to(-238,167,-277,278,-333,296)
        c.curve_to(-451,334,-500,207,-385,-90)
        c.curve_to(-307,-298,-155,-180,0,-180)
        paint(c,col); c.fill(); c.restore()

    shell(41,'0a0718'); shell(28,'5e5497'); shell(12,'a295d4')
    shell(0,grad(-235,556,'fffcf0','cfc6ff','9a87f1'))
    box(c,-130,-128,260,126,'8e83bb',r=26)
    box(c,-129,-135,258,126,grad(-130,125,'241d40','403968'),r=26)
    for i in range(6):
        box(c,-52+i*19,-78,10,12,lime if i<=int(b*4)%7 else '766da9',r=4)
    for d in (-1,1):
        x=d*155
        disk(c,x,118,87,'7065a2'); disk(c,x,110,86,ink)
        disk(c,x,99,65,grad(35,130,'60557d','241d40'))
        disk(c,x,90,51,'27223f'); disk(c,x,94,48,'342e54')
    for j,col in enumerate((salmon,iris,lime,'60e4da')):
        x=266+sin(j*pi/2)*78; y=-49-cos(j*pi/2)*78
        k=int(b*2)%4==j
        disk(c,x,y+6,41,ink); disk(c,x,y-(1 if k else 5),34,col)
        disk(c,x-8,y-18,7,ice,.55)
        if k: halo(c,x,y,95,col,.4)
    for y,col in ((-38,'6a6088'),(-50,ink)):
        box(c,-306,y-106,76,212,col,r=13); box(c,-374,y-38,212,76,col,r=13)
    disk(c,-268,-51,23,'393054')
    for j in range(4):
        c.save(); center(c,-268,-50,1,j*pi/2)
        poly(c,[(-14,-63),(14,-63),(0,-82)],lime if int(b*2)%4==j else '746c95')
        c.restore()
    c.restore()
