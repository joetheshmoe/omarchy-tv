"""Night Drive. An original 16-bar stereo score at 120 bpm."""
import sys
import wave
from pathlib import Path
import numpy as np

rate = 48000
length = 32 * rate
rng = np.random.default_rng(104)
drums, bass, keys, lead, fx = [np.zeros((length, 2)) for _ in range(5)]
tau = 2*np.pi


def time(d):
    return np.arange(int(rate*d))/rate


def hz(k):
    return 440*2**((k-69)/12)


def put(bus, beat, x, pan=0):
    start = round(beat * rate/2)
    end = min(start+len(x), length)
    if end <= start:
        return
    x = x[:end-start].copy()
    n = min(len(x)//2, 288)
    x[-n:] *= np.linspace(1, 0, n)
    bus[start:end] += x[:,None]*np.sqrt([1-pan, 1+pan])


def hiss(t, width=1):
    a = rng.normal(size=len(t))
    low = np.convolve(a, np.ones(width)/width, mode='same')
    return low*np.sqrt(width)


def mallet(note, dur, color):
    t = time(dur)
    p = tau * hz(note) * t
    w = np.sin(p+color*np.sin(2*p)*np.exp(-t*35))
    return (w+.24*np.sin(2.005*p)+.13*np.sin(3*p))*np.exp(-4*t/dur)*(1-np.exp(-900*t))


def swish(beat, duration, power):
    t = time(duration)
    env = np.exp(-np.abs(t-duration*.72)*9)
    w = hiss(t, 22)*.55+hiss(t, 5)*.24+.32*np.sin(tau*(110*t+200*t*t))
    put(fx,beat-duration*1.44,power*w*env,-.28)
    put(fx,beat-duration*1.44+.048,power*w*env,.68)


t = time(.36)
kick = (.85*np.sin(tau*(50*t+3.5*(1-np.exp(-t*47))))*np.exp(-10*t)
        +.18*hiss(t, 4)*np.exp(-210*t))
t = time(.23)
snare = (.42*np.sin(tau*182*t+2*(1-np.exp(-t*52)))*np.exp(-32*t)
         +hiss(t, 4)*(.25*np.exp(-16*t)+sum(.22*np.exp(-abs(t-d)*440) for d in (.006,.016,.029))))
roots = [34, 36, 38, 33, 34, 36, 38, 41, 34, 36, 38, 33, 34, 36, 38, 38]
chords = [[53,57,60,62], [52,55,60,62], [53,57,60,64], [52,55,57,60]]
hook = [[(0,74),(.75,77),(1.5,81),(2.5,79),(3.25,77)],
        [(0,76),(1,72),(1.5,74),(2.75,72),(3.5,69)],
        [(0,74),(.75,77),(1.5,81),(2.25,84),(3,81),(3.5,77)],
        [(0,76),(1,72),(1.75,69),(2.5,72),(3,73)]]

for i, root in enumerate(roots):
    bar = i*4
    stripped = i in [0, 3, 7, 12, 15]
    for j in range(4):
        b = bar+j
        if (not stripped or j == 0 or (i in [3,7] and j < 3)) and b != 60:
            put(drums,b,kick*.94)
        if j in [1,3] and not (stripped and j==3) and i not in [0,15]:
            put(drums,b,snare*.67)
            put(drums,b+.032,snare*.27,.48)
        if i in [0,15]:
            continue
        for part in [.25,.5,.75]:
            if part != .5 and (i<4 or stripped or (j%2 and part==.25)): continue
            t = time(.14 if part == .5 else .045)
            noise = np.diff(hiss(t),prepend=0)
            put(drums,b+part+(.022 if part!=.5 else 0),
                noise*np.exp(-6*t/t[-1])*(.068 if part==.5 else .034), .46 if part==.25 else -.23)
    tones = chords[i%4] if i!=15 else chords[2]
    for n, note in enumerate(tones):
        t = time(2.2)
        p = tau*hz(note)*t
        sustain = (1-np.exp(-t*12))*np.clip((2.2-t)*2,0,1)
        pad = (np.sin(p)+.56*np.sin(.995*p)+.22*np.sin(2.004*p))*sustain
        put(keys,bar,pad*.037,(n-1.5)*.53)
        for offset in ([0,1.5,3] if not stripped else [0]):
            put(keys,bar+offset,mallet(note+12,.43,.52)*.046,(n-1.5)*.42)
    notes = [(0,0,.52),(.75,12,.17),(1.5,0,.28),(2.5,0,.18),(2.99,7,.21),(3.5,12,.19)]
    for offset, trans, d in (notes if not stripped else [(0,0,1.5),(2.5,12,.25)]):
        if i==15: continue
        t = time(d)
        p = tau*hz(root+trans)*t
        pluck = (1-np.exp(-t*280))*np.clip((d-t)*22,0,1)*np.exp(-t*1.15)
        put(bass,bar+offset,.38*np.tanh(1.35*(np.sin(p)+.31*np.sin(2*p)+.21*np.sin(3*p)*np.exp(-9*t)))*pluck)
    if i in [1,2,4,5,6,8,9,10,11,13,14]:
        for k, (at, note) in enumerate(hook[i%4]):
            if i in [1,2] and k%2: continue
            put(lead,bar+at,mallet(note,.51,1.1)*.145, .16*(-1)**k)
            if i in [8,9,10,11]:
                put(lead,bar+at,mallet(note-12,.62,.77)*.10,-.19)
    if i in [3,7,11,13]:
        for k in range(4):
            put(drums,bar+3+k*.25,snare*(.16+.05*k),k*.23-.4)

for b in (4,12,16,24,28,32,40,48,54,58):
    swish(b,.7 if b%8 else 1.18,.094)
for b in (0,32,58):
    t=time(1.45)
    put(fx,b,.37*np.sin(tau*(38*t+4*(1-np.exp(-t*15))))*np.exp(-t*3))
for b,n in [(0,62),(.5,69),(1,74),(58,62),(58.5,69),(59,74),(60,81)]:
    put(lead,b,mallet(n,1.5,.88)*.21)
for delay, amp in [(.186,.23),(.374,.24),(.565,.12),(.753,.09)]:
    n=int(delay*rate)
    fx[n:]+=lead[:-n,::-1]*amp+keys[:-n,::-1]*amp*.44
for b, cue in [(4,'open'),(6,'move'),(7,'move'),(8,'move'),(9,'move'),(10,'move'),(11,'move'),
               (13,'toggle'),(14,'toggle'),(16,'guide'),(17,'select'),(18,'notify'),(20,'open'),
               (21,'type'),(21.5,'type'),(22,'type'),(22.5,'type'),(23,'select'),(24,'guide'),
               (25,'toggle'),(26,'toggle'),(32,'open'),(33.43,'select'),(34.86,'select'),
               (36,'move'),(36.75,'move'),(37.5,'move'),(38.25,'move'),(40,'open'),
               (42,'toggle'),(44,'toggle'),(46,'toggle'),(48,'back'),(54,'open'),(59,'select')]:
    with wave.open(str(Path(__file__).resolve().parents[2]/'sounds/felt'/(cue+'.wav'))) as w:
        x = np.frombuffer(w.readframes(w.getnframes()),'<i2')/32768
        put(fx,b,np.interp(np.arange(0,len(x),w.getframerate()/rate),np.arange(len(x)),x)*1.43)

t=time(32)
duck = (1-.46*np.exp(-(t%.5)*14))[:,None]
mix = (bass+keys)*duck + drums + lead + fx
mix = .91*np.tanh(mix*1.44)
mix *= (np.clip((32-t)/1.32,0,1)**1.4)[:,None]
with wave.open(sys.argv[1],'wb') as f:
    f.setparams((2,2,rate,0,'NONE',''))
    f.writeframes((mix*32767).astype('<i2').tobytes())
