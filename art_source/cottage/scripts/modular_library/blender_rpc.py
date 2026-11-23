import argparse
import json
import socket
from pathlib import Path

def call(code,timeout=180):
    command={'type':'execute_code','params':{'code':code}}
    with socket.create_connection(('127.0.0.1',9876),timeout=10) as sock:
        sock.settimeout(timeout)
        sock.sendall(json.dumps(command).encode('utf-8'))
        result=b''
        while True:
            data=sock.recv(65536)
            if not data:
                raise RuntimeError('Blender connection closed')
            result+=data
            try:
                return json.loads(result.decode('utf-8'))
            except (ValueError,UnicodeDecodeError):
                continue

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--file')
    parser.add_argument('--code')
    parser.add_argument('--timeout',type=int,default=180)
    args=parser.parse_args()
    code=args.code
    if args.file:
        code=f"exec(compile(open({args.file!r}, encoding='utf-8').read(), {args.file!r}, 'exec'))"
    print(json.dumps(call(code,args.timeout),ensure_ascii=False))
