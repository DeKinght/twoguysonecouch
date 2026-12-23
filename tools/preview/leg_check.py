"""Nogi robotnika w ruchu: skręt w biodrze, kolanie i kostce [stopnie], zapadanie się nogawki (1 = jak w spoczynku), noga wchodząca w nogę.

    python tools/preview/leg_check.py /tmp/pozy.json      (pozy zapisuje mesh_dump.tscn, patrz mesh_check.py)
"""
import json
import sys

import numpy as np

from mesh_check import Body

b=Body(); d=json.load(open(sys.argv[1])); order={n:i for i,n in enumerate(d['bones'])}
ib=lambda n:b.names.index('mixamorig_'+n); rest=np.linalg.inv(b.ibm)
def twist(R,ax):
    # skręt macierzy R wokół osi ax [stopnie]
    q=np.array([1+np.trace(R),R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]]); return np.degrees(2*np.arctan2(q[1:]@ax,q[0]))
def wrap(a): return (a+180)%360-180
bn=b.dense.argmax(1); legv={s:np.isin(bn,[ib(s+n) for n in('UpLeg','Leg','Foot','ToeBase')]) for s in('Left','Right')}
# przekroje nogawki wokół kolana i kostki w spoczynku
sec={}
for s in('Left','Right'):
  up,kn,an=[rest[ib(s+n)][:3,3] for n in('UpLeg','Leg','Foot')]
  for nm,c in(('udo',(up+kn)/2),('kolano',kn),('łydka',(kn+an)/2)):
    sec[s,nm]=np.flatnonzero(legv[s]&(abs(b.pos[:,1]-c[1])<.022))
bad=0
print(f"{'':19s} skręt: biodro kolano kostka | zapadnięcie nogawki | noga w nogę")
for n,rows in d['poses'].items():
  T=np.zeros(3);W={};X=0;xt=0;when=[0]*3
  for k,row in enumerate(rows):
    m=np.array(row).reshape(-1,4,3); G={x:np.eye(4) for x in ('Hips','Spine','LeftUpLeg','LeftLeg','LeftFoot','RightUpLeg','RightLeg','RightFoot')}
    for x in G: G[x][:3,:]=m[order['mixamorig_'+x]].T
    D={x:G[x][:3,:3]@rest[ib(x)][:3,:3].T for x in G}
    for x in D: D[x]/=np.cbrt(np.linalg.det(D[x]))
    for s in('Left','Right'):
      for i,(a,c,e) in enumerate((('Hips',s+'UpLeg',s+'Leg'),(s+'UpLeg',s+'Leg',s+'Foot'),(s+'Leg',s+'Foot',None))):
        ax=(rest[ib(e)][:3,3]-rest[ib(c)][:3,3]) if e else rest[ib(s+'Foot')][:3,3]-rest[ib(s+'Leg')][:3,3]
        t=abs(wrap(twist(D[a].T@D[c],ax/np.linalg.norm(ax))))
        if t>T[i]: T[i]=t; when[i]=k/15
    p=b.pose(row,order)
    for key,v in sec.items():
      ev=lambda q: np.sqrt(np.sort(np.linalg.eigvalsh(np.cov((q-q.mean(0)).T)))[1:])
      f=(ev(p[v])/ev(b.pos[v])).min(); 
      if f<W.get(key[1],(9,))[0]: W[key[1]]=(f,k/15)
    nr=b.normals(p)
    a=legv['Left']&(b.pos[:,1]<.18); c=legv['Right']&(b.pos[:,1]<.18)
    for u,v in((a,c),(c,a)):
      q=b.depth(p,nr,u,v)[0]*.8
      if (q>.02).sum()>2 and q.max()>X: X=q.max(); xt=k/15
  ok=T[0]<=100 and T[1]<=30 and T[2]<=60 and X<.03; bad+=not ok
  print(('OK   ' if ok else 'ŹLE  ')+f"{n:14s} {T[0]:4.0f}@{when[0]:.1f} {T[1]:4.0f}@{when[1]:.1f} {T[2]:4.0f}@{when[2]:.1f} | "+' '.join(f"{k} {v[0]:.2f}@{v[1]:.1f}" for k,v in W.items())+f" | {X*100:.1f} cm @{xt:.1f}")
print("WYNIK:", "OK" if not bad else f"{bad} ŹLE")
sys.exit(bad)
