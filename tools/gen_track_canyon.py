# Generator trek canyon (S3): python3 tools/gen_track_canyon.py lalu python3 tools/validate_tracks.py canyon.
import json, math
N=32; R=320.0
ys=[0,0,1,3,5.5,8,10.5,12,12,12,12,12,10,8,5,3,2,3,5,7.5,9,9,9,9,8,6,4,2,1,0,0,0]
ws=[8.8,8.8,9.6,10.2,9.0,8.0,7.4,7.2,7.2,7.2,7.2,7.6,8.4,9.4,10.4,9.6,8.4,7.6,7.4,8.0,8.8,8.8,8.8,8.8,8.6,8.4,8.8,9.4,9.6,9.2,8.8,8.8]
pts=[]
for i in range(N):
    th=2*math.pi*i/N
    r=R*(1+0.22*math.sin(2*th+2.2)+0.16*math.sin(3*th+0.4)+0.07*math.sin(4*th+1.0))
    pts.append([round(r*math.cos(th)*1.15,1),round(r*math.sin(th)*0.95,1),ys[i],ws[i]])
def push(i,dr):
    x,z=pts[i][0],pts[i][1]; L=math.hypot(x,z)
    pts[i][0]=round(x+dr*x/L,1); pts[i][1]=round(z+dr*z/L,1)
for i,dr in ((14,-20),(15,40),(16,-20)): push(i,dr)      # hairpin menurun
for i,dr in ((25,-24),(26,22),(27,-22),(28,20)): push(i,dr)  # chicane
d=json.load(open('modes/racing/tracks/canyon.json'))
d['pts']=pts
d['sections']=[{"from":7,"to":10,"type":"bridge"},{"from":20,"to":23,"type":"tunnel"}]
json.dump(d,open('modes/racing/tracks/canyon.json','w'),indent=1)
