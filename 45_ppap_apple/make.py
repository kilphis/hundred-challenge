import math, subprocess, random
from PIL import Image, ImageDraw, ImageFont
W,H,FPS,T=1280,720,30,8.0
def font(p,s,i=0): return ImageFont.truetype(p,s,index=i)
HV="/System/Library/Fonts/Helvetica.ttc"; MN="/System/Library/Fonts/Menlo.ttc"
f_big=font(HV,84,1); f_code=font(MN,150,1); f_oh=font(HV,220,1)
def ease_out_back(t):
    t=max(0,min(1,t)); c=1.70158; return 1+(c+1)*(t-1)**3+c*(t-1)**2
def apple(d,cx,cy,r):
    d.ellipse([cx-r*1.0,cy-r*0.85,cx+r*0.05,cy+r*0.95],fill=(214,30,40))
    d.ellipse([cx-r*0.05,cy-r*0.85,cx+r*1.0,cy+r*0.95],fill=(214,30,40))
    d.ellipse([cx-r*0.55,cy-r*0.6,cx-r*0.25,cy-r*0.25],fill=(245,110,110))
    d.line([cx,cy-r*0.8,cx+r*0.15,cy-r*1.3],fill=(90,55,30),width=int(r*0.1))
    d.ellipse([cx+r*0.1,cy-r*1.35,cx+r*0.7,cy-r*1.05],fill=(60,170,70))
def pen(d,cx,cy,s):
    d.rounded_rectangle([cx-s*1.2,cy-s*0.12,cx+s*0.9,cy+s*0.12],8,fill=(30,60,160))
    d.polygon([(cx+s*0.9,cy-s*0.12),(cx+s*1.4,cy),(cx+s*0.9,cy+s*0.12)],fill=(230,200,150))
    d.rectangle([cx-s*1.2,cy-s*0.05,cx-s*0.9,cy+s*0.05],fill=(220,220,220))
def text(d,xy,s,f,fill,anchor="mm"): d.text(xy,s,font=f,fill=fill,anchor=anchor)
def frame(t):
    bg=(245,236,200); im=Image.new("RGB",(W,H),bg); d=ImageDraw.Draw(im)
    ox=oy=0
    if 4.0<=t<5.2: ox=random.randint(-18,18); oy=random.randint(-18,18)
    cx,cy=W//2+ox,H//2-40+oy
    if t<2.0:
        pen(d,cx,cy,170)
        text(d,(W//2,H-110),"I don't have a pen.",f_big,(40,40,40))
        if t>1.0:
            k=ease_out_back((t-1.0)/0.25); w=int(30*k)
            d.line([cx-250,cy-250,cx+250,cy+250],fill=(220,20,20),width=w+1)
            d.line([cx+250,cy-250,cx-250,cy+250],fill=(220,20,20),width=w+1)
    elif t<4.0:
        k=ease_out_back((t-2.0)/0.35)
        apple(d,cx,cy+40,200*k)
        text(d,(W//2,H-110),"I have an apple.",f_big,(40,40,40))
    elif t<5.2:
        s=1+0.08*math.sin((t-4)*40)
        apple(d,cx,cy+80,170*s)
        text(d,(W//2,150+oy),"OHhn",f_oh,(230,40,120))
    else:
        im=Image.new("RGB",(W,H),(18,20,28)); d=ImageDraw.Draw(im)
        k=ease_out_back((t-5.2)/0.3)
        flash=max(0,1-(t-5.2)*6)
        apple(d,W//2,230,110*(0.9+0.1*math.sin((t-5.2)*12))*k)
        text(d,(W//2,520),"Apple()",f_code,(120,230,160))
        if flash>0: im=Image.blend(im,Image.new("RGB",(W,H),(255,255,255)),flash)
    return im
p=subprocess.Popen(["ffmpeg","-y","-loglevel","error","-f","rawvideo","-pix_fmt","rgb24","-s",f"{W}x{H}","-r",str(FPS),"-i","-","-i","w/mix.wav","-c:v","libx264","-pix_fmt","yuv420p","-c:a","aac","-shortest","ppap_apple.mp4"],stdin=subprocess.PIPE)
for i in range(int(T*FPS)): p.stdin.write(frame(i/FPS).tobytes())
p.stdin.close(); p.wait()
