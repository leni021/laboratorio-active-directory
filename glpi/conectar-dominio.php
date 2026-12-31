<?php
// Conecta GLPI con Active Directory y cambia las claves de fabrica.
// Correr en /var/www/glpi como www-data. Lee la clave por la entrada estandar: no queda escrita en ningun archivo.
require '/var/www/glpi/vendor/autoload.php';
(new \Glpi\Kernel\Kernel())->boot();

$clave = rtrim((string) fgets(STDIN), "\r\n");
if (strlen($clave) < 10) { fwrite(STDERR, "La clave tiene que tener 10 caracteres o mas.\n"); exit(1); }

$datos = [
    'name'          => 'lab.internal',
    'host'          => 'ldaps://dc01.lab.internal',
    'port'          => 636,
    'basedn'        => 'OU=SurInsumos,DC=lab,DC=internal',
    'rootdn'        => 'svc_glpi@lab.internal',
    'rootdn_passwd' => $clave,
    'condition'     => '(&(objectClass=user)(objectCategory=person)(!(userAccountControl:1.2.840.113556.1.4.803:=2)))',
    'login_field'   => 'samaccountname',
    'sync_field'    => 'objectguid',
    'use_tls'       => 0,
    'use_dn'        => 1,
    'is_active'     => 1,
    'is_default'    => 1,
    'realname_field'  => 'sn',
    'firstname_field' => 'givenname',
    'title_field'     => 'title',
    'group_search_type' => 0,
    'group_field'       => 'memberof',
];
$ldap = new AuthLDAP();
if ($ldap->getFromDBByCrit(['name' => $datos['name']])) {
    $ok = $ldap->update(['id' => $ldap->getID()] + $datos);
} else {
    $ok = $ldap->add($datos);
}
echo $ok ? "Directorio lab.internal configurado.\n" : "No se pudo guardar el directorio.\n";

global $DB;
foreach (['glpi', 'tech', 'normal', 'post-only'] as $u) {
    $DB->update('glpi_users', ['password' => Auth::getPasswordHash($clave)], ['name' => $u, 'authtype' => Auth::DB_GLPI]);
}
echo "Claves de fabrica cambiadas.\n";
exit($ok ? 0 : 1);
