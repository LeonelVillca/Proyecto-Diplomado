# Cancelación por falta de confirmación

Las reservas pendientes se cancelan 30 minutos antes de su hora programada,
usando la zona horaria del restaurante. El backend comprueba el vencimiento
al arrancar y cada 30 segundos. Las reservas confirmadas quedan excluidas.

Se guarda `motivo_cancelacion` y, si la reserva pertenece a un usuario de la
app, se crea el aviso `reserva_sin_confirmar`. La cancelación y el aviso son
atómicos. Se emite el cambio por Socket.IO y se intenta enviar el push después
de persistir. La falta de Firebase o de permiso push no elimina el aviso de
la bandeja. No se envían avisos al teléfono de reservas externas.

No se permiten solicitudes nuevas ni confirmaciones cuando ya quedan
30 minutos o menos. Los selectores de reservas móvil y web excluyen esas horas.

## Aplicación manual

Aplicar primero la migración de canales si aún está pendiente. Después,
ejecutar `migrations/20261204-reservas-vencimiento.sql` en la base correspondiente,
o desde Backend usar:

```powershell
npm run migrate:reservas-vencimiento -- --local-only
```

Para producción el ejecutor requiere `--apply` en lugar de `--local-only`.
Aplicar la migración antes de arrancar el backend actualizado. Al arrancar,
también se cancelan solicitudes antiguas cuyo plazo ya terminó.

## Llegada e inasistencia

El administrador puede registrar la llegada de una reserva confirmada desde
15 minutos antes de la hora acordada hasta 15 minutos después, inclusive. Pasado ese límite,
puede marcarla manualmente como `no_asistio` si no se registró una llegada.
El sistema no marca inasistencias automáticamente. Las reservas con llegada
se finalizan al concluir su duración programada; las marcadas como inasistencia
dejan de bloquear la mesa porque la disponibilidad solo considera estados
`pendiente` y `confirmada`.

Al registrar `no_asistio`, se guarda una notificación para el cliente y se
intenta enviar un aviso push. Las reservas externas sin cuenta de usuario no
reciben notificaciones de la app.

Aplicar `migrations/20261206-reservas-asistencia.sql` antes de arrancar el
backend actualizado. Desde Backend:

```powershell
npm run migrate:reservas-asistencia -- --local-only
npm run migrate:reservas-inasistencia -- --local-only
```

## Verificación

Las pruebas de reservas verifican el límite exacto, el bloqueo de confirmaciones
tardías, la cancelación, el evento y el aviso. Las pruebas Flutter comprueban
los horarios permitidos y el formulario.

Existe además `node test/reservas-vencimiento.postgres.cjs` para validar el SQL
real tras `npm run build`. Requiere el clúster dedicado E3 en el puerto 55433;
comprueba su directorio y usa únicamente tablas temporales. Esta prueba adicional
no se ejecutó durante la implementación porque no se autorizó iniciar ese clúster.
