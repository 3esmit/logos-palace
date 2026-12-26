#!/usr/bin/env python3
"""Build a private coturn configuration for a dedicated IPv4 relay."""

import argparse
import getpass
import grp
import ipaddress
import os
from pathlib import Path
import re
import sys

DIRECTORY = Path('/etc/palace-turn')

# Restrict peer destinations as well as the service's single listening address.
# Include link-local cloud metadata and the Azure platform virtual address.
BLOCK = (
    '0.0.0.0/8', '10.0.0.0/8', '100.64.0.0/10', '127.0.0.0/8',
    '169.254.0.0/16', '168.63.129.16/32', '172.16.0.0/12',
    '192.0.0.0/24', '192.0.2.0/24', '192.88.99.0/24', '192.168.0.0/16',
    '198.18.0.0/15', '198.51.100.0/24', '203.0.113.0/24',
    '224.0.0.0/4', '240.0.0.0/4', '::/0',
)


def configuration(host, local, public, secret, tls):
    if not re.fullmatch(r'[a-f0-9]{64}', secret):
        raise ValueError('Use 64 caracteres hexadecimais minúsculos em TURN_SECRET.')
    if len(host) > 253 or '.' not in host or not all(
            re.fullmatch('[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?', label)
            for label in host.split('.')):
        raise ValueError('Informe um nome DNS completo em letras minúsculas.')
    local = ipaddress.IPv4Address(local)
    public = ipaddress.IPv4Address(public)
    if not public.is_global or public.is_multicast or public.is_reserved:
        raise ValueError('O endereço externo precisa ser um IPv4 público.')
    if any((local.is_unspecified, local.is_loopback, local.is_link_local,
            local.is_multicast, local.is_reserved)):
        raise ValueError('Endereço de interface inadequado.')
    lines = [
        f'realm={host}', f'listening-ip={local}', f'relay-ip={local}',
        'listening-port=3478', 'min-port=49160', 'max-port=49359',
        'use-auth-secret', 'static-auth-secret=' + secret, 'fingerprint',
        'user-quota=32', 'total-quota=128', 'max-bps=131072',
        'bps-capacity=16777216', 'stale-nonce=600', 'no-cli',
        'no-tcp-relay', 'no-multicast-peers', 'no-dtls',
        'no-stun', 'no-rfc5780', 'no-software-attribute',
        'userdb=/var/lib/palace-turn/turndb', 'log-file=stdout',
    ]
    if public != local:
        lines.append(f'external-ip={public}/{local}')
    if tls:
        lines.extend(['tls-listening-port=5349', 'no-tlsv1', 'no-tlsv1_1',
                      f'cert={DIRECTORY}/fullchain.pem', f'pkey={DIRECTORY}/privkey.pem'])
    else:
        lines.append('no-tls')
    for cidr in BLOCK:
        network = ipaddress.ip_network(cidr)
        lines.append(f'denied-peer-ip={network.network_address}-{network.broadcast_address}')
    return '\n'.join(lines) + '\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('host')
    parser.add_argument('public')
    parser.add_argument('--local', help='IPv4 local caso haja NAT 1:1')
    parser.add_argument('--tls', action='store_true')
    args = parser.parse_args()
    if os.geteuid() != 0 or not sys.stdin.isatty():
        parser.error('Execute em um terminal no servidor dedicado, como administrador.')
    gid = grp.getgrnam('turnserver').gr_gid
    text = configuration(args.host, args.local or args.public, args.public,
                         getpass.getpass('TURN_SECRET (entrada oculta) '), args.tls)
    os.umask(0o077)
    DIRECTORY.mkdir(exist_ok=True)
    if DIRECTORY.is_symlink() or DIRECTORY.stat().st_uid != 0:
        parser.error('O diretório do serviço precisa pertencer ao administrador.')
    DIRECTORY.chmod(0o750)
    os.chown(DIRECTORY, 0, gid)
    if args.tls and not all((DIRECTORY / name).is_file()
                            for name in ('fullchain.pem', 'privkey.pem')):
        parser.error('Instale o certificado e a chave antes de usar --tls.')
    path = DIRECTORY / 'turnserver.conf'
    if path.exists():
        parser.error(f'{path} já existe. Preserve a configuração antes de substituí-la.')
    with path.open('x', encoding='ascii') as out:
        out.write(text)
        out.flush()
        os.fchown(out.fileno(), 0, gid)
        os.fchmod(out.fileno(), 0o640)
    address = f'turns:{args.host}:5349' if args.tls else f'turn:{args.host}:3478'
    print(f'TURN_URL={address}?transport=tcp')


if __name__ == '__main__':
    try:
        main()
    except ValueError as error:
        raise SystemExit(str(error))
