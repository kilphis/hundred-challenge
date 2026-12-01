import subprocess, random, math
from PIL import Image, ImageDraw, ImageFont
W,H,FPS=1280,720,30; S0,DUR=25.6,5.7
HV="/System/Library/Fonts/Helvetica.ttc"; MN="/System/Library/Fonts/Menlo.ttc"
F=lambda p,s,i=1: ImageFont.truetype(p,s,index=i)
fb,fo,fc=F(HV,64),F(HV,200),F(MN,150)
def cap(d,s,hi=False):
    parts=[("I ","white"),("don't ","#ff4040"),("have a pen.","white")] if hi else [("I have a pen.","white")]
    if s!="pen": parts=[(s,"white")]
    tw=sum(d.textlength(p,font=fb) for p,_ in parts); x=(W-tw)/2
    for p,c in parts:
        d.text((x,H-70),p,font=fb,fill=c,anchor="lm",stroke_width=6,stroke_fill="black"); x+=d.textlength(p,font=fb)
dec=subprocess.Popen(["ffmpeg","-loglevel","error","-ss",str(S0),"-t",str(DUR),"-i","src.mp4","-vf",f"scale={W}:{H},fps={FPS}","-f","rawvideo","-pix_fmt","rgb24","-"],stdout=subprocess.PIPE)
enc=subprocess.Popen(["ffmpeg","-y","-loglevel","error","-f","rawvideo","-pix_fmt","rgb24","-s",f"{W}x{H}","-r",str(FPS),"-i","-","-i","w/mix2.wav","-map","0:v","-map","1:a","-c:v","libx264","-pix_fmt","yuv420p","-c:a","aac","-shortest","ppap_apple_dont.mp4"],stdin=subprocess.PIPE)
n=0
while True:
    b=dec.stdout.read(W*H*3)
    if len(b)<W*H*3: break
    t=n/FPS; n+=1
    im=Image.frombytes("RGB",(W,H),b); d=ImageDraw.Draw(im)
    if t<2.1:
        cap(d,"pen",t>0.27)
        if t>1.4:  # 本当は持ってる → 否定の✕を「pen」ラベル付近に
            k=min(1,(t-1.4)/0.15); r=int(120*k)
            cx,cy=330,300
            d.line([cx-r,cy-r,cx+r,cy+r],fill=(230,20,20),width=26)
            d.line([cx+r,cy-r,cx-r,cy+r],fill=(230,20,20),width=26)
    elif t<4.1:
        cap(d,"I have an apple.")
    elif t<4.8:
        ox,oy=random.randint(-14,14),random.randint(-14,14)
        im=im.transform((W,H),Image.AFFINE,(1,0,ox,0,1,oy)); d=ImageDraw.Draw(im)
        d.text((W//2+ox,170+oy),"OHhn",font=fo,fill=(255,60,140),anchor="mm",stroke_width=10,stroke_fill="white")
    else:
        im=Image.new("RGB",(W,H),(18,20,28)); d=ImageDraw.Draw(im)
        k=t-4.8; r=95*(0.9+0.1*math.sin(k*14))
        cx,cy=W//2,220
        d.ellipse([cx-r,cy-r*.85,cx+r*.05,cy+r*.95],fill=(214,30,40)); d.ellipse([cx-r*.05,cy-r*.85,cx+r,cy+r*.95],fill=(214,30,40))
        d.line([cx,cy-r*.8,cx+r*.15,cy-r*1.3],fill=(90,55,30),width=10); d.ellipse([cx+r*.1,cy-r*1.35,cx+r*.7,cy-r*1.05],fill=(60,170,70))
        d.text((W//2,500),"Apple()",font=fc,fill=(120,230,160),anchor="mm")
        fl=max(0,1-k*7)
        if fl>0: im=Image.blend(im,Image.new("RGB",(W,H),"white"),fl)
    enc.stdin.write(im.tobytes())
enc.stdin.close(); enc.wait()
