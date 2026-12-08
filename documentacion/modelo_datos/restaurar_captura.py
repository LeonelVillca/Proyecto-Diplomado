"""Amplía la captura original y sustituye solo los textos desde el MDJ."""
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT=Path(__file__).parent
SOURCE=Path(r'C:\Users\villc\AppData\Local\Temp\codex-clipboard-1a1327f6-1ee7-4c2a-bbf0-cfd5d16806af.png')
doc=json.loads((OUT/'Base_de_datos_Mesa_Chapaca_centralizada.mdj').read_text(encoding='utf-8'))
def walk(x):
    if isinstance(x,dict):
        yield x
        for v in x.values():yield from walk(v)
    elif isinstance(x,list):
        for v in x:yield from walk(v)
idx={x['_id']:x for x in walk(doc) if '_id' in x}
diagram=next(x for x in idx.values() if x.get('name')=='02 - Modelo principal ampliado')
original=Image.open(SOURCE).convert('RGB')
S=6
im=original.resize((original.width*S,original.height*S),Image.Resampling.LANCZOS)
# Una máscara de enfoque moderada afecta a las líneas originales, sin inferir datos.
im=im.filter(ImageFilter.UnsharpMask(radius=1.2,percent=110,threshold=4))
draw=ImageDraw.Draw(im)
def font(size,bold=False):
    return ImageFont.truetype('C:/Windows/Fonts/'+('arialbd.ttf' if bold else 'arial.ttf'),round(size*S))
def measure(text,f):return draw.textlength(text,font=f)/S
audit=[]
for view in diagram['ownedViews']:
    if view['_type']!='ERDEntityView':continue
    entity=idx[view['model']['$ref']]
    x=view['left']*.6-9;y=view['top']*.6-137.6
    w=view['width']*.6;h=view['height']*.6
    # Obtiene la posición de la división de tipos directamente de la captura.
    gray=original.convert('L'); top=round(y+16);bottom=round(y+h-2)
    candidates=range(round(x+60),round(x+w-48))
    divider=max(candidates,key=lambda xx:sum(gray.getpixel((xx,yy))<185 for yy in range(top,bottom)))
    # Mantiene los bordes exteriores, las sombras y todas las conexiones.
    draw.rectangle((round((x+1)*S),round((y+1)*S),round((x+w-1)*S),round((y+h-1)*S)),fill='white')
    header=y+13.8
    draw.line((round(x*S),round(header*S),round((x+w)*S),round(header*S)),fill='#686868',width=2)
    draw.line((divider*S,round(header*S),divider*S,round((y+h)*S)),fill='#686868',width=2)
    title=entity['name'];fh=font(7.4,True)
    draw.text(((x+w/2-measure(title,fh)/2)*S,(y+2)*S),title,font=fh,fill='#111111',anchor='lt')
    left=x+26
    for j,c in enumerate(entity['columns']):
        row=y+16.2+j*9
        markers=[]
        for prop,label in [('primaryKey','PK'),('foreignKey','FK'),('nullable','N'),('unique','U')]:
            if c.get(prop):markers.append(label)
        key=','.join(markers)
        typ=c['type']+(f"({c['length']})" if c.get('length') else '')
        fb=font(7.3);ft=font(7.1);fk=font(6.2)
        # Ajuste determinista para que ninguna cadena invada otra columna.
        size=7.3
        while measure(c['name'],fb)>divider-left-3:
            size-=.1;fb=font(size)
        size=7.1
        while measure(typ,ft)>x+w-divider-5:
            size-=.1;ft=font(size)
        draw.text(((x+2)*S,row*S),key,font=fk,fill='#111111',anchor='lt')
        draw.text((left*S,row*S),c['name'],font=fb,fill='#111111',anchor='lt')
        draw.text(((divider+3)*S,row*S),typ,font=ft,fill='#111111',anchor='lt')
        audit.append((entity['name'],c['name'],typ))
im.save(OUT/'Diagrama_02_HD_fiel.png',dpi=(300,300),optimize=True)
(OUT/'Diagrama_02_textos_verificados.json').write_text(json.dumps(audit,ensure_ascii=False,indent=2),encoding='utf-8')
print('Imagen:',im.size,'Tablas: 20; campos recuperados:',len(audit))
im.resize((2306,1406),Image.Resampling.LANCZOS).save(OUT/'revision_hd_fiel.png')
