# Laboratorio de soporte: Active Directory + GLPI

Mesa de ayuda de una empresa ficticia, Sur Insumos, armada en máquinas virtuales. Cada reclamo entra como ticket en GLPI, se resuelve en Active Directory y se cierra documentado.

## Estado

- [x] Dominio `lab.internal` armado en DC01, con las nueve comprobaciones en OK
- [x] GLPI 12.0.3 instalado en GLPI01 y conectado al dominio por LDAPS
- [x] Doce usuarios importados del dominio a GLPI
- [ ] PC01 unida al dominio
- [ ] Seis casos resueltos y documentados en `tickets/`

Comprobación del dominio, con `06-verificar.ps1`:

![Nueve comprobaciones del dominio en OK](capturas/dominio-verificado.png)

Conexión de GLPI con el dominio e importación de usuarios:

![GLPI importa doce usuarios del dominio](capturas/glpi-usuarios.png)

Ingreso a la mesa de ayuda desde DC01, con el dominio como origen del acceso:

![Pantalla de ingreso de GLPI con el origen lab.internal](capturas/glpi-ingreso.png)

## Entorno

| Equipo | Sistema | IP | Función |
|---|---|---|---|
| DC01 | Windows Server 2025 (evaluación) | 10.0.2.10 | Active Directory, DNS y carpetas compartidas |
| GLPI01 | Debian 13 | 10.0.2.20 | GLPI 12, mesa de ayuda |
| PC01 | Windows 11 Enterprise (evaluación) | por DHCP | Puesto de un usuario, unido al dominio |

Dominio `lab.internal`, en una red NAT de VirtualBox. Usuarios y empresa son inventados.

## Qué incluye

- Doce usuarios en cuatro áreas, cargados desde un CSV.
- Permisos por grupo: usuario → grupo del área → grupo con el permiso → carpeta. Cada área ve solo la suya.
- Contraseñas de 10 caracteres o más y bloqueo de 15 minutos al quinto intento fallido.
- GPO de equipo (aviso legal, bloqueo de pantalla, sin pendrives) y de usuario (sin Panel de control).
- Soporte N1 con permiso para resetear claves y desbloquear cuentas, sin ser administrador.
- GLPI con ingreso de los usuarios del dominio por LDAPS.
- Seis reclamos simulados, con un comprobador que avisa si quedaron resueltos.

## Cómo se arma

En DC01, como Administrador, `00-todo.ps1` hace los seis pasos: pide la contraseña una vez y sigue solo después de cada reinicio. También se pueden correr uno por uno:

| Paso | Script | Qué hace |
|---|---|---|
| 1 | `01-preparar-servidor.ps1` | IP fija, nombre y roles. Reinicia |
| 2 | `02-crear-dominio.ps1` | Crea el dominio. Reinicia |
| 3 | `03-politicas.ps1` | Unidades organizativas, contraseñas, GPO y DNS |
| 4 | `04-cargar-empresa.ps1` | Usuarios, grupos, carpetas y delegación |
| 5 | `06-verificar.ps1` | Comprueba que todo responda |
| 6 | `07-conectar-glpi.ps1` | Certificado y cuenta de servicio para GLPI |

En GLPI01, como root: `sh preparar-red.sh 1.1.1.1`, `bash instalar-glpi.sh`, y con el dominio listo `sh preparar-red.sh` y `bash instalar-glpi.sh --dominio`. El último paso muestra la huella del certificado: hay que compararla con la de DC01 antes de aceptar. Después, `runuser -u www-data -- php conectar-dominio.php` carga el directorio en GLPI y cambia las claves de fábrica.

Los scripts piden las contraseñas en pantalla. Ninguna queda guardada en el repositorio. Mientras corre, `00-todo.ps1` guarda la de Administrador en el registro para poder iniciar sesión solo, y la borra al terminar: es para un laboratorio, no para producción.

## Cómo se practica

`05-practicar-casos.ps1` provoca una falla y muestra solo lo que diría el usuario. Al terminar, `-Comprobar` revisa la solución. Los tickets resueltos se guardan en `tickets/` con la plantilla.

## Problemas que aparecieron

| Síntoma | Causa | Solución |
|---|---|---|
| La máquina de Windows Server quedaba en negro al arrancar | VirtualBox funcionando sobre Hyper-V, con UEFI | Usar BIOS |
| Debian se congelaba al particionar | Mismo motivo, con dos procesadores | Dejarle uno |
| Dominio creado, pero sin SYSVOL ni NETLOGON | La replicación DFS no terminó de iniciar en el primer arranque | `Restart-Service DFSR` |
| Windows se reiniciaba solo al activar LDAPS | Se reiniciaba el servicio NTDS en caliente | Crear el certificado y reiniciar el servidor |
| El script no encontraba la unidad `AD:` | PowerShell cargó el módulo antes de que el dominio respondiera | Crear la unidad desde el script |
