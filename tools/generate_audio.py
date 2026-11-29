"""Original procedural soundtrack and SFX for Astral. No external samples."""
from array import array
from pathlib import Path
from math import sin, pi, exp, sqrt
import random
import sys
import wave

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "game/assets/audio"
OUT.mkdir(parents=True, exist_ok=True)
TAU = 2 * pi

def mix_note(buf, start, duration, midi, amp, voice="bell"):
    start = round(start * RATE)
    n = round(duration * RATE)
    freq = 440 * 2 ** ((midi - 69) / 12)
    for j in range(n):
        if start+j >= len(buf):
            break
        t = j / RATE
        edge = min(1, t/.025, max(0, (duration-t)/.09))
        phase = TAU * freq * t
        if voice == "pad":
            sound = .6*sin(phase) + .24*sin(2*phase) + .13*sin(phase*1.003)
            env = edge * min(1,t/.16)
        elif voice == "strings":
            sound = .58*sin(phase)+.22*sin(phase*2.004)+.12*sin(phase*3)+.08*sin(phase*.996)
            env = edge * min(1,t/.22) * (.88+.12*sin(TAU*4.2*t))
        elif voice == "bass":
            sound = .85*sin(phase)+.15*sin(2*phase)
            env = edge * exp(-t*2.0)
        elif voice == "drum":
            sound = sin(TAU*(60*t + 18*(1-exp(-25*t))))
            env = edge * exp(-t*13)
        else:
            sound = .72*sin(phase)+.19*sin(2.01*phase)+.09*sin(3.01*phase)
            env = edge * exp(-t*3.1)
        buf[start+j] += amp * env * sound

def write(name, buf, stereo=False):
    peak=max(1e-9,max(abs(x) for x in buf))
    gain=min(1.0,.88/peak)
    if stereo:
        delay=round(RATE*.019)
        pcm=array("h")
        for i,x in enumerate(buf):
            echo=buf[(i-delay)%len(buf)]
            pcm.extend((round(max(-1,min(1,(x*.88+echo*.12)*gain))*32767),
                        round(max(-1,min(1,(x*.76+echo*.24)*gain))*32767)))
    else:
        pcm=array("h",(round(max(-1,min(1,x*gain))*32767) for x in buf))
    if sys.byteorder!="little":
        pcm.byteswap()
    with wave.open(str(OUT/(name+".wav")),"wb") as f:
        f.setparams((2 if stereo else 1,2,RATE,0,"NONE","not compressed"))
        f.writeframes(pcm.tobytes())

def track(name, bpm, chords, melody, energetic=False, boss=False):
    beat=60/bpm
    buf=[0.0]*round(32*beat*RATE)
    for bar,chord in enumerate(chords+chords):
        at=bar*4*beat
        for note in chord:
            mix_note(buf,at,4*beat,note,.10,"pad")
            if bar>=4 or boss:
                mix_note(buf,at,4*beat,note+12,.035,"strings")
        for k in range(4):
            mix_note(buf,at+k*beat,beat*.9,chord[0]-12,.13 if energetic else .07,"bass")
            if energetic:
                mix_note(buf,at+k*beat,beat*.65,35,.18 if boss else .13,"drum")
                if k in (1,3):
                    mix_note(buf,at+k*beat+.5*beat,beat*.35,48,.045,"drum")
            mix_note(buf,at+k*beat+.5*beat,beat*.47,chord[k%len(chord)]+12,.08,"bell")
        for k,note in enumerate(melody[(bar%4)*4:(bar%4)*4+4]):
            if note:
                mix_note(buf,at+k*beat,beat*.92,note,.13,"bell")
                if bar>=4:
                    mix_note(buf,at+k*beat+.25*beat,beat*.65,note-12,.065,"pad")
    write("music_"+name,buf,stereo=True)

track("menu",76,[(50,57,65),(46,53,62),(53,60,69),(48,55,64)],[74,69,65,0,70,65,62,0,72,69,65,67,64,67,72,0])
track("battle",126,[(50,57,65),(48,55,64),(46,53,62),(45,52,61)],[74,77,81,77,76,72,79,76,74,70,77,74,73,76,81,0],True)
track("boss",104,[(45,52,60),(41,48,57),(43,50,58),(44,51,59)],[69,72,76,72,65,69,72,0,67,70,74,70,68,71,75,0],True,True)
track("summon",92,[(53,60,69),(50,57,65),(46,53,62),(48,55,64)],[77,81,84,81,74,77,81,77,70,74,77,82,76,79,84,0])

track("campaign",84,[(48,55,64),(45,52,60),(41,48,57),(43,50,59)],[72,76,79,0,69,72,76,0,65,69,72,74,67,71,74,0])

track("chronicle",68,[(50,57,65),(46,53,62),(53,60,69),(48,55,64)],[69,74,77,0,70,74,77,0,72,76,81,0,67,72,76,0])

track("endgame",112,[(45,52,60),(48,55,63),(43,50,58),(46,53,61)],[69,72,79,76,75,79,82,79,67,70,77,74,73,77,82,0],True,True)

def effect(name, notes, step, duration, voice="bell", amp=.35):
    buf=[0.0]*round((step*(len(notes)-1)+duration)*RATE)
    for i,n in enumerate(notes):
        mix_note(buf,i*step,duration,n,amp,voice)
    write("sfx_"+name,buf)

effect("click",[81],.05,.12,amp=.20)
def impact(name, low, high, duration, gain):
    buf=[0.0]*round(duration*RATE)
    # Deterministic broadband transient plus tonal body.
    rng=random.Random(name)
    for i in range(len(buf)):
        t=i/RATE
        env=min(1,t/.004)*exp(-t*30)*max(0,1-t/duration)
        buf[i]=gain*env*(.45*rng.uniform(-1,1)+.55*sin(TAU*(low*t+(high-low)*(1-exp(-18*t))/18)))
    mix_note(buf,0,duration,low,.18,"bass")
    write("sfx_"+name,buf)
impact("hit",38,120,.22,.55)
effect("critical",[48,76,83],.045,.20,amp=.30)
effect("upgrade",[65,69,72],.07,.27)
effect("summon_r",[65,69,72],.12,.35)
effect("summon_sr",[62,65,69,77],.12,.48)
effect("summon_ssr",[60,67,72,76,79,84],.11,.65)
effect("ultimate_solar",[48,60,67,76,84],.065,.44,amp=.3)
effect("ultimate_lunar",[50,62,69,77,74],.075,.55,amp=.28)
effect("victory",[60,64,67,72,76,79],.13,.58)
effect("defeat",[69,65,62,57],.17,.48)
effect("heal",[72,76,79,84],.055,.31,amp=.23)
effect("shield",[43,55,67,74],.045,.38,amp=.23)
effect("burn",[43,48],.035,.22,"drum",.25)
impact("dash",55,420,.19,.38)
effect("cast",[60,72,79],.055,.24,amp=.25)
impact("guard",32,180,.27,.48)
effect("support",[69,76,81],.055,.26,amp=.22)
effect("boss_intro",[36,43,48,55],.095,.50,"bass",.30)
# A short original leitmotif for every hero, matched to the visual signature.
MOTIFS = {
    "astra": ([60,67,79,84], "bell", .075),
    "kael": ([43,55,60,67], "bass", .09),
    "lyra": ([69,74,78,81], "bell", .09),
    "rune": ([50,57,62,69,73], "pad", .075),
    "nyx": ([83,76,64,52], "bell", .055),
    "sol": ([60,64,67,76], "bell", .10),
    "iris": ([72,79,84,88,91], "bell", .065),
    "orion": ([38,50,57,62], "bass", .085),
    "vesta": ([53,60,65,77,89], "bell", .055),
    "selene": ([62,69,74,78,81], "pad", .08),
    "helios": ([48,55,60,64,79,84], "bell", .075),
    "umbra": ([45,52,57,63,69,72], "pad", .07),
    "aurel": ([81,88,76,69], "bell", .045),
    "seraphine": ([50,62,69,74,81], "strings", .09),
}
for hero, (notes, voice, step) in MOTIFS.items():
    effect("ultimate_"+hero,notes,step,.28,voice,.26)
print("Generated",len(list(OUT.glob("*.wav"))),"original WAV files")
