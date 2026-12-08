"""Render reproducible del esquema parcial, con notación pata de cuervo."""
import heapq
import html
import math
import re
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).parent
SOURCE = Path(r'D:\Diplomado\Modulo 4\Backup\schema_produccion base de datos.sql')
sql = SOURCE.read_text(encoding='utf-8')
xml = ET.parse(OUT / 'modelo_principal_mesa_chapaca.drawio')
cells = xml.findall('.//mxCell')
names = [c.get('id') for c in cells if c.get('vertex') == '1' and c.get('id') != 'note']
relations = []
for child, field, parent, pk in re.findall(
    r'ALTER TABLE ONLY public\.(\w+)\s+ADD CONSTRAINT[^;]*?FOREIGN KEY \((\w+)\) REFERENCES public\.(\w+)\((\w+)\)', sql
):
    if child in names and parent in names:
        relations.append((child, field, parent, pk))

SCALE = 2
TW, RH, HH, GAPX, GAPY, PAD = 360, 18, 22, 105, 82, 55
fonts = {k: ImageFont.truetype('C:/Windows/Fonts/' + fn, size * SCALE)
         for k, fn, size in [('body', 'arial.ttf', 12), ('type', 'arial.ttf', 11),
                             ('head', 'arialbd.ttf', 13), ('key', 'arial.ttf', 10)]}
nodes = {}
for cell in cells:
    if cell.get('id') not in names:
        continue
    name = cell.get('id')
    fields = re.findall(r'<tr><td width="38">(.*?)</td><td width="155">(.*?)</td><td width="90">(.*?)</td></tr>', cell.get('value', ''))
    fields = [tuple(html.unescape(s) for s in row) for row in fields]
    nodes[name] = {'fields': fields, 'h': HH + RH * len(fields)}

# El núcleo original se amplía alrededor de sus relaciones, conservando
# columnas compactas y espacio suficiente para las líneas exteriores.
rows = [
    ['oauth_cuenta', 'usuarios', 'restaurante', 'ubicacion'],
    ['cuentas_auth', 'usuario_restaurante', 'mesa', 'imagen'],
    ['auditoria_evento', 'reservas', 'menu', 'horario_atencion'],
    ['reserva_historial_estado', 'resenas', 'plato', 'excepcion_horario'],
    ['dispositivo_push', 'notificacion', 'respuesta_resena', 'mesa_bloqueo_horario'],
]
y = PAD
for row in rows:
    maxh = max(nodes[n]['h'] for n in row)
    for col, name in enumerate(row):
        nodes[name].update(x=PAD + col * (TW + GAPX), y=y)
    y += maxh + GAPY
W, H = 2 * PAD + 4 * TW + 3 * GAPX, y - GAPY + PAD
im = Image.new('RGB', (W * SCALE, H * SCALE), 'white')
d = ImageDraw.Draw(im)
svg = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><rect width="100%" height="100%" fill="white"/>']

def line(points, color='#656565', width=.8):
    d.line([(round(x*SCALE), round(y*SCALE)) for x,y in points], fill=color, width=max(1,round(width*SCALE)))
    svg.append('<polyline points="'+' '.join(f'{x},{y}' for x,y in points)+f'" fill="none" stroke="{color}" stroke-width="{width}"/>')

def rect(box, fill, stroke=None):
    x,y,x2,y2=box
    d.rectangle(tuple(round(z*SCALE) for z in box),fill=fill,outline=stroke,width=1)
    svg.append(f'<rect x="{x}" y="{y}" width="{x2-x}" height="{y2-y}" fill="{fill}"'+(f' stroke="{stroke}" stroke-width=".8"' if stroke else '')+'/>')

def text(x,y,t,font='body',center=False):
    ff=fonts[font]
    if center:
        x-=d.textlength(t,font=ff)/SCALE/2
    d.text((round(x*SCALE),round(y*SCALE)),t,font=ff,fill='#222222')
    sizes={'body':12,'type':11,'head':13,'key':10}
    svg.append(f'<text x="{x}" y="{y+sizes[font]}" font-family="Arial,sans-serif" font-size="{sizes[font]}"'+(' font-weight="bold"' if font=='head' else '')+' fill="#222">'+html.escape(t)+'</text>')

# A* traza cada relación fuera de los cuadros; penaliza compartir tramos.
STEP=5
GW,GH=W//STEP+1,H//STEP+1
blocked=set()
for n in nodes.values():
    for gx in range((n['x']-7)//STEP,(n['x']+TW+8)//STEP+1):
        for gy in range((n['y']-7)//STEP,(n['y']+n['h']+8)//STEP+1): blocked.add((gx,gy))
used={}
ports={}

def route(a,b):
    start=(round(a[0]/STEP),round(a[1]/STEP)); goal=(round(b[0]/STEP),round(b[1]/STEP))
    q=[(0,0,start,None)]; costs={(start,None):0}; prev={}; end=None
    while q:
        _,cost,p,di=heapq.heappop(q)
        if cost!=costs.get((p,di)):continue
        if p==goal: end=(p,di);break
        for nd,(dx,dy) in enumerate([(1,0),(0,1),(-1,0),(0,-1)]):
            v=(p[0]+dx,p[1]+dy)
            if not(2<=v[0]<GW-2 and 2<=v[1]<GH-2) or (v in blocked and v not in [start,goal]):continue
            nc=cost+1+(3 if di is not None and di!=nd else 0)+used.get(v,0)*5
            key=(v,nd)
            if nc<costs.get(key,1e20):
                costs[key]=nc;prev[key]=(p,di)
                heapq.heappush(q,(nc+abs(v[0]-goal[0])+abs(v[1]-goal[1]),nc,v,nd))
    if end is None:raise RuntimeError('Sin ruta')
    pts=[]
    while end in prev:
        pts.append(end[0]);end=prev[end]
    pts.append(start);pts.reverse()
    for p in pts:used[p]=used.get(p,0)+1
    return [(p[0]*STEP,p[1]*STEP) for p in pts]

def port(name,toward,offset):
    n=nodes[name]; other=nodes[toward]
    side='right' if other['x']>n['x'] else 'left' if other['x']<n['x'] else ('bottom' if other['y']>n['y'] else 'top')
    k=(name,side);idx=ports.get(k,0);ports[k]=idx+1
    if side in ['left','right']:
        yy=n['y']+HH+12+(idx*18)%(n['h']-HH-3)
        x=n['x']+(TW if side=='right' else 0);v=(1 if side=='right' else -1,0);p=(x,yy)
    else:
        xx=n['x']+35+(idx*28)%(TW-60);v=(0,1 if side=='bottom' else -1);p=(xx,n['y']+(n['h'] if side=='bottom' else 0))
    return p,v,(p[0]+v[0]*25,p[1]+v[1]*25)

def symbol(p,v,many,optional):
    # p es el borde del cuadro; el símbolo se dibuja hacia afuera.
    ux,uy=v;px,py=-uy,ux
    def pt(a,b=0):return(p[0]+ux*a+px*b,p[1]+uy*a+py*b)
    if many:
        line([pt(0,-5),pt(10),pt(0,5)])
    else:line([pt(5,-5),pt(5,5)])
    if optional:
        cx,cy=pt(17);r=3.8
        d.ellipse(((cx-r)*SCALE,(cy-r)*SCALE,(cx+r)*SCALE,(cy+r)*SCALE),fill='white',outline='#656565',width=1)
        svg.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="white" stroke="#656565" stroke-width=".8"/>')
    else:line([pt(13,-5),pt(13,5)])

# Las claves únicas del SQL limitan reseñas/respuestas a como máximo una.
unique={('resenas','id_reserva'),('respuesta_resena','id_resena')}
endmarks=[]
for child,field,parent,pk in sorted(relations,key=lambda r:abs(nodes[r[0]]['x']-nodes[r[2]]['x'])+abs(nodes[r[0]]['y']-nodes[r[2]]['y'])):
    p,pv,pa=port(parent,child,0);c,cv,ca=port(child,parent,0)
    pts=route(pa,ca)
    # Las líneas cortas a los puertos se mantienen horizontales o verticales.
    pa2=pts[0];ca2=pts[-1]
    path=[p,pa,(pa2[0],pa[1]),pa2]+pts[1:]+[(ca2[0],ca[1]),ca,c]
    line(path)
    body=re.search(r'CREATE TABLE public\.'+child+r' \((.*?)\n\);',sql,re.S).group(1)
    definition=re.search(r'^\s*'+field+r'\s+(.+)$',body,re.M).group(1)
    endmarks.append((p,pv,False,'NOT NULL' not in definition))
    endmarks.append((c,cv,(child,field) not in unique,True))

for name,n in nodes.items():
    x,y=n['x'],n['y'];h=n['h']
    rect((x+3,y+3,x+TW+3,y+h+3),'#eeeeee')
    rect((x,y,x+TW,y+h),'white','#656565')
    line([(x,y+HH),(x+TW,y+HH)])
    line([(x+38,y+HH),(x+38,y+h)])
    line([(x+248,y+HH),(x+248,y+h)])
    title='Usuarios' if name=='usuarios' else name[0].upper()+name[1:]
    text(x+TW/2,y+3,title,'head',True)
    for j,(key,field,typ) in enumerate(n['fields']):
        yy=y+HH+j*RH+2
        text(x+3,yy,key,'key');text(x+43,yy,field);text(x+253,yy,typ,'type')
for args in endmarks:symbol(*args)
svg.append('</svg>')
(OUT/'diagrama_mesa_chapaca.svg').write_text(''.join(svg),encoding='utf-8')
im.save(OUT/'diagrama_mesa_chapaca.png',dpi=(300,300),optimize=True)
print('Imagen:',W*SCALE,H*SCALE,'Tablas:',len(nodes),'Relaciones:',len(relations))
