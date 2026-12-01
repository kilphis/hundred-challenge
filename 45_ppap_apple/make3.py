# 口元だけ差し替え: 「don't」の間、別フレームの開いた口を位置合わせして貼る。他は元動画のまま
import subprocess, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
FB=ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc',96,index=1)
def caption(f,parts):
    im=Image.fromarray(cv2.cvtColor(f,cv2.COLOR_BGR2RGB)); d=ImageDraw.Draw(im)
    x=(W-sum(d.textlength(p,font=FB) for p,_ in parts))/2
    for p,c in parts:
        d.text((x,H-105),p,font=FB,fill=c,anchor='lm',stroke_width=9,stroke_fill='black'); x+=d.textlength(p,font=FB)
    return cv2.cvtColor(np.array(im),cv2.COLOR_RGB2BGR)
W,H,FPS=1920,1080,30; S0,DUR=25.6,5.7
BX0,BX1,BY0,BY1=790,1030,325,475           # 口まわり(1920基準)
EX0,EX1,EY0,EY1=760,1060,255,325           # メガネ(位置合わせ用)
def grab(t):
    r=subprocess.run(["ffmpeg","-loglevel","error","-ss",str(t),"-i","src.mp4","-frames:v","1","-f","rawvideo","-pix_fmt","bgr24","-"],capture_output=True).stdout
    return np.frombuffer(r,np.uint8).reshape(H,W,3)
DON_A,DON_B=grab(25.733),grab(25.80)
plan=[(25.87,25.98,DON_A),(25.98,26.04,DON_B)]
mask=np.zeros((BY1-BY0,BX1-BX0),np.float32)
cv2.ellipse(mask,((BX1-BX0)//2,(BY1-BY0)//2),((BX1-BX0)//2-14,(BY1-BY0)//2-10),0,0,360,1,-1)
mask=cv2.GaussianBlur(mask,(0,0),9)[...,None]
gray=lambda f: np.float32(cv2.cvtColor(f[EY0:EY1,EX0:EX1],cv2.COLOR_BGR2GRAY))
def patch(cur,don):
    (dx,dy),_=cv2.phaseCorrelate(gray(don),gray(cur))   # donor→cur の移動量
    M=np.float32([[1,0,dx],[0,1,dy]])
    sh=cv2.warpAffine(don,M,(W,H),borderMode=cv2.BORDER_REPLICATE)
    out=cur.copy()
    a=sh[BY0:BY1,BX0:BX1].astype(np.float32); b=cur[BY0:BY1,BX0:BX1].astype(np.float32)
    out[BY0:BY1,BX0:BX1]=(a*mask+b*(1-mask)).astype(np.uint8)
    return out
dec=subprocess.Popen(["ffmpeg","-loglevel","error","-ss",str(S0),"-t",str(DUR),"-i","src.mp4","-vf",f"fps={FPS}","-f","rawvideo","-pix_fmt","bgr24","-"],stdout=subprocess.PIPE)
enc=subprocess.Popen(["ffmpeg","-y","-loglevel","error","-f","rawvideo","-pix_fmt","bgr24","-s",f"{W}x{H}","-r",str(FPS),"-i","-","-i","w/mix2.wav","-map","0:v","-map","1:a","-c:v","libx264","-crf","16","-pix_fmt","yuv420p","-c:a","aac","-shortest","ppap_apple_dont.mp4"],stdin=subprocess.PIPE)
n=0
while True:
    b=dec.stdout.read(W*H*3)
    if len(b)<W*H*3: break
    t=S0+n/FPS; n+=1
    f=np.frombuffer(b,np.uint8).reshape(H,W,3)
    for a,e,d in plan:
        if a<=t<e: f=patch(f,d)
    k=t-S0
    if k<0.27: f=caption(f,[("I have a pen.","white")]) if False else caption(f,[("I ","white"),("have a pen.","white")]) if False else f
    if 0.27<=k<2.1: f=caption(f,[("I ","white"),("don't ","#ff4040"),("have a pen.","white")])
    elif 2.1<=k<4.1: f=caption(f,[("I have an apple.","white")])
    enc.stdin.write(f.tobytes())
enc.stdin.close(); enc.wait()
