# Generator trek factory & arctic (S4/S5): python3 tools/gen_track_factory_arctic.py lalu python3 tools/validate_tracks.py
import json, math, sys
def make(name, R, ys, ws, harm, hair, chic, secs, sx, sz):
    N=32; pts=[]
    for i in range(N):
        th=2*math.pi*i/N
        r=R*(1+harm[0]*math.sin(2*th+harm[1])+harm[2]*math.sin(3*th+harm[3])+harm[4]*math.sin(4*th+harm[5]))
        pts.append([round(r*math.cos(th)*sx,1),round(r*math.sin(th)*sz,1),ys[i],ws[i]])
    def push(i,dr):
        x,z=pts[i][0],pts[i][1]; L=math.hypot(x,z)
        pts[i][0]=round(x+dr*x/L,1); pts[i][1]=round(z+dr*z/L,1)
    for i,dr in hair+chic: push(i,dr)
    d=json.load(open('modes/racing/tracks/%s.json'%name))
    d['pts']=pts; d['sections']=secs
    json.dump(d,open('modes/racing/tracks/%s.json'%name,'w'),indent=1)
# factory: overpass-heavy, 2 terowongan, jembatan pendek
make('factory',300,
 [0,0,0.5,1,2,3,4,4,4,4,3,2,1,0.5,0,0,0.5,1.5,3,5,6.5,6.5,6.5,6,5,3.5,2,1,0.5,0,0,0],
 [8.6,8.6,9.2,9.6,9.2,8.6,8.2,8.0,8.0,8.0,8.4,9.0,9.6,9.2,8.6,8.4,8.4,8.8,9.2,9.0,8.6,8.4,8.4,8.6,9.0,9.4,9.2,8.8,8.6,8.6,8.6,8.6],
 (0.24,1.4,0.15,2.6,0.07,0.5),((9,-18),(10,32),(11,-18)),((18,-17),(19,17),(20,-17),(21,15)),
 [{"from":6,"to":9,"type":"bridge"},{"from":13,"to":16,"type":"tunnel"},{"from":21,"to":24,"type":"tunnel"}],1.2,0.9)
# arctic: bukit + jembatan es panjang
make('arctic',335,
 [0,0,1,2.5,4.5,7,9,10,10,10,10,10,8.5,6,4,2,1,2,4,6,8,9,9,9,8,6,4,2,1,0,0,0],
 [8.8,8.8,9.4,10.0,9.4,8.6,8.0,7.6,7.6,7.6,7.6,7.8,8.4,9.2,10.0,9.6,8.8,8.2,8.2,8.6,9.0,9.0,9.0,9.0,8.8,8.6,9.0,9.6,9.8,9.4,8.8,8.8],
 (0.25,0.1,0.14,2.3,0.06,1.3),((3,-20),(4,38),(5,-20)),((26,-16),(27,15),(28,-15),(29,14)),
 [{"from":7,"to":11,"type":"bridge"},{"from":20,"to":23,"type":"tunnel"}],1.2,0.92)
