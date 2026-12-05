"""Generate original, replaceable placeholder WAVs. Uses only Python's standard library.
Run manually; overwrites only Audio/Generated/*, never imported production audio.
"""
from pathlib import Path
import math, random, struct, wave

DEST = Path(__file__).resolve().parents[1] / 'Audio' / 'Generated'
DEST.mkdir(parents=True, exist_ok=True)
RATE = 22050

def render(name, duration, frequency=220, noise=0.0, rise=False, sustain=False):
    rng = random.Random(name)
    data=[]; filtered=0.0
    for i in range(int(RATE*duration)):
        t=i/RATE; p=t/duration
        filtered = filtered*.86 + rng.uniform(-1,1)*.14
        envelope=(min(t/.025,1)*min((duration-t)/.08,1) if sustain else (1-p)**2*min(t/.006,1))
        hz=frequency*(1+p*.4 if rise else 1-p*.15)
        tone=math.sin(2*math.pi*hz*t)*.55 + math.sin(2*math.pi*hz*1.503*t)*.15
        sample=(tone*(1-noise)+filtered*noise*3)*envelope*.42
        data.append(struct.pack('<h',int(max(-1,min(1,sample))*32767)))
    with wave.open(str(DEST/(name+'.wav')),'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE); f.writeframes(b''.join(data))

for entry in [
    ('ui_click',.065,700,.1),('ui_open',.15,330,.1),('ui_close',.11,260,.1),
    ('pickup',.17,540,.1),('drop',.16,105,.65),('door',.38,80,.75),
    ('error',.19,145,.15),('success',.4,660,.05),('hurt',.3,65,.65),
    ('heal',.45,400,.05),('death',.9,40,.55),('rebirth',.7,170,.2),
    ('grab',.45,48,.75),('repel',.28,120,.7),('melee',.18,85,.85),
    ('throw',.18,300,.7),('glass_break',.48,1700,.9),('spray',.45,500,.95),
    ('flame',.55,65,.9),('tear',.33,400,.95),('flashlight',.05,950,.3),
    ('ending',1.5,330,.05),('radio',3.0,160,.7),('ambience',5.0,41,.85),
]:
    render(*entry,sustain=entry[0] in ['ambience','radio'])
print('Generated',len(list(DEST.glob('*.wav'))),'original placeholder sounds in',DEST)
