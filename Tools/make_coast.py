"""Regenerates Packages/TideKit/Sources/TideKit/Resources/coast.json from the NWS coastal marine zone shapefile
(https://www.weather.gov/gis/MarineZones, mzDDmmYY.zip). Great Lakes and St. Lawrence zones are dropped, and
rivers and small enclosed bays are removed, and the
merged outlines are simplified to ~300 m. Needs shapely. Output: {region: [ring]}, ring = delta-encoded lon,lat in 1/1000 degree.
Usage: python3 make_coast.py path/to/mz16ap26 coast.json
"""
import struct,sys,json
base=sys.argv[1]
def dbf(p):
    b=open(p,'rb').read(); n,h,r=struct.unpack('<IHH',b[4:12]); f=[];o=32
    while b[o]!=13:
        f.append((b[o:o+11].split(b'\0')[0].decode(),b[o+16]));o+=32
    out=[]
    for i in range(n):
        q=h+i*r+1;d={}
        for name,l in f: d[name]=b[q:q+l].decode('latin1').strip();q+=l
        out.append(d)
    return out
rows=dbf(base+'.dbf'); b=open(base+'.shp','rb').read(); o=100;i=0;feats=[]
while o<len(b):
    num,l=struct.unpack('>II',b[o:o+8]); c=b[o+8:o+8+l*2]; o+=8+l*2
    t=struct.unpack('<I',c[:4])[0]
    if t:
        np_,n=struct.unpack('<II',c[36:44]); parts=list(struct.unpack('<%dI'%np_,c[44:44+4*np_]))+[n]
        pts=struct.unpack('<%dd'%(2*n),c[44+4*np_:44+4*np_+16*n])
        feats.append((rows[i],[[(pts[2*k],pts[2*k+1]) for k in range(parts[j],parts[j+1])] for j in range(np_)]))
    i+=1
from shapely.geometry import Polygon
from shapely.ops import unary_union
from shapely import make_valid
import math
R=3440.065*1.852 # km
def fwd(x,y): return R*math.radians(x), R*math.log(math.tan(math.pi/4+math.radians(y)/2))
def inv(X,Y): return math.degrees(X/R), math.degrees(2*math.atan(math.exp(Y/R))-math.pi/2)
OPEN_KM=1.2      # water narrower than about twice this (rivers, small bays) is dropped
MIN_KM2=20       # isolated bays smaller than this after erosion are dropped
TOL_KM=0.25
groups={}
for d,rs in feats:
    z=d['ID']
    if z[0]=='L' or z.startswith('SL'): continue
    g=None
    for r in rs:
        # Even-odd combination of the rings (outlines minus island holes).
        q=make_valid(Polygon([fwd(x,y) for x,y in r]))
        g=q if g is None else g.symmetric_difference(q)
    c=[p for r in rs for p in r]
    lat=sum(y for _,y in c)/len(c)
    groups.setdefault((z[:2],round(lat/6)),[]).append((g,lat))
# First snap away slivers within each latitude band, then join everything per region.
out={};tot=0
import collections
regions=collections.defaultdict(list)
for (pre,_),l in groups.items(): regions[pre]+=l
for pre,l in regions.items():
    scale=1/math.cos(math.radians(sum(a for _,a in l)/len(l)))
    u=unary_union([g for g,_ in l]).buffer(0.1*scale)   # close seams between zones
    e=u.buffer(-(OPEN_KM+0.1)*scale)
    parts=[p for p in getattr(e,'geoms',[e]) if p.area>MIN_KM2*scale*scale]
    o=unary_union(parts).buffer(OPEN_KM*scale).simplify(TOL_KM*scale)
    for p in getattr(o,'geoms',[o]):
        for r in [p.exterior,*p.interiors]:
            flat=[];px=py=0
            for X,Y in r.coords:
                x,y=inv(X,Y);x,y=round(x*1000),round(y*1000)
                flat+=[x-px,y-py];px,py=x,y
            if len(flat)<8: continue
            tot+=len(flat)//2;out.setdefault(pre,[]).append(flat)
print({k:len(v) for k,v in out.items()},tot)
json.dump(out,open(sys.argv[2],'w'),separators=(',',':'))
