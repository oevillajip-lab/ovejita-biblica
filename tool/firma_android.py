#!/usr/bin/env python3
"""Arma la clave de firma de Android a partir de una frase secreta.

La misma frase da siempre la misma clave y el mismo certificado, así cada
versión del juego se instala encima de la anterior. La frase vive solo en el
secreto de GitHub ANDROID_SIGNING_SEED: ni la clave ni la frase están en el
código.

Uso (en la compilación):  python3 tool/firma_android.py SALIDA.p12
  Lee la frase de la variable ANDROID_SIGNING_SEED y escribe el almacén
  PKCS12 (alias "ovi"); su contraseña es la misma frase.
"""

import datetime
import hashlib
import os
import random
import sys

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID


def _is_probable_prime(n, rnd):
    if n < 2:
        return False
    for p in (2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37):
        if n % p == 0:
            return n == p
    d, s = n - 1, 0
    while d % 2 == 0:
        d //= 2
        s += 1
    for _ in range(48):
        a = rnd.randrange(2, n - 2)
        x = pow(a, d, n)
        if x in (1, n - 1):
            continue
        for _ in range(s - 1):
            x = pow(x, 2, n)
            if x == n - 1:
                break
        else:
            return False
    return True


def _prime(rnd, bits, e):
    while True:
        c = rnd.getrandbits(bits) | (1 << (bits - 1)) | (1 << (bits - 2)) | 1
        if c % e != 1 and _is_probable_prime(c, rnd):
            return c


def deterministic_key(seed: str) -> rsa.RSAPrivateKey:
    rnd = random.Random(hashlib.sha256(('ovi-firma:' + seed).encode()).digest())
    e = 65537
    while True:
        p, q = _prime(rnd, 1024, e), _prime(rnd, 1024, e)
        if p == q:
            continue
        n = p * q
        if n.bit_length() != 2048:
            continue
        phi = (p - 1) * (q - 1)
        d = pow(e, -1, phi)
        if p < q:
            p, q = q, p
        nums = rsa.RSAPrivateNumbers(
            p=p, q=q, d=d,
            dmp1=d % (p - 1), dmq1=d % (q - 1), iqmp=pow(q, -1, p),
            public_numbers=rsa.RSAPublicNumbers(e, n),
        )
        return nums.private_key()


def main():
    seed = os.environ.get('ANDROID_SIGNING_SEED', '')
    if len(seed) < 16:
        sys.exit('ANDROID_SIGNING_SEED falta o es muy corta (mínimo 16 caracteres).')
    key = deterministic_key(seed)
    name = x509.Name([
        x509.NameAttribute(NameOID.COMMON_NAME, 'Ovi aventura biblica'),
        x509.NameAttribute(NameOID.ORGANIZATION_NAME, 'Ovi'),
        x509.NameAttribute(NameOID.COUNTRY_NAME, 'PY'),
    ])
    # Todo fijo (fechas, número de serie) y firma RSA PKCS#1 v1.5, que es
    # determinista: el certificado sale idéntico en cada compilación.
    cert = (
        x509.CertificateBuilder()
        .subject_name(name)
        .issuer_name(name)
        .public_key(key.public_key())
        .serial_number(20261129)
        .not_valid_before(datetime.datetime(2026, 1, 1, tzinfo=datetime.timezone.utc))
        .not_valid_after(datetime.datetime(2125, 1, 1, tzinfo=datetime.timezone.utc))
        .sign(key, hashes.SHA256())
    )
    data = pkcs12.serialize_key_and_certificates(
        b'ovi', key, cert, None,
        serialization.BestAvailableEncryption(seed.encode()),
    )
    with open(sys.argv[1], 'wb') as f:
        f.write(data)
    fp = hashlib.sha256(cert.public_bytes(serialization.Encoding.DER)).hexdigest()
    print('Certificado de firma (sha256):', fp[:16] + '…')


if __name__ == '__main__':
    main()
