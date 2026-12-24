# Política de seguridad

## Reportar una vulnerabilidad
No abras un issue público. Escríbeme por GitHub (perfil DiegoFranciscoG) con los pasos para
reproducir el problema. Respondo en un máximo de 7 días.

Si encuentras un error en las señales de alarma o en los cuidados de la fiebre, trátalo igual: es
más urgente que una falla del código.

## Modelo de amenazas

| Riesgo | Cómo se reduce |
|---|---|
| Que se sepa quién está enfermo en una casa | Lo anotado vive en el navegador de quien lo escribe. No hay servidor ni analítica, y una prueba comprueba que no sale ninguna petición. Se borra con un botón |
| Que alguien confíe en la app y no vaya al hospital | Una sola señal de alarma manda a emergencias. Los niños de hasta un año, los mayores desde los 65, las embarazadas y quienes tienen otra enfermedad van al médico desde el primer día. La página dice que no diagnostica |
| Un número mal leído de la gaceta | Todas las cuentas tienen que cuadrar con la tabla oficial. Si una falla, no se guarda nada y la página avisa |
| Un pronóstico que no sirve | Se examina con cada gaceta, por distancia y por provincia. Donde no le gana a la regla simple, no se publica |
| Una gaceta alterada que ataque a quien la lee | Solo se descarga del dominio del Ministerio, por HTTPS y con tope de 30 MB. La abre Poppler en un trabajo con tiempo límite y sin permiso para escribir en el repositorio |
| Código ajeno en la página | Política de contenido sin orígenes externos. Letras, imágenes y mapa van dentro |

## Lo que no cubre
- Quien use el mismo teléfono y navegador puede ver lo anotado.
- Si el Ministerio publica un número equivocado y su tabla coincide con la curva, brote lo repite.
- La búsqueda de emergencias cercanas abre Google Maps en otra pestaña, con sus propias reglas.

## Prácticas aplicadas
- Sin claves, sin cuentas y sin variables secretas.
- Permisos mínimos por trabajo en GitHub Actions, dependencias con versión exacta y revisión mensual de Dependabot.
- Contenedor sin root, de solo lectura y sin privilegios. gitleaks y Trivy en cada cambio.
