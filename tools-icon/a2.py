from make_icons import *
def a2():
    im=base(); R=800; step=520
    main=(2700,2700)
    for k in range(4,-1,-1):
        c=(main[0]-k*step, main[1]-k*step*0.9)
        al=int(255*(0.66**k)) if k else 255
        r=R*(1-0.07*k)
        im=circ(im,c,r,CY,al)
        im=circ(im,c,r+250,PK,al,width=int(120*(1-0.07*k)))
    return im
im=a2(); save(im,"concept-a2")
