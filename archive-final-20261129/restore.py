#!/usr/bin/env python3
"""Authenticate and decrypt the private Viz closure archive using Python + OpenSSL."""
import argparse,getpass,hashlib,hmac,json,subprocess,tempfile
from pathlib import Path

def restore(folder,password,output=None):
    meta=json.loads((folder/'manifest.json').read_text())
    if meta['format']!='viz-closure-v1':raise ValueError('Unsupported archive format')
    auth=hmac.new(hmac.new(password.encode(),b'viz-closure-auth-v1',hashlib.sha256).digest(),digestmod=hashlib.sha256)
    digest=hashlib.sha256()
    with tempfile.TemporaryDirectory(prefix='viz-restore-') as tmp:
        cipher=Path(tmp)/'backup.enc'
        with cipher.open('wb') as dest:
            for part in meta['parts']:
                p=folder/part['name']
                if p.name!=part['name'] or p.parent!=folder:raise ValueError('Unsafe part name')
                h=hashlib.sha256();count=0
                with p.open('rb') as src:
                    for b in iter(lambda:src.read(1024*1024),b''):
                        h.update(b);auth.update(b);digest.update(b);dest.write(b);count+=len(b)
                if count!=part['bytes'] or h.hexdigest()!=part['sha256']:raise ValueError('Corrupt archive part: '+p.name)
        if digest.hexdigest()!=meta['ciphertext_sha256']:raise ValueError('Ciphertext hash mismatch')
        if not hmac.compare_digest(auth.hexdigest(),meta['ciphertext_hmac_sha256']):raise ValueError('Wrong password or modified archive')
        if output is None:
            print('PASS: all parts and archive authentication verified');return
        if output.exists():raise ValueError('Output already exists; refusing to replace it')
        args=['openssl','enc','-d','-aes-256-cbc','-pbkdf2','-iter',str(meta['iterations']),'-md','sha256','-in',str(cipher),'-out',str(output),'-pass','stdin']
        help_text=subprocess.run(['openssl','enc','-help'],capture_output=True,text=True)
        if '-saltlen' in help_text.stdout+help_text.stderr:args+=['-saltlen',str(meta['salt_bytes'])]
        subprocess.run(args,input=(password+'\n').encode(),check=True)
        h=hashlib.sha256()
        with output.open('rb') as f:
            for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
        if h.hexdigest()!=meta['plaintext_sha256']:raise ValueError('Decrypted archive hash mismatch')
        print('PASS: authenticated archive decrypted and SHA-256 verified:',output)

if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--folder',type=Path,default=Path(__file__).resolve().parent)
    ap.add_argument('--output',type=Path,help='Write backup.tar.gz; omit to verify only')
    ap.add_argument('--password-file',type=Path,help='Optional private password file; otherwise prompt securely')
    args=ap.parse_args()
    password=args.password_file.read_text().strip() if args.password_file else getpass.getpass('Archive password: ')
    restore(args.folder.resolve(),password,args.output)
