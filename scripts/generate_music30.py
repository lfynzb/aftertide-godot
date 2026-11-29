"""Compose original deterministic looping ambient scores; no external samples."""
from pathlib import Path
import numpy as np, wave
OUT=Path(__file__).resolve().parent.parent/'assets/music';OUT.mkdir(exist_ok=True)
RATE=22050
TRACKS={'base':(72,[45,41,48,43],0),'dam':(76,[38,34,41,36],1),'lab':(82,[42,38,45,40],2),'harbor':(88,[40,36,43,38],3),'hell':(92,[33,34,29,31],4),'heaven':(70,[50,46,53,48],5),'boss':(116,[33,29,34,31],6)}
for name,(bpm,roots,mood) in TRACKS.items():
 beat=60/bpm;duration=32*beat;n=int(duration*RATE);t=np.arange(n)/RATE;rng=np.random.default_rng(300+mood);stereo=np.zeros((n,2),dtype=np.float64)
 def note(midi,start,length,level,kind='pad',pan=0):
  lo=int(start*RATE);end=min(n,lo+int(length*RATE));nt=np.arange(end-lo)/RATE
  if len(nt)==0:return
  f=440*2**((midi-69)/12);phase=2*np.pi*f*nt
  if kind=='pad':
   signal=np.sin(phase)+.22*np.sin(phase*2.003)+.08*np.sin(phase*3);env=np.minimum(nt/.9,1)*np.minimum((length-nt)/1.3,1)
  else:
   signal=np.sin(phase)+.3*np.sin(phase*2)*np.exp(-nt*3)+.11*np.sin(phase*4)*np.exp(-nt*8);env=(1-np.exp(-nt*90))*np.exp(-nt*(2.3 if kind=='bell' else 1.3))
  signal*=np.maximum(0,env)*level
  stereo[lo:end,0]+=signal*np.sqrt((1-pan)/2);stereo[lo:end,1]+=signal*np.sqrt((1+pan)/2)
 for bar in range(8):
  root=roots[(bar//2)%4];start=bar*4*beat
  for j,interval in enumerate([0,7,15 if mood not in [4,6] else 13,22]):note(root+interval,start,4*beat+.8,.046,'pad',(j-1.5)*.35)
  note(root-12,start,4*beat,.075,'pad',0)
  pattern=[12,19,22,15,24,19,15,22] if mood not in [4,6] else [12,13,19,12,24,19,13,22]
  for step in range(4 if mood in [0,5] else 8):
   at=start+step*(beat if mood in [0,5] else beat/2)
   if (step+bar)%3!=1 or mood==6:note(root+pattern[(step+bar)%8],at,2.3,.065 if mood==0 else .045,'bell',(-1 if step%2 else 1)*.45)
  if mood in [1,2,3,4,6]:
   for step in range(4):
    lo=int((start+step*beat)*RATE);ln=min(int(.22*RATE),n-lo);nt=np.arange(ln)/RATE
    kick=np.sin(2*np.pi*(47*nt+22*(1-np.exp(-nt*25))/25))*np.exp(-nt*24)*(.075 if mood==6 else .028)
    stereo[lo:lo+ln]+=kick[:,None]
   if mood==6:
    for step in [1,3]:
     lo=int((start+step*beat)*RATE);ln=min(int(.12*RATE),n-lo);noise=rng.uniform(-1,1,ln)*np.exp(-np.arange(ln)/RATE*42)*.035;stereo[lo:lo+ln]+=noise[:,None]
 dry=stereo.copy()
 for delay,level in [(.23,.17),(.41,.12),(.67,.08)]:
  shift=int(delay*RATE);stereo[shift:]+=dry[:-shift,::-1]*level
 fade=int(.18*RATE);stereo[:fade]*=np.linspace(0,1,fade)[:,None];stereo[-fade:]*=np.linspace(1,0,fade)[:,None]
 peak=float(np.max(np.abs(stereo)));stereo*=.52/max(.52,peak)
 with wave.open(str(OUT/(name+'.wav')),'wb') as f:f.setnchannels(2);f.setsampwidth(2);f.setframerate(RATE);f.writeframes((stereo*32767).astype('<i2').tobytes())
 print(name,round(duration,2),'sec',round(peak,3),'peak')
(OUT/'README.md').write_text('3.0原创合成配乐，generate_music30.py生成，无外部采样。基地与五图各一首探索循环，另有Boss战循环。钢琴/铃音、缓慢和弦垫与低频脉冲，由游戏淡入淡出切换；音乐和音效可分别调节。\n')
