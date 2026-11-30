# Generator trek island (S2): python3 tools/gen_track_island.py lalu python3 tools/validate_tracks.py island. Contoh pola untuk S3-S5 (ubah ys/ws/push/sections).
import json, math, sys
N=32
R=330.0
pts=[]
ys=[0,0,0.5,1.5,3,5,6.5,7.5,8,8,8,8,7,5.5,4,2.5,1.5,2,3.5,5,6,6.5,6.5,6.5,6,4.5,3,1.5,0.5,0,0,0]
ws=[8.6,8.6,9.4,9.8,9.2,8.2,7.6,7.4,7.4,7.4,7.4,7.8,8.6,9.6,10.2,9.4,8.4,7.8,8.0,8.8,9.4,9.4,9.4,9.4,9.0,8.4,8.0,8.6,9.0,9.0,8.8,8.6]
for i in range(N):
    th=2*math.pi*i/N
    r=R*(1+0.26*math.sin(2*th+0.6)+0.13*math.sin(3*th+1.9)+0.06*math.sin(5*th))
    x=r*math.cos(th)*1.25
    z=r*math.sin(th)*0.85
    pts.append([round(x,1),round(z,1),ys[i],ws[i]])
# chicane S (idx 17-20) & hairpin (idx 4-6): geser tegak-lurus terhadap arah radial
def push(i,dr):
    x,z=pts[i][0],pts[i][1]
    L=math.hypot(x,z); pts[i][0]=round(x+dr*x/L,1); pts[i][1]=round(z+dr*z/L,1)
for i,dr in ((17,-26),(18,24),(19,-24),(20,22)): push(i,dr)
for i,dr in ((4,-22),(5,42),(6,-22)): push(i,dr)
d=json.load(open('modes/racing/tracks/island.json'))
d['pts']=pts
d['name']='Mandalika Island GP'
d['sections']=[{"from":8,"to":11,"type":"bridge"},{"from":21,"to":24,"type":"tunnel"}]
json.dump(d,open('modes/racing/tracks/island.json','w'),indent=1)
