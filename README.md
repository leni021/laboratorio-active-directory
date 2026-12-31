# Laboratorio de soporte: Active Directory + GLPI

Mesa de ayuda de una empresa ficticia, Sur Insumos, armada en máquinas virtuales. Cada reclamo entra como ticket en GLPI, se resuelve en Active Directory y se cierra documentado.

## Estado

- [x] Scripts de Active Directory escritos, con la sintaxis revisada
- [x] Instalador de GLPI 12.0.3 probado en Ubuntu 24.04
- [ ] Dominio armado y verificado en DC01
- [ ] GLPI conectado al dominio
- [ ] PC01 unida al dominio
- [ ] Seis casos resueltos y documentados en `tickets/`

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
- Contraseñas de 12 caracteres y bloqueo de 15 minutos al quinto intento fallido.
- GPO de equipo (aviso legal, bloqueo de pantalla, sin pendrives) y de usuario (sin Panel de control).
- Soporte N1 con permiso para resetear claves y desbloquear cuentas, sin ser administrador.
- GLPI con ingreso de los usuarios del dominio por LDAPS.
- Seis reclamos simulados, con un comprobador que avisa si quedaron resueltos.

## Cómo se arma

En DC01, en una consola de PowerShell como Administrador y en este orden:

| Paso | Script | Qué hace |
|---|---|---|
| 1 | `01-preparar-servidor.ps1` | IP fija, nombre y roles. Reinicia |
| 2 | `02-crear-dominio.ps1` | Crea el dominio. Reinicia |
| 3 | `03-politicas.ps1` | Unidades organizativas, contraseñas, GPO y DNS |
| 4 | `04-cargar-empresa.ps1` | Usuarios, grupos, carpetas y delegación |
| 5 | `06-verificar.ps1` | Comprueba que todo responda |
| 6 | `07-conectar-glpi.ps1` | Certificado y cuenta de servicio para GLPI |

En GLPI01, como root: `bash instalar-glpi.sh` y después `bash instalar-glpi.sh --dominio`.

Los scripts piden las contraseñas en pantalla. Ninguna queda guardada en el repositorio.

## Cómo se practica

`05-practicar-casos.ps1` provoca una falla y muestra solo lo que diría el usuario. Al terminar, `-Comprobar` revisa la solución. Los tickets resueltos se guardan en `tickets/` con la plantilla.
