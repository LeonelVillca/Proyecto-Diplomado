import re
from pathlib import Path

out=Path(__file__).parent
sql=Path(r'D:\Diplomado\Modulo 4\Backup\schema_produccion base de datos.sql').read_text(encoding='utf-8')
old=Path(r'C:\Users\villc\.codex\attachments\6d781ee5-4155-4307-82fc-ef1ea0ec538f\Texto pegado.txt').read_text(encoding='utf-8-sig')
tables=dict(re.findall(r'CREATE TABLE public\.(\w+) \((.*?)\n\);',sql,re.S))
names=['usuarios','restaurante','usuario_restaurante','menu','plato','mesa','reservas','horario_atencion','resenas','respuesta_resena','reserva_historial_estado','notificacion','dispositivo_push','excepcion_horario','mesa_bloqueo_horario','imagen','ubicacion','cuentas_auth','oauth_cuenta','auditoria_evento']
fks={(t,f):(p,k) for t,f,p,k in re.findall(r'ALTER TABLE ONLY public\.(\w+)\s+ADD CONSTRAINT[^;]*?FOREIGN KEY \((\w+)\) REFERENCES public\.(\w+)\((\w+)\)',sql)}
pks={t:{x.strip() for x in f.split(',')} for t,f in re.findall(r'ALTER TABLE ONLY public\.(\w+)\s+ADD CONSTRAINT\s+\S+\s+PRIMARY KEY \(([^)]+)\)',sql)}
desc={}
for m in re.finditer(r'\\caption\{Diccionario de datos de la entidad (.*?)\}(.+?)\\end\{xltabular\}',old,re.S):
    table=m[1].replace('\\_','_').lower();body=m[2]
    for line in re.finditer(r'(?m)^\s*([\w\\{}]+)\s*&\s*([^&\n]+)\s*&\s*([^&\n]+)\s*&\s*([^&\n]+)\s*&\s*(.*?)\\\\\s*\\hline',body,re.S):
        field=line[1].replace('\\_','_').replace('\\allowbreak{}','').strip()
        if field.startswith('textbf'):continue
        desc[(table,field)]=' '.join(line[5].split())

specific={
('restaurante','zona_horaria'):'Zona horaria del establecimiento. Valor por defecto: America/La\_Paz.',
('mesa','estado_hasta'):'Fecha y hora hasta la cual se mantiene el estado temporal de la mesa.',
('plato','precio'):'Precio del plato; debe ser mayor o igual que cero.',
('reservas','id_usuario'):'Cliente asociado a la reserva móvil. Es nulo en reservas registradas por el restaurante.',
('reservas','estado'):'Estado: pendiente, confirmada, rechazada, finalizada, cancelada o no\_asistio. Valor inicial: pendiente.',
('reservas','origen'):'Canal: app, telefono, whatsapp o presencial. Valor por defecto: app.',
('reservas','nombre_contacto'):'Nombre del comensal para reservas registradas fuera de la aplicación.',
('reservas','telefono_contacto'):'Teléfono del comensal; requerido por la restricción de canal para teléfono o WhatsApp.',
('reservas','motivo_cancelacion'):'Motivo de cancelación registrado por el cliente, el restaurante o el sistema.',
('reservas','fecha_llegada'):'Fecha y hora de llegada registradas por el administrador.',
('reservas','fecha_confirmacion'):'Fecha y hora de la primera confirmación, utilizada para calcular el tiempo de confirmación.',
('reservas','fecha_cancelacion'):'Fecha y hora en que se registra la cancelación.',
('resenas','comentario'):'Texto opcional de la reseña.',
('resenas','calificacion'):'Puntuación otorgada al restaurante; debe estar entre 1 y 5.',
('resenas','fecha'):'Fecha y hora de registro de la reseña; valor inicial: now().',
('resenas','id_reserva'):'Reserva asociada a la reseña. Es opcional y no puede asociarse a más de una reseña.',
('respuesta_resena','id_resena'):'Reseña respondida; existe como máximo una respuesta por reseña.',
('respuesta_resena','id_usuario_restaurante'):'Usuario que registra la respuesta; referencia a usuarios.id\_usuario.',
('respuesta_resena','texto'):'Contenido de la respuesta del administrador.',
('respuesta_resena','fecha_respuesta'):'Fecha y hora de la respuesta; valor inicial: now().',
('reserva_historial_estado','id_reserva_original'):'Identificador original de la reserva; se conserva aunque la referencia deje de estar disponible.',
('reserva_historial_estado','estado_anterior'):'Estado de la reserva antes del cambio.',
('reserva_historial_estado','estado_nuevo'):'Estado de la reserva después del cambio.',
('reserva_historial_estado','id_usuario'):'Usuario asociado al cambio; puede ser nulo.',
('reserva_historial_estado','origen'):'Identifica si el cambio se registró con usuario o desde el sistema.',
('reserva_historial_estado','fecha'):'Fecha y hora del cambio; valor inicial: now().',
('notificacion','tipo'):'Tipo de aviso asociado a un evento de reserva.',
('notificacion','titulo'):'Título de la notificación.',
('notificacion','mensaje'):'Contenido del aviso.',
('notificacion','creada_at'):'Fecha y hora de creación; valor inicial: now().',
('notificacion','leida_at'):'Fecha y hora de lectura; nulo mientras no se registre la lectura.',
('dispositivo_push','token'):'Identificador único de entrega de notificaciones push.',
('dispositivo_push','plataforma'):'Plataforma del dispositivo: android o ios.',
('dispositivo_push','actualizado_at'):'Fecha y hora de actualización del dispositivo; valor inicial: now().',
('excepcion_horario','fecha'):'Fecha a la que se aplica la excepción.',
('excepcion_horario','cerrado'):'Indica si el restaurante permanece cerrado en la fecha.',
('excepcion_horario','hora_inicio'):'Inicio del horario excepcional; nulo cuando el establecimiento está cerrado.',
('excepcion_horario','hora_fin'):'Fin del horario excepcional; debe ser posterior al inicio cuando hay atención.',
('excepcion_horario','motivo'):'Motivo opcional de la excepción.',
('mesa_bloqueo_horario','fecha'):'Fecha del bloqueo manual de la mesa.',
('mesa_bloqueo_horario','hora'):'Hora del bloqueo; junto con la mesa y la fecha integra la clave primaria.',
('mesa_bloqueo_horario','estado'):'Estado del bloqueo: ocupada o reservada.',
('imagen','url'):'Dirección o referencia de la imagen del restaurante.',
('ubicacion','direccion'):'Dirección del establecimiento.',
('ubicacion','latitud'):'Latitud geográfica; debe acompañarse de longitud cuando se registra.',
('ubicacion','longitud'):'Longitud geográfica; debe acompañarse de latitud cuando se registra.',
('cuentas_auth','password_hash'):'Hash de la contraseña; puede ser nulo.',
('cuentas_auth','ultimo_ingreso'):'Fecha y hora del último ingreso registrado.',
('cuentas_auth','intentos_fallidos'):'Número de intentos fallidos; valor inicial: 0.',
('cuentas_auth','estado'):'Indica si la cuenta de autenticación está activa.',
('cuentas_auth','session_version'):'Versión de sesión utilizada para el control de sesiones; valor inicial: 0.',
('oauth_cuenta','proveedor'):'Proveedor externo de autenticación.',
('oauth_cuenta','proveedor_id'):'Identificador del usuario en el proveedor externo.',
('oauth_cuenta','email_verificado'):'Indica si el proveedor verificó el correo electrónico.',
('auditoria_evento','accion'):'Método HTTP registrado: POST, PUT, PATCH o DELETE.',
('auditoria_evento','ruta'):'Ruta de la operación HTTP registrada.',
('auditoria_evento','id_recurso'):'Identificador del recurso cuando está disponible.',
('auditoria_evento','resultado'):'Resultado de la operación: success o failure.',
('auditoria_evento','codigo_estado'):'Código HTTP de la respuesta.',
('auditoria_evento','fecha'):'Fecha y hora del evento; valor inicial: now().',
}
def esc(s):return s.replace('_',r'\_\allowbreak{}')
def type_name(t):
 return t.replace('character varying','varchar').replace('timestamp with time zone','timestamptz').replace('timestamp without time zone','timestamp').replace('time without time zone','time')
parts=[r'% Diccionario correspondiente a las 20 entidades del diagrama principal.',r'% Vista parcial del esquema: se omite restaurante.id_solicitud por alcance.',r'% PK: clave primaria; FK: clave foránea; Nulo: permite valores NULL.', '']
count=0
for name in names:
 title=esc(name)
 parts += [f'% {name.upper()}',r'\begin{xltabular}{\textwidth}{|>{\raggedright\arraybackslash}p{2.8cm}|>{\raggedright\arraybackslash}p{2.4cm}|>{\centering\arraybackslash}p{1.2cm}|>{\centering\arraybackslash}p{1.2cm}|X|}',f'\\caption{{Diccionario de datos de la entidad {title}}}',f'\\label{{tab:diccionario_{name}}}\\\\',r'\hline',r'\textbf{Campo} & \textbf{Tipo} & \textbf{Clave} & \textbf{Nulo} & \textbf{Regla / descripción} \\',r'\hline',r'\endfirsthead',r'\hline',r'\textbf{Campo} & \textbf{Tipo} & \textbf{Clave} & \textbf{Nulo} & \textbf{Regla / descripción} \\',r'\hline',r'\endhead']
 for raw in tables[name].splitlines():
  raw=raw.strip().rstrip(',');m=re.match(r'(\w+)\s+(character varying(?:\(\d+\))?|timestamp (?:with|without) time zone|time without time zone|double precision|\w+)',raw)
  if not m or m[1]=='CONSTRAINT':continue
  field,typ=m.groups()
  if name=='restaurante' and field=='id_solicitud':continue
  key=('PK/FK' if field in pks.get(name,set()) and (name,field) in fks else 'PK' if field in pks.get(name,set()) else 'FK' if (name,field) in fks else '--')
  nullable='No' if 'NOT NULL' in raw or field in pks.get(name,set()) else 'Sí'
  if (name,field) in specific:description=specific[(name,field)]
  elif (name,field) in desc:description=desc[(name,field)]
  elif (name,field) in fks:
   target,ref=fks[(name,field)];description='Referencia a '+esc(target)+'.'+esc(ref)+'.'
  elif field in pks.get(name,set()):description='Identificador de '+esc(name)+'.'
  else:raise ValueError(f'Falta descripción {name}.{field}')
  parts += [f'{esc(field)} & {type_name(typ)} & {key} & {nullable} &',description+r' \\',r'\hline','']
  count+=1
 parts += [r'\end{xltabular}',r'{\footnotesize\textit{Fuente: elaboración propia.}}','']
 if name=='reservas':
  parts += ['La restricción de exclusión de PostgreSQL impide el solapamiento temporal de reservas pendientes o confirmadas para una misma mesa. La comprobación considera la fecha, la hora y la duración registradas.','']
 if name=='horario_atencion':
  parts += ['La base de datos controla el orden de las horas y restringe el solapamiento de franjas horarias del mismo restaurante y día de la semana.','']
target=out/'diccionario_datos_20_tablas.tex';target.write_text('\n'.join(parts),encoding='utf-8')
print(f'{len(names)} tablas, {count} campos: {target}')
