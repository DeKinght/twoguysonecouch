"""Otwory oczu do PedFace.DATA (scripts/traffic/ped_face.gd): kształt górnej i dolnej powieki z malowanej tekstury.

python3 tools/characters/ped_face.py podglad.png [nazwy...]      (numpy, scipy, pillow, embreex)

Rzutuje twarz na wprost w układzie kości głowy, szuka białka i idzie w górę, aż zacznie się czysta powieka (rzęsy i cień
zostają w środku, żeby zamknięta powieka je zakryła). Na podglądzie: fioletowa - górna, zielona - dolna, w rogu kolor powieki.
Nowa postać: wpisz do E środek i pół rozmiaru obu oczu [m]; usta i brwi odczytaj z rzutu i dopisz ręcznie.
Kącikom karka, żula i dziadka w DATA dołożono potem milimetr-dwa, żeby spod zamkniętej powieki nic nie wystawało."""
import io,json,os,struct,sys
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as ni
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
Image.MAX_IMAGE_PIXELS=None
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/characters/')
def load(n):
    b=open(f'{R}{n}/{n}.glb','rb').read(); L=struct.unpack('<I',b[12:16])[0]; g=json.loads(b[20:20+L]); bl=b[28+L:]
    def acc(i):
        a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; t={5126:'f4',5123:'u2',5121:'u1',5125:'u4'}[a['componentType']]
        c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); k=np.dtype(t).itemsize; st=v.get('byteStride',0) or k*c
        return np.lib.stride_tricks.as_strided(np.frombuffer(bl,t,offset=o,count=(st*(a['count']-1))//k+c),(a['count'],c),(st,k)).copy()
    pr=g['meshes'][0]['primitives'][0]; at=pr['attributes']; sk=g['skins'][0]
    hj=[i for i,j in enumerate(sk['joints']) if g['nodes'][j]['name'].endswith(':Head')][0]
    ib=acc(sk['inverseBindMatrices'])[hj].reshape(4,4).T.astype(float)
    P=acc(at['POSITION']).astype(float); H=(ib@np.c_[P,np.ones(len(P))].T).T[:,:3]
    i=g['materials'][pr['material']]['pbrMetallicRoughness']['baseColorTexture']['index']; im=g['images'][g['textures'][i]['source']]; v=g['bufferViews'][im['bufferView']]
    tex=np.asarray(Image.open(io.BytesIO(bl[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']])).convert('RGB'))
    return H,acc(at['TEXCOORD_0']).astype(float),acc(pr['indices']).reshape(-1,3).astype(int),tex
N=11
# oko lewe i prawe na obrazku: środek, zakres x białka z zapasem, okno y, ile nad okiem jest czysta powieka (do pobrania koloru)
E={'kark':[(-.083,.222,.05,.032,None),(.083,.222,.05,.032,None)],'babcia':[(-.085,.095,.044,.024,.017),(.085,.092,.044,.024,.017)],'grubas':[(-.092,.268,.052,.026,.03),(.095,.268,.055,.026,.03)],
'nerd':[(-.085,.275,.045,.042,.041),(.085,.275,.045,.042,.041)],'czarnababa':[(-.08,.225,.046,.03,.033),(.08,.225,.046,.03,.033)],'meksykanin':[(-.09,.27,.05,.028,.03),(.09,.27,.05,.028,.03)],
'chinczyk':[(-.078,.25,.04,.022,.026),(.08,.25,.04,.022,.026)],'wazniak':[(-.1,.3,.054,.026,.027),(.1,.3,.056,.026,.027)],'influ':[(-.09,.215,.056,.038,.041),(.09,.215,.056,.038,.041)],
'mafiozo':[(-.093,.298,.054,.026,.028),(.095,.298,.052,.026,.028)],'dziadek':[(-.1,.253,.064,.036,.035),(.1,.253,.064,.036,.035)],'zul':[(-.095,.236,.055,.034,.034),(.098,.236,.055,.034,.034)],'kamerdyner':[(-.1,.3,.056,.034,.032),(.1,.3,.056,.034,.032)],'robotnik':[(-.093,.297,.054,.026,.03),(.092,.297,.054,.026,.03)],'pimp':[(-.094,.287,.055,.030,.033),(.0965,.287,.056,.030,.033)],'brygadzista':[(-.094,.28,.055,.026,.025),(.099,.28,.055,.026,.025)],'moherowa':[(-.093,.262,.055,.030,.034),(.093,.262,.055,.030,.034)],'profesor':[(-.097,.300,.047,.032,.036),(.097,.300,.047,.032,.036)],'listonosz':[(-.090,.262,.055,.032,.036),(.090,.262,.055,.032,.036)],'gliniarz':[(-.097,.312,.056,.030,.029),(.097,.312,.056,.030,.029)]}
cells=[];res={}
for n in sys.argv[2:] or E:
    H,uv,tri,tex=load(n); sc=rs.EmbreeScene(); TriangleMesh(sc,H[tri].astype('f4'))
    for cx,cy,hw,hh,up in E[n]:
        x0,x1,y0,y1=cx-.075,cx+.075,cy-.05,cy+.05; px=600;h=400
        X,Y=np.meshgrid(np.linspace(x0,x1,px),np.linspace(y1,y0,h)); O=np.stack([X.ravel(),Y.ravel(),np.full(X.size,.8)],1).astype('f4')
        q=sc.run(O,np.tile(np.array([[0,0,-1]],'f4'),(len(O),1)),output=1); t=np.maximum(q['primID'],0); b=np.stack([1-q['u']-q['v'],q['u'],q['v']],1)
        U=(uv[tri[t]]*b[...,None]).sum(1); alb=tex[np.clip((U[:,1]*tex.shape[0]).astype(int),0,tex.shape[0]-1),np.clip((U[:,0]*tex.shape[1]).astype(int),0,tex.shape[1]-1)].reshape(h,px,3).astype(float)
        mx,mn=alb.max(2),alb.min(2); sat=(mx-mn)/(mx+1); box=(np.abs(X-cx)<hw)&(np.abs(Y-cy)<hh); yy=Y[:,0]
        white=box&(sat<(.27 if n=='brygadzista' else .32 if n in ('pimp','gliniarz') else .20))&(mx>(185 if n=='kamerdyner' else 125)); lab,k=ni.label(ni.binary_closing(white,iterations=3)); sz=ni.sum(white,lab,range(1,k+1)); white&=np.isin(lab,1+np.flatnonzero(sz>.12*sz.max()))
        cols=np.flatnonzero(white.sum(0)>2); a,z=cols.min(),cols.max()
        spot=(np.abs(X-cx)<.018)&(np.abs(Y-(cy+(up or .02)))<.003); lid=np.median(alb[spot],0)
        low=np.full(px,np.nan);top=low.copy()
        for i in range(a,z+1):
            w=np.flatnonzero(white[:,i])
            if len(w)>2: low[i]=yy[w[-1]]; top[i]=yy[w[0]]
        g=np.arange(px); ok=~np.isnan(low); 
        P=np.poly1d(np.polyfit(X[0,ok],low[ok],2)); r=low-P(X[0]); w=np.where(ok&(r<.0012),1,0).astype(bool); P=np.poly1d(np.polyfit(X[0,w],low[w],4)); low=np.where(ok,np.minimum(np.where(ok,low,9),P(X[0])),np.nan); low=np.where(np.abs(low-P(X[0]))<.004,low,P(X[0]))
        # w górę od dolnej powieki, aż zacznie się czysta powieka
        if up:
            far=np.abs(alb-lid).max(2)>26+0*Y
            for i in range(a,z+1):
                j=int(np.clip(np.searchsorted(-yy,-low[i]),0,h-1)); s=j-3; miss=0
                while s>5 and miss<5:
                    miss=0 if far[s,i] else miss+1; s-=1
                top[i]=yy[min(s+miss,h-1)]
        if up:
            top=np.where(top>cy+abs(up)-.0035,np.nan,top); I=np.flatnonzero(~np.isnan(top)); pts=[(X[0,i],top[i]) for i in I]; hull=[]
            for c in pts:                       # wypukła obwiednia od góry: zagłębienia to błyski w źrenicy
                while len(hull)>1 and (hull[-1][0]-hull[-2][0])*(c[1]-hull[-2][1])-(hull[-1][1]-hull[-2][1])*(c[0]-hull[-2][0])>=0: hull.pop()
                hull.append(c)
            top[a:z+1]=np.interp(X[0,a:z+1],[c[0] for c in hull],[c[1] for c in hull])
        else:
            K=[(90,128),(107,103),(125,85),(150,80),(165,84),(200,98),(240,118),(270,132),(290,140)]; L=[(90,130),(107,150),(125,175),(150,188),(190,195),(230,188),(260,175),(280,158),(290,145)]
            if cx>0: K,L=[[(300-(u-90)*1.04,v+3) for u,v in reversed(Q)] for Q in (K,L)]
            f=lambda Q:np.interp(X[0],[x0+u*.000375 for u,v in Q],[y1-v*.000375 for u,v in Q]); a=int(K[0][0]*1.5); z=int(K[-1][0]*1.5); top=f(K); low=f(L); lid=np.median(alb[(np.abs(X-cx)<.02)&(np.abs(Y-(cy-.032))<.003)],0)
        top=ni.median_filter(np.where(np.isnan(top),low,top),25); lo2=ni.gaussian_filter1d(np.where(np.isnan(low),P(X[0]),low)[a:z+1],6); to2=ni.gaussian_filter1d(top[a:z+1],6)
        xs=np.linspace(a,z,N); gt=np.interp(xs,np.arange(a,z+1),to2); gl=np.interp(xs,np.arange(a,z+1),lo2)
        zp=R+'looks/'+n+'_a.png'; zt=np.asarray(Image.open(zp).convert('RGBA')).astype(float)/255 if os.path.exists(zp) else np.zeros((8,8,4)); UU=U.reshape(h,px,2); ss=spot if up else (np.abs(X-cx)<.02)&(np.abs(Y-(cy-.032))<.003); q2=UU[ss]
        skin=float(np.median(zt[np.clip((q2[:,1]*zt.shape[0]).astype(int),0,zt.shape[0]-1),np.clip((q2[:,0]*zt.shape[1]).astype(int),0,zt.shape[1]-1),0]))
        print(n,'skóra na powiece %.2f'%skin)
        res.setdefault(n,[]).append(dict(x=[round(float(X[0,a]),4),round(float(X[0,z]),4)],top=[round(float(v),4) for v in gt],bot=[round(float(v),4) for v in gl],skin=round(skin),lid='%02x%02x%02x'%tuple(int(v) for v in lid)))
        im=Image.fromarray(np.clip(alb,0,255).astype(np.uint8)); d=ImageDraw.Draw(im)
        for v,cc in((gt,(255,0,255)),(gl,(0,255,0))): d.line([(xs[m],(y1-v[m])/(y1-y0)*h) for m in range(N)],fill=cc,width=2)
        d.rectangle((0,340,60,400),fill=tuple(int(v) for v in lid)); d.text((5,5),n,fill=(255,255,0)); cells.append(im.resize((400,267)))
w,h=cells[0].size;col=6;o=Image.new('RGB',(w*col,h*((len(cells)+col-1)//col)));[o.paste(c,(i%col*w,i//col*h)) for i,c in enumerate(cells)];o.save(sys.argv[1])
for n,(a,b) in res.items():
    f=lambda v:'['+', '.join(str(round(x*1e4)) for x in v)+']'
    print('\t"%s": {"x": %s, "lids": ["%s", "%s"], "skin": [%d, %d],\n\t\t"top": %s,\n\t\t"low": %s},'%(n,f(a['x']+b['x']),a['lid'],b['lid'],a['skin'],b['skin'],f(a['top']+b['top']),f(a['bot']+b['bot'])))
