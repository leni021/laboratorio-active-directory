#!/bin/sh
# IP fija del servidor de GLPI. Correr como root: sh preparar-red.sh [servidor DNS]
# Antes de tener el dominio usa un DNS publico; despues, el controlador de dominio (10.0.2.10).
set -eu
DNS="${1:-10.0.2.10}"
PLACA="$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')"
ifdown "$PLACA" 2>/dev/null || true
cat > /etc/network/interfaces <<RED
auto lo
iface lo inet loopback

auto $PLACA
iface $PLACA inet static
    address 10.0.2.20/24
    gateway 10.0.2.1
RED
ip addr flush dev "$PLACA"
ifup "$PLACA"
printf 'search lab.internal\nnameserver %s\n' "$DNS" > /etc/resolv.conf
echo "Red lista: $PLACA con 10.0.2.20 y DNS $DNS"
