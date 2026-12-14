"""Render a 64-beat film from the offscreen TV captures."""
from functools import lru_cache
from math import pi, sin, cos
import sys
import subprocess
from pathlib import Path
import numpy as np
from PIL import Image
from art import (cr,W,H,ink,ice,lime,iris,
                 rgb,paint,box,halo,text,grad,poly,center,clamp,ease,
                 smooth,logo,spark,sky,controller)

work=Path(sys.argv[1])
themes=['tokyo-night','gruvbox','flexoki-light','catppuccin']


@lru_cache(5)
def plate(name,p=0):
    # Recover premultiplied alpha using the two matte exposures of each UI.
    folder=work/themes[p]
    def read(s):
        with Image.open(folder/(name+s+'.png')) as im:
            return np.asarray(im.convert('RGB'))
    black=read('')
    white=read('_mask')
    rgba=np.empty((H,W,4),dtype=np.uint8)
    rgba[:,:,:3]=black[:,:,::-1]
    rgba[:,:,3]=255-(white[:,:,1]-black[:,:,1])
    return cr.ImageSurface.create_for_data(rgba,cr.FORMAT_ARGB32,W,H)


def layer(c,name,p=0,amount=1):
    c.set_source_surface(plate(name,p),0,0)
    c.get_source().set_filter(cr.FILTER_BILINEAR)
    c.paint_with_alpha(clamp(amount))


def move(c,x,y,zoom):
    c.translate(960,540); c.scale(zoom,zoom); c.translate(-x,-y)


def rings(c,x,y,t,color=iris):
    for i in range(14):
        r=120+((i+t*.98)%14)*62
        c.arc(x,y,r,0,pi*2); paint(c,color,.42*(1-r/1050))
        c.set_line_width(2.5); c.stroke()


def plate_bg(c,b,p,dim=.34):
    sky(c,b/2,1380+58*sin(b*.38),495,p)
    bg=['151329','211514','fff4d8','15162c'][p]
    box(c,0,0,W,H,bg,dim if p!=2 else .66)
    g=cr.LinearGradient(0,0,1570,0)
    for f,a in ((0,.96),(.43,.82),(.88,.04)):
        g.add_color_stop_rgba(f,*rgb(bg),a)
    box(c,0,0,W,H,g)


def wipe(c,u):
    x=-310+2540*smooth(u)
    poly(c,[(x,0),(x+310,0),(x,H),(x-310,H)],lime)
    c.move_to(0,0);c.line_to(x-10,0);c.line_to(x-320,H);c.line_to(0,H);c.close_path();c.clip()


def label(c,s,b,x=111,y=960):
    c.save(); c.translate(x-115*(1-ease(b*2.7)),y)
    c.rotate(-.026)
    box(c,0,-57,len(s)*23+75,83,lime,r=10)
    text(c,s,36,0,35,ink,0,True)
    c.restore()


def two_lines(c,words,b,sz=149,x=115,y=520):
    for i,word in enumerate(words):
        u=ease((b-.26*i)*1.65)
        c.save(); c.rectangle(x-40,y-sz+i*sz,1000,sz*1.22); c.clip()
        text(c,word,x,y+sz*(i+(1-u)*1.31),sz,lime if i==1 else ice,0)
        c.restore()


def game(c,b):
    orbit=b<36
    z=b-32 if orbit else b-36
    box(c,0,0,W,H,grad(0,H,'0b0b1e','251945'))
    halo(c,1380,527,680,'5851bd',.54)
    rings(c,1380,554,b)
    if orbit:
        two_lines(c,['Catch','the dot.'],z)
        name='turn'+str(int(z*60/4.3))
    else:
        two_lines(c,['Follow','the beat.'],z)
        name='echo'+str(int(z/.75)) if z<3 else 'repeat'
    # Macro shot of the actual game board.
    c.save(); center(c,1380,550,1.21+.13*ease(z),.035*(1-ease(z*2)))
    c.translate(-960,-612)
    c.rectangle(645,309,630,608); c.clip()
    layer(c,name)
    c.restore()
    text(c,'PLAY   /   '+('ORBIT' if orbit else 'ECHO'),126,285,30,iris,0,True)
    if orbit:
        for t in (1.433,2.867):
            d=clamp((z-t)*2)
            if 0<d<1:
                c.arc(1380,550,365+130*ease(d),0,2*pi); paint(c,lime,1-d)
                c.set_line_width(6*(1-d)); c.stroke()


def render(frame):
    b=frame/30
    surf=cr.ImageSurface(cr.FORMAT_RGB24,W,H)
    c=cr.Context(surf)
    box(c,0,0,W,H,ink)
    if b<4:
        c.save()
        u=ease(b*1.55)
        c.rectangle(960-960*ease(b*4),540-540*u,W*ease(b*4),max(3,H*u));c.clip()
        sky(c,b/2,960,790)
        box(c,0,0,W,H,ink,.33)
        logo(c,960,376+140*(1-ease(b*2)),.86+.12*ease(b)+.054*b,ease((b-.54)*2.8))
        c.restore()
        box(c,0,535,W,10,lime,1-ease(b*4))
    elif b<12:
        u=b-4
        c.save()
        z=1+.09*(1-ease(u))+.06*smooth((u-2)/6)
        move(c,960-50*smooth((u-1)/5),540-17*smooth((u-1)/4),z)
        plate_bg(c,b,0)
        names=['home','home','netflix','twitch','listen','spotify','play','moonlight']
        n=int(u)
        layer(c,names[n])
        c.restore()
    elif b<16:
        u=b-12
        halo(c,1370,525,930,'5845bf',.93)
        rings(c,1370,525,b)
        c.save(); center(c,1350+560*(1-ease(u*1.6)),495+22*cos(b*2),1.04+.035*sin(b*1.9))
        controller(c,u); c.restore()
        two_lines(c,["Grab a","gamepad."],u,151)
        for i in range(3): spark(c,1020+310*i,228+81*cos(i*4),18+12*sin(b*4+i),ice)
    elif b<20:
        u=b-16
        c.save()
        if u<2:
            move(c,960,540,1.07+.21*ease(u))
            plate_bg(c,b,0); layer(c,'pin')
        else:
            move(c,960-281*ease(u-2),540,1+.33*ease(u-2))
            plate_bg(c,b,0); layer(c,'favorites')
        c.restore()
        label(c,'PIN YOUR FAVORITES',u)
    elif b<24:
        u=b-20
        c.save()
        if u<3:
            move(c,960,540,1+.022*smooth(u/3))
            box(c,0,0,W,H,'17182c')
            layer(c,['search','search','m','mo','moo','moon'][int(u*2)])
        else:
            move(c,960-335*ease(u-3),540-200*ease(u-3),1+.74*ease(u-3))
            box(c,0,0,W,H,'17182c'); layer(c,'result')
        c.restore()
        label(c,'SEARCH EVERY APP',u,1380,934)
    elif b<28:
        u=b-24
        plate_bg(c,b,0);layer(c,'home')
        box(c,0,0,W,H,ink,.79)
        c.save(); c.translate(-720*(1-ease(u*2)),0)
        c.rectangle(0,0,720,H);c.clip()
        layer(c,'guide' if u<1 else 'timer15' if u<2 else 'timer30')
        c.restore()
        two_lines(c,["One more","episode?"],u,158,830,491)
        if u>1.5: label(c,'SLEEP TIMER',u-1.5,846,801)
    elif b<32:
        u=b-28
        box(c,0,0,W,H,lime)
        c.save(); center(c,960,540,1.02+.025*u,-.063)
        for i in range(10):
            r=280+((u*1.5+i)%10)*105
            c.arc(0,0,r,0,pi*2);paint(c,ink,.19);c.set_line_width(3);c.stroke()
        text(c,'Pass the pad.',0,75,228,ink)
        spark(c,-605,-174,54+22*sin(b*3),ink)
        spark(c,611,187,66+18*sin(b*3),ink)
        c.restore()
    elif b<40: game(c,b)
    elif b<48:
        u=b-40
        k=int(u/2)
        for p in ([k-1,k] if k>0 and u%2<.63 else [k]):
            c.save()
            if p==k and k>0 and u%2<.63: wipe(c,(u%2)/.63)
            plate_bg(c,b,p)
            layer(c,'home',p)
            c.restore()
        label(c,['TOKYO NIGHT','GRUVBOX','FLEXOKI LIGHT','CATPPUCCIN'][k],u%2,118,960)
    elif b<54:
        u=b-48
        sky(c,b/2,1380-420*smooth(u/4),495+140*smooth(u/4),3)
        layer(c,'home',3,1-ease(u*1.3))
        if u>.82:
            label(c,'LIVE WALLPAPERS',u-.82,116,176)
            if u>2: layer(c,'clock',0,ease(u-2))
    elif b<58:
        u=b-54
        rings(c,1380,520,b)
        halo(c,1380,520,760,'6652e6',.43)
        c.save(); center(c,1392,520,.48+.32*(1-ease(u*1.2)),.036)
        box(c,-992,-572,1984,1144,iris,r=38)
        box(c,-984,-564,1968,1128,'050412',r=32)
        box(c,-320,600,640,31,iris,r=12)
        c.translate(-960,-540);c.rectangle(0,0,W,H);c.clip()
        plate_bg(c,b,0);layer(c,'color')
        c.restore()
        two_lines(c,['Your PC.','Your couch.'],u,139,86,514)
    else:
        u=b-58
        sky(c,b/2,960,822)
        box(c,0,0,W,H,ink,.52)
        logo(c,960,407+(1-ease(u*1.7))*120,1.07+.009*u,ease((u-.3)*2.5))
        if u>.72:
            text(c,'github.com/joetheshmoe/omarchy-tv',960,656+70*(1-ease((u-.72)*2)),38,lime,mono=True)
        box(c,0,0,W,H,'000000',smooth(u-5))
    # A quick chromatic shutter connects chapters without a full-screen flash.
    for beat in (4,12,16,20,24,28,32,40,48,54,58):
        q=b-beat
        if abs(q)<.285:
            x=-300+2520*(q+.285)/.57
            for d,w,color in [(-140,42,iris),(0,138,lime),(173,14,ice)]:
                poly(c,[(x+d,0),(x+d+w,0),(x+d+w-270,H),(x+d-270,H)],color)
    return surf


if __name__=='__main__':
    if len(sys.argv)==3:
        for i,b in enumerate([1.9,4.8,7.5,11.6,13.5,16.9,19.5,22.7,23.87,26.5,29.6,33,35,37,41,43,45,47,51,56.6,61]):
            render(round(b*30)).write_to_png(str(work/('still%02d.png'%i)))
    else:
        start,end=map(int,sys.argv[2:4])
        file=work/('part%04d.mp4'%start)
        cmd=['ffmpeg','-y','-loglevel','error','-filter_threads','2','-f','rawvideo','-pix_fmt','bgra','-s','1920x1080','-r','60','-i','-',
             '-vf','scale=out_color_matrix=bt709,format=yuv420p','-color_primaries','bt709','-color_trc','bt709','-colorspace','bt709',
             '-c:v','libx264','-crf','17','-preset','veryfast','-threads','3','-g','120',str(file)]
        with subprocess.Popen(cmd,stdin=subprocess.PIPE) as proc:
            for i in range(start,end):
                f=render(i)
                proc.stdin.write(f.get_data())
        if proc.returncode: raise SystemExit(proc.returncode)
