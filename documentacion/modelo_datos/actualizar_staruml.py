import base64
import copy
import json
import re
import uuid
import heapq
from collections import defaultdict
from pathlib import Path

out = Path(__file__).parent
original = json.loads(Path(r'C:\Users\villc\OneDrive\Desktop\Base de dats.mdj').read_text(encoding='utf-8-sig'))
sql = Path(r'D:\Diplomado\Modulo 4\Backup\schema_produccion base de datos.sql').read_text(encoding='utf-8')

def uid(): return base64.b64encode(uuid.uuid4().bytes).decode()
def ref(x): return {'$ref': x}
def walk(x):
    if isinstance(x, dict):
        yield x
        for v in x.values(): yield from walk(v)
    elif isinstance(x, list):
        for v in x: yield from walk(v)

old_model = next(x for x in original['ownedElements'] if x['_type'] == 'ERDDataModel')
template = next(x for x in walk(old_model) if x.get('_type') == 'ERDEntityView')
edge_template = next(x for x in walk(old_model) if x.get('_type') == 'ERDRelationshipView')
old_model['name'] = 'Modelo original (conservado)'
for d in old_model['ownedElements']:
    if d['_type'] == 'ERDDiagram': d['name'] = 'Diagrama original'

mid = uid()
model = {'_type':'ERDDataModel','_id':mid,'_parent':ref(original['_id']),
         'name':'Mesa Chapaca - modelo actualizado','ownedElements':[]}
tables = dict(re.findall(r'CREATE TABLE public\.(\w+) \((.*?)\n\);',sql,re.S))
fks = re.findall(r'ALTER TABLE ONLY public\.(\w+)\s+ADD CONSTRAINT[^;]*?FOREIGN KEY \((\w+)\) REFERENCES public\.(\w+)\((\w+)\)',sql)
keys = {}
for table, fields in re.findall(r'ALTER TABLE ONLY public\.(\w+)\s+ADD CONSTRAINT\s+\S+\s+PRIMARY KEY \(([^)]+)\)',sql):
    keys[table] = [f.strip() for f in fields.split(',')]
unique = set()
for table, fields in re.findall(r'CREATE UNIQUE INDEX \S+ ON public\.(\w+) USING btree \(([^)]+)\)',sql):
    if ',' not in fields: unique.add((table,fields.strip()))
for table, fields in re.findall(r'ALTER TABLE ONLY public\.(\w+)\s+ADD CONSTRAINT\s+\S+\s+UNIQUE \(([^)]+)\)',sql):
    if ',' not in fields: unique.add((table,fields.strip()))
entities = {}
for name, body in tables.items():
    eid = uid()
    entity = {'_type':'ERDEntity','_id':eid,'_parent':ref(mid),'name':name,
              'ownedElements':[],'columns':[]}
    for line in body.splitlines():
        line = line.strip().rstrip(',')
        m = re.match(r'(\w+)\s+(character varying(?:\(\d+\))?|timestamp (?:with|without) time zone|time without time zone|double precision|\w+)',line)
        if not m or m[1] == 'CONSTRAINT': continue
        field, typ = m.groups()
        if name == 'restaurante' and field == 'id_solicitud': continue
        typ = typ.replace('character varying','varchar').replace('timestamp with time zone','timestamptz').replace('timestamp without time zone','timestamp').replace('time without time zone','time')
        length = re.search(r'\((\d+)\)',typ)
        c = {'_type':'ERDColumn','_id':uid(),'_parent':ref(eid),'name':field,
             'type':re.sub(r'\(\d+\)','',typ),'length':length[1] if length else 0,
             'primaryKey':field in keys.get(name,[]),
             'foreignKey':any(t==name and f==field for t,f,_,_ in fks),
             'nullable':'NOT NULL' not in line,'unique':(name,field) in unique}
        entity['columns'].append(c)
    entities[name] = entity
    model['ownedElements'].append(entity)

relationships = []
for child, field, parent, pk in fks:
    col = next((c for c in entities[child]['columns'] if c['name']==field),None)
    if col is None: continue
    rid = uid()
    r = {'_type':'ERDRelationship','_id':rid,'_parent':ref(entities[parent]['_id']),
         'documentation':f'{child}.{field} -> {parent}.{pk}',
         'end1':{'_type':'ERDRelationshipEnd','_id':uid(),'_parent':ref(rid),
                 'reference':ref(entities[parent]['_id']),'cardinality':'0..1' if col['nullable'] else '1'},
         'end2':{'_type':'ERDRelationshipEnd','_id':uid(),'_parent':ref(rid),
                 'reference':ref(entities[child]['_id']),'cardinality':'0..1' if (child,field) in unique else '0..*'}}
    entities[parent]['ownedElements'].append(r)
    relationships.append((r,parent,child))

def connection_routes(positions, links):
    """Rutas ortogonales con puertos únicos y obstáculos para todos los cuadros."""
    step=5
    blocked=set()
    for x,y,w,h in positions.values():
        for gx in range((x-12)//step,(x+w+12)//step+1):
            for gy in range((y-12)//step,(y+h+12)//step+1):blocked.add((gx,gy))
    maxx=(max(x+w for x,y,w,h in positions.values())+100)//step
    maxy=(max(y+h for x,y,w,h in positions.values())+100)//step
    assignments=defaultdict(list)
    ends={}
    for i,(r,a,b) in enumerate(links):
        ax,ay,aw,ah=positions[a];bx,by,bw,bh=positions[b]
        dx=(bx+bw/2)-(ax+aw/2);dy=(by+bh/2)-(ay+ah/2)
        if abs(dy)/390>abs(dx)/540:sa,sb=('B','T') if dy>0 else ('T','B')
        else:sa,sb=('R','L') if dx>0 else ('L','R')
        for role,name,side,other in [('a',a,sa,b),('b',b,sb,a)]:
            assignments[(name,side)].append((positions[other][0] if side in ['T','B'] else positions[other][1],i,role))
    for (name,side),items in assignments.items():
        x,y,w,h=positions[name];items.sort()
        for rank,(_,i,role) in enumerate(items):
            if side in ['L','R']:
                yy=round((y+20+(h-30)*(rank+1)/(len(items)+1))/step)*step
                xx=x+w if side=='R' else x
                ends[(i,role)]=((xx,yy),(xx+(30 if side=='R' else -30),yy))
            else:
                xx=round((x+30+(w-60)*(rank+1)/(len(items)+1))/step)*step
                yy=y+h if side=='B' else y
                anchor=(yy+34)//step*step if side=='B' else (yy-30)//step*step
                ends[(i,role)]=((xx,yy),(xx,anchor))
    used=defaultdict(int)
    routes={}
    order=sorted(range(len(links)),key=lambda i:abs(positions[links[i][1]][0]-positions[links[i][2]][0])+abs(positions[links[i][1]][1]-positions[links[i][2]][1]))
    for i in order:
        p,pa=ends[i,'a'];q,qa=ends[i,'b']
        start=(pa[0]//step,pa[1]//step);goal=(qa[0]//step,qa[1]//step)
        queue=[(0,0,start,-1)];dist={(start,-1):0};prev={};last=None
        while queue:
            _,cost,pos,direction=heapq.heappop(queue)
            if cost!=dist.get((pos,direction)):continue
            if pos==goal:last=(pos,direction);break
            for nd,(dx,dy) in enumerate([(1,0),(0,1),(-1,0),(0,-1)]):
                nxt=(pos[0]+dx,pos[1]+dy)
                if not(2<=nxt[0]<=maxx and 2<=nxt[1]<=maxy) or nxt in blocked:continue
                # Compartir tramos es costoso; permite cruces puntuales.
                nc=cost+1+(4 if direction not in [-1,nd] else 0)+used[nxt]*12
                key=(nxt,nd)
                if nc<dist.get(key,10**12):
                    dist[key]=nc;prev[key]=(pos,direction)
                    heapq.heappush(queue,(nc+abs(nxt[0]-goal[0])+abs(nxt[1]-goal[1]),nc,nxt,nd))
        assert last is not None,'No se pudo trazar una relación'
        path=[]
        while last in prev:path.append(last[0]);last=prev[last]
        path.append(start);path.reverse()
        for v in path:used[v]+=1
        points=[p]+[(x*step,y*step) for x,y in path]+[q]
        clean=[]
        for point in points:
            if clean and point==clean[-1]:continue
            while len(clean)>1 and ((clean[-2][0]==clean[-1][0]==point[0]) or (clean[-2][1]==clean[-1][1]==point[1])):clean.pop()
            clean.append(point)
        # Ningún tramo puede atravesar el interior de una entidad.
        for (x1,y1),(x2,y2) in zip(clean,clean[1:]):
            assert x1==x2 or y1==y2
            for name,(x,y,w,h) in positions.items():
                if x1==x2:cross=x<x1<x+w and max(min(y1,y2),y)<min(max(y1,y2),y+h)
                else:cross=y<y1<y+h and max(min(x1,x2),x)<min(max(x1,x2),x+w)
                assert not cross,f'Una conexión atraviesa {name}'
        routes[i]=clean
    return routes

def diagram(title, names, ncols):
    did=uid(); d={'_type':'ERDDiagram','_id':did,'_parent':ref(mid),'name':title,'ownedViews':[]}
    views={}; positions={}; y=60
    core={'usuarios':(1,2),'restaurante':(3,2),'usuario_restaurante':(2,2),
          'reservas':(2,3),'mesa':(3,3),'resenas':(1,1),'respuesta_resena':(2,1),
          'cuentas_auth':(0,1),'oauth_cuenta':(0,2),'auditoria_evento':(0,3),
          'dispositivo_push':(0,4),'notificacion':(1,4),'reserva_historial_estado':(1,3),
          'imagen':(3,1),'ubicacion':(4,2),'horario_atencion':(4,3),
          'excepcion_horario':(4,4),'mesa_bloqueo_horario':(3,4),
          'menu':(4,1),'plato':(4,0)}
    if len(names)>20:core={k:(x+1,y+1) for k,(x,y) in core.items()};ncols=7
    else:ncols=5
    occupied=set(core.values())
    for name in names:
        if name in core:continue
        neighbors=[core[b if a==name else a] for _,a,b in relationships if (a==name and b in core) or (b==name and a in core)]
        choices=[(x,y) for y in range(7) for x in range(ncols) if (x,y) not in occupied]
        slot=min(choices,key=lambda s:sum(abs(s[0]-a)+abs(s[1]-b) for a,b in neighbors) if neighbors else s[1]*ncols+s[0])
        core[name]=slot;occupied.add(slot)
    for rowindex in range(max(core[n][1] for n in names)+1):
        row=[n for n in names if core[n][1]==rowindex]
        if not row:continue
        for name in row:
            i=core[name][0]
            entity=entities[name];x=60+i*540;w=360;h=31+15*len(entity['columns'])
            vid,nid,cid=uid(),uid(),uid()
            label={'_type':'LabelView','_id':nid,'_parent':ref(vid),'font':'Arial;13;1','parentStyle':True,
                   'left':x,'top':y+5,'width':w,'height':13,'text':name}
            compartment={'_type':'ERDColumnCompartmentView','_id':cid,'_parent':ref(vid),'model':ref(entity['_id']),
                         'font':'Arial;13;0','parentStyle':True,'left':x,'top':y+23,'width':w,'height':h-23,
                         'subViews':[]}
            for j,col in enumerate(entity['columns']):
                compartment['subViews'].append({'_type':'ERDColumnView','_id':uid(),'_parent':ref(cid),
                    'model':ref(col['_id']),'font':'Arial;13;0','parentStyle':True,
                    'left':x+5,'top':y+28+j*15,'width':w-10,'height':13})
            view=copy.deepcopy(template)
            view.update(_id=vid,_parent=ref(did),model=ref(entity['_id']),subViews=[label,compartment],
                        left=x,top=y,width=w,height=h,nameLabel=ref(nid),columnCompartment=ref(cid))
            d['ownedViews'].append(view);views[name]=vid;positions[name]=(x,y,w,h)
        y+=max(31+15*len(entities[name]['columns']) for name in row)+135
    links=[r for r in relationships if r[1] in views and r[2] in views]
    routes=connection_routes(positions,links)
    for i,(r,parent,child) in enumerate(links):
        edge=copy.deepcopy(edge_template); mapping={z['_id']:uid() for z in walk(edge) if '_id' in z}
        for z in walk(edge):
            if '_id' in z:z['_id']=mapping[z['_id']]
            if '$ref' in z and z['$ref'] in mapping:z['$ref']=mapping[z['$ref']]
        edge['_parent']=ref(did);edge['model']=ref(r['_id']);edge['tail']=ref(views[parent]);edge['head']=ref(views[child])
        points=routes[i]
        edge['points']=';'.join(f'{x}:{y}' for x,y in points)
        for z in edge['subViews']:
            z['visible']=False;z['left']=points[0][0];z['top']=points[0][1]
        d['ownedViews'].append(edge)
    model['ownedElements'].insert(0,d)
    return d

principal=['usuarios','restaurante','usuario_restaurante','mesa','menu','reservas','plato','horario_atencion',
           'resenas','respuesta_resena','reserva_historial_estado','notificacion','excepcion_horario',
           'mesa_bloqueo_horario','imagen','ubicacion','oauth_cuenta','cuentas_auth','auditoria_evento','dispositivo_push']
diagram('02 - Modelo principal ampliado',principal,4)
full=diagram('01 - Todas las tablas del respaldo',principal+[n for n in tables if n not in principal],5)
original['ownedElements'].append(model)
original['name']='Mesa Chapaca - base de datos actualizada'

# Valida la integridad de los identificadores y referencias antes de entregar.
objects=list(walk(original)); ids=[z['_id'] for z in objects if '_id' in z]
assert len(ids)==len(set(ids)), 'Identificadores duplicados'
missing={z['$ref'] for z in objects if '$ref' in z}-set(ids)
assert not missing, f'Referencias inexistentes: {missing}'
assert len(entities)==len(tables)
target=out/'Base_de_datos_Mesa_Chapaca_centralizada.mdj'
target.write_text(json.dumps(original,ensure_ascii=False,indent=2),encoding='utf-8')
print(f'Generado: {target}\nTablas del respaldo: {len(entities)}; relaciones: {len(relationships)}; referencias verificadas.')
