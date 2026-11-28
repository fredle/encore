from PIL import Image, ImageDraw
import sys, math
S=4096
BG=(7,10,28); CY=(46,230,214); PK=(255,77,141); AM=(255,197,61)

def base():
    return Image.new("RGBA",(S,S),BG+(255,))
def circ(im,c,r,col,a=255,width=0):
    ov=Image.new("RGBA",(S,S),(0,0,0,0)); d=ImageDraw.Draw(ov)
    box=[c[0]-r,c[1]-r,c[0]+r,c[1]+r]
    if width: d.ellipse(box,outline=col+(a,),width=width)
    else: d.ellipse(box,fill=col+(a,))
    return Image.alpha_composite(im,ov)
def save(im,name,final=None):
    rgb=im.convert("RGB").resize((1024,1024),Image.LANCZOS)
    rgb.save(f"C:/devel/code/encore/tools-icon/{name}.png")
    rgb.resize((120,120),Image.LANCZOS).save(f"C:/devel/code/encore/tools-icon/{name}-120.png")

def a():
    im=base(); R=900
    # echoes trail up-left, same orb, fading; outlines of past selves
    n=5
    for i in range(n,0,-1):
        k=i
        c=(2250-k*430, 2250-k*430*1.0)
        c=(2600-k*470, 2600-k*470)
        al=int(255*(0.62**k))+20
        im=circ(im,c,R-k*40,CY,al)
    im=circ(im,(2600,2600),R,CY,255)
    im=circ(im,(2600-250,2600-250),230,(255,255,255),70)  # subtle highlight
    # tap ring on main orb
    im=circ(im,(2600,2600),R+260,PK,255,width=110)
    return im
def b():
    im=base(); c=(2400,2650)
    for r,col,al,w in [(1950,AM,90,120),(1550,PK,150,140),(1150,CY,220,160)]:
        im=circ(im,c,r,col,al,width=w)
    im=circ(im,c,640,AM,255)
    return im
def c():
    im=base(); cols=[CY,PK,AM]
    xs=2048; R=820
    ys=[1100,2048,2996]
    for y,col in zip(ys,cols):
        pass
    # overlapping chord: lowest first so top overlaps with translucency
    for y,col,al in [(2996,AM,235),(2048,PK,235),(1100,CY,235)]:
        im=circ(im,(xs,y),R,col,al)
    # fainter echoes to the sides
    for dx,al in [(-1050,70),(1050,70)]:
        for y,col in zip(ys,cols):
            im=circ(im,(xs+dx,y),R*0.55,col,al)
    return im
def b2():
    im=base(); c=(2150,2450)
    # off-centre touch point, rings spreading, clipped by edge naturally
    for r,col,al,w in [(2300,CY,70,110),(1800,PK,120,130),(1350,CY,190,150),(950,PK,255,170)]:
        im=circ(im,c,r,col,al,width=w)
    im=circ(im,c,520,AM,255)
    return im
if __name__=="__main__":
    save(a(),"concept-a"); save(b(),"concept-b"); save(c(),"concept-c")
    save(b2(),"concept-b2")
