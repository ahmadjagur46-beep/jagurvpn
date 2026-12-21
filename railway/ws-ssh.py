#!/usr/bin/env python3
"""
Forwarder WebSocket/TCP ke SSH untuk eksperimen Railway.
Tiga mode:
  - default        : WebSocket (non-TLS)  -> target (sshws non-TLS)
  - --tls          : WebSocket + TLS      -> target (sshws TLS)
  - --tls --no-ws : langsung TLS tanpa HTTP Upgrade -> target (pengganti stunnel)

Contoh:
  ws-ssh.py -p 80   --target 127.0.0.1:2222
  ws-ssh.py -p 8443 --tls --target 127.0.0.1:2222
  ws-ssh.py -p 443  --tls --no-ws --target 127.0.0.1:2222
"""
import argparse
import socket
import ssl
import threading
import time
import select

BUFLEN = 4096 * 4
TIMEOUT = 60


class ConnectionHandler(threading.Thread):
    def __init__(self, sock, server):
        threading.Thread.__init__(self, daemon=True)
        self.client = sock
        self.target = None
        self.server = server
        self.closed = False

    def close(self):
        if self.closed:
            return
        self.closed = True
        for s in (self.client, self.target):
            if s is None:
                continue
            try:
                s.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
            try:
                s.close()
            except OSError:
                pass

    def run(self):
        try:
            sock = self.client
            if self.server.tls_ctx is not None:
                sock = self.server.tls_ctx.wrap_socket(sock, server_side=True)
                self.client = sock

            if not self.server.no_ws:
                req = sock.recv(BUFLEN)
                if not req:
                    return
                if b"GET " in req or b"Upgrade" in req:
                    sock.sendall(
                        b"HTTP/1.1 101 Switching Protocols\r\n"
                        b"Upgrade: websocket\r\n"
                        b"Connection: Upgrade\r\n"
                        b"Sec-WebSocket-Accept: foo\r\n\r\n"
                    )

            self.target = socket.create_connection(self.server.target_addr, timeout=15)
            self.target.settimeout(None)

            while True:
                r, _, _ = select.select([sock, self.target], [], [], TIMEOUT)
                if not r:
                    return
                for s in r:
                    try:
                        data = s.recv(BUFLEN)
                    except OSError:
                        data = b""
                    if not data:
                        return
                    other = self.target if s is sock else sock
                    try:
                        other.sendall(data)
                    except OSError:
                        return
        except Exception as e:
            print("conn error:", e, flush=True)
        finally:
            self.close()
            self.server.remove_conn(self)


class Server(threading.Thread):
    def __init__(self, host, port, target_addr, tls_ctx=None, no_ws=False):
        threading.Thread.__init__(self, daemon=True)
        self.host = host
        self.port = port
        self.target_addr = target_addr
        self.tls_ctx = tls_ctx
        self.no_ws = no_ws
        self.conns = []
        self.lock = threading.Lock()
        self.running = False

    def add_conn(self, c):
        with self.lock:
            self.conns.append(c)

    def remove_conn(self, c):
        with self.lock:
            if c in self.conns:
                self.conns.remove(c)

    def run(self):
        soc = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        soc.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        soc.settimeout(2)
        soc.bind((self.host, self.port))
        soc.listen(128)
        self.running = True
        print(
            "listening %s:%d -> %s:%d (tls=%s ws=%s)"
            % (
                self.host,
                self.port,
                self.target_addr[0],
                self.target_addr[1],
                self.tls_ctx is not None,
                not self.no_ws,
            ),
            flush=True,
        )
        try:
            while self.running:
                try:
                    c, addr = soc.accept()
                except socket.timeout:
                    continue
                c.setblocking(True)
                self.add_conn(c)
                ConnectionHandler(c, self).start()
        finally:
            self.running = False
            soc.close()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("-b", "--bind", default="0.0.0.0")
    ap.add_argument("-p", "--port", type=int, required=True)
    ap.add_argument("--target", default="127.0.0.1:2222")
    ap.add_argument("--tls", action="store_true")
    ap.add_argument("--cert", default="/etc/ssl/vpn/cert.pem")
    ap.add_argument("--key", default="/etc/ssl/vpn/key.pem")
    ap.add_argument("--no-ws", action="store_true")
    args = ap.parse_args()

    host, port = args.target.split(":")
    target_addr = (host, int(port))

    tls_ctx = None
    if args.tls:
        tls_ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls_ctx.load_cert_chain(args.cert, args.key)

    srv = Server(args.bind, args.port, target_addr, tls_ctx, args.no_ws)
    srv.start()
    while True:
        try:
            time.sleep(2)
        except KeyboardInterrupt:
            break


if __name__ == "__main__":
    main()
