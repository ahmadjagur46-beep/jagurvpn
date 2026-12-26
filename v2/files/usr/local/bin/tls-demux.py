#!/usr/bin/env python3
# TLS demux 443: SSH- raw -> dropbear 109 ; HTTP/lainnya -> nginx 8443 plain
import socket, ssl, threading, select, sys, logging

LISTEN = ("0.0.0.0", 443)
DROPBEAR = ("127.0.0.1", 109)
NGINX = ("127.0.0.1", 18443)
GRPC_SSL = {"m.":31234,"v.":24456,"t.":33456,"s.":30310}
GRPC_PREFIXES = ("m.","v.","t.","s.")
CERT = "/etc/letsencrypt/live/vpn.jagurvpn.my.id/fullchain.pem"
KEY = "/etc/letsencrypt/live/vpn.jagurvpn.my.id/privkey.pem"

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
log = logging.getLogger("tls-demux")

ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
ctx.load_cert_chain(CERT, KEY)

def pipe(a, b):
    try:
        while True:
            d = a.recv(65536)
            if not d:
                break
            b.sendall(d)
    except Exception:
        pass
    try: a.shutdown(socket.SHUT_RDWR)
    except Exception: pass
    try: b.shutdown(socket.SHUT_RDWR)
    except Exception: pass

def parse_clienthello(b):
    # dukung ClientHello yang dipecah jadi beberapa TLS record (fragmentasi)
    try:
        i=0
        while i+5<=len(b):
            rt=b[i]
            rl=(b[i+3]<<8)|b[i+4]
            rec=b[i+5:i+5+rl]
            if rt==0x16 and len(rec)>=4 and rec[0]==0x01:
                b2=rec
                break
            i+=5+rl
        else:
            return None
        b=b2
    except Exception:
        return None
    if len(b)<5 or b[0]!=0x16: return None
    try:
        rl=(b[3]<<8)|b[4]; rec=b[5:5+min(rl,16384)]
        if len(rec)<4 or rec[0]!=0x01: return None
        hl=(rec[1]<<16)|(rec[2]<<8)|rec[3]; ch=rec[4:4+hl]
        p=34
        p+=1+ch[p]
        cs=(ch[p]<<8)|ch[p+1]; p+=2+cs
        p+=1+ch[p]
        data=ch[p+2:]
        sni=None; alpn=[]; i=0
        while i+4<=len(data):
            et=(data[i]<<8)|data[i+1]; el=(data[i+2]<<8)|data[i+3]; ext=data[i+4:i+4+el]
            if et==0x00 and len(ext)>5:
                l=(ext[3]<<8)|ext[4]; sni=ext[5:5+l].decode("latin1","ignore")
            if et==0x10 and len(ext)>2:
                l=(ext[0]<<8)|ext[1]; blob=ext[2:2+l]; j=0
                while j+2<=len(blob):
                    n=blob[j]; alpn.append(blob[j+1:j+1+n].decode("latin1","ignore")); j+=1+n
            i+=4+el
        return sni,alpn
    except Exception:
        return None

def handle(csock):
    try:
        # peek raw TLS ClientHello tanpa konsumsi (TCP FastOpen-friendly)
        csock.settimeout(6)
        peek=b""
        sni=None
        for _ in range(20):
            try:
                d=csock.recv(16384, socket.MSG_PEEK)
            except socket.timeout:
                break
            if not d:
                return
            peek=d
            info=parse_clienthello(peek) if peek[:1]==b"\x16" else None
            if info and info[0] is not None:
                sni=info[0].lower()
                if 'h2' in info[1]:
                    sni='m.'+sni  # ALPN h2 = gRPC -> jalur passthrough
                break
            if len(peek)>=4096:
                break
        if peek[:4]==b"SSH-":
            target=socket.create_connection(DROPBEAR,8)
            csock.settimeout(None)
            log.info("conn ssh-raw")
            t1=threading.Thread(target=pipe,args=(csock,target),daemon=True)
            t2=threading.Thread(target=pipe,args=(target,csock),daemon=True)
            t1.start(); t2.start(); t1.join(); t2.join()
            return
        if sni and sni.startswith(GRPC_PREFIXES):
            port=next(v for k,v in GRPC_SSL.items() if sni.startswith(k))
            target=socket.create_connection(("127.0.0.1",port),8)
            csock.settimeout(None)
            target.sendall(b"")  # noop
            log.info("conn grpc-passthrough %s", sni)
            t1=threading.Thread(target=pipe,args=(csock,target),daemon=True)
            t2=threading.Thread(target=pipe,args=(target,csock),daemon=True)
            t1.start(); t2.start(); t1.join(); t2.join()
            return
        tls=ctx.wrap_socket(csock,server_side=True)
        tls.settimeout(15)
        first = tls.recv(65536)
        if first.startswith(b"SSH-") or b"SSH-" in first[:64]:
            target = socket.create_connection(DROPBEAR, 8)
            kind = "ssh-direct"
            rest = first
        else:
            target = socket.create_connection(NGINX, 8)
            kind = "http"
            rest = first
        tls.settimeout(None)
        target.sendall(rest)
        log.info("conn %s", kind)
        t1 = threading.Thread(target=pipe, args=(tls, target), daemon=True)
        t2 = threading.Thread(target=pipe, args=(target, tls), daemon=True)
        t1.start(); t2.start()
        t1.join(); t2.join()
    except Exception as e:
        log.info("err %s", e)
        try: csock.close()
        except Exception: pass

def main():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(LISTEN)
    s.listen(512)
    log.info("tls-demux listening on 443")
    while True:
        c, _ = s.accept()
        threading.Thread(target=handle, args=(c,), daemon=True).start()

if __name__ == "__main__":
    main()
