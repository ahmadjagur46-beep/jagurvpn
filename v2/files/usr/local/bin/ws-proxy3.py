#!/usr/bin/env python3
# ws-proxy3.py — port py3 dari PythonProxy (ws-dropbear/ws-stunnel/ws-ovpn)
# usage: ws-proxy3.py <listen_port> [default_host]
import socket, threading, select, sys, time, getopt

LISTENING_ADDR = '0.0.0.0'
LISTENING_PORT = 80
PASS = ""
DEFAULT_HOST = '127.0.0.1:109'

BUFLEN = 4096 * 4
TIMEOUT = 60
RESPONSE = 'HTTP/1.1 101 Switching Protocol\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: foo\r\n\r\n'.encode()


class Server(threading.Thread):
    def __init__(self, host, port):
        threading.Thread.__init__(self)
        self.daemon = True
        self.running = False
        self.host = host
        self.port = port
        self.threads = []
        self.threadsLock = threading.Lock()
        self.logLock = threading.Lock()

    def run(self):
        self.soc = socket.socket(socket.AF_INET)
        self.soc.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.soc.settimeout(2)
        self.soc.bind((self.host, int(self.port)))
        self.soc.listen(64)
        self.running = True
        try:
            while self.running:
                try:
                    c, addr = self.soc.accept()
                    c.setblocking(1)
                except socket.timeout:
                    continue
                conn = ConnectionHandler(c, self, addr)
                conn.start()
                self.addConn(conn)
        finally:
            self.running = False
            self.soc.close()

    def printLog(self, log):
        with self.logLock:
            print(log, flush=True)

    def addConn(self, conn):
        try:
            with self.threadsLock:
                if self.running:
                    self.threads.append(conn)
        except Exception:
            pass

    def removeConn(self, conn):
        try:
            with self.threadsLock:
                self.threads.remove(conn)
        except Exception:
            pass

    def close(self):
        self.running = False
        try:
            with self.threadsLock:
                threads = list(self.threads)
                for c in threads:
                    c.close()
        except Exception:
            pass


class ConnectionHandler(threading.Thread):
    def __init__(self, socClient, server, addr):
        threading.Thread.__init__(self)
        self.daemon = True
        self.clientClosed = False
        self.targetClosed = True
        self.client = socClient
        self.client_buffer = b''
        self.server = server
        self.log = 'Connection: ' + str(addr)

    def close(self):
        try:
            if not self.clientClosed:
                self.client.shutdown(socket.SHUT_RDWR)
                self.client.close()
        except Exception:
            pass
        finally:
            self.clientClosed = True
        try:
            if not self.targetClosed:
                self.target.shutdown(socket.SHUT_RDWR)
                self.target.close()
        except Exception:
            pass
        finally:
            self.targetClosed = True

    def run(self):
        try:
            self.client_buffer = self.client.recv(BUFLEN)
            head = self.client_buffer.decode('latin-1', 'replace')
            hostPort = self.findHeader(head, 'X-Real-Host')
            if hostPort == '':
                hostPort = DEFAULT_HOST
            split = self.findHeader(head, 'X-Split')
            if split != '':
                self.client.recv(BUFLEN)
            passwd = self.findHeader(head, 'X-Pass')
            if len(PASS) != 0 and passwd == PASS:
                self.method_CONNECT(hostPort)
            elif len(PASS) != 0 and passwd != PASS:
                self.client.sendall(b'HTTP/1.1 400 WrongPass!\r\n\r\n')
            elif hostPort.startswith('127.0.0.1') or hostPort.startswith('localhost'):
                self.method_CONNECT(hostPort)
            else:
                self.client.sendall(b'HTTP/1.1 403 Forbidden!\r\n\r\n')
        except Exception as e:
            self.log += ' - error: ' + str(e)
            self.server.printLog(self.log)
        finally:
            self.close()
            self.server.removeConn(self)

    def findHeader(self, head, header):
        aux = head.find(header + ': ')
        if aux == -1:
            return ''
        aux = head.find(':', aux)
        head = head[aux + 2:]
        aux = head.find('\r\n')
        if aux == -1:
            return ''
        return head[:aux]

    def connect_target(self, host):
        i = host.find(':')
        if i != -1:
            port = int(host[i + 1:])
            host = host[:i]
        else:
            port = 109
        (soc_family, soc_type, proto, _, address) = socket.getaddrinfo(host, port)[0]
        self.target = socket.socket(soc_family, soc_type, proto)
        self.targetClosed = False
        self.target.connect(address)

    def method_CONNECT(self, path):
        self.log += ' - CONNECT ' + path
        self.connect_target(path)
        self.target_buffer = b""
        self.client.sendall(RESPONSE)
        self.client_buffer = b''
        self.server.printLog(self.log)
        self.doCONNECT()

    def doCONNECT(self):
        socs = [self.client, self.target]
        synced = False
        pending = b""
        count = 0
        error = False
        while True:
            count += 1
            (recv, _, err) = select.select(socs, [], socs, 3)
            if err:
                error = True
            if recv:
                for in_ in recv:
                    try:
                        data = in_.recv(BUFLEN)
                        if data:
                            if in_ is self.target:
                                if self.target_buffer:
                                    self.client.sendall(self.target_buffer)
                                    self.target_buffer = b""
                                self.client.sendall(data)
                            else:
                                if not synced:
                                    pending += data
                                    idx = pending.find(b"SSH-")
                                    if idx == -1:
                                        pending = pending[-3:]
                                    else:
                                        synced = True
                                        self.target.sendall(pending[idx:])
                                else:
                                    self.target.sendall(data)
                            count = 0
                        else:
                            break
                    except Exception:
                        error = True
                        break
            if count == TIMEOUT:
                error = True
            if error:
                break


def main():
    global LISTENING_PORT, DEFAULT_HOST
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 80
    if len(sys.argv) > 2:
        DEFAULT_HOST = sys.argv[2]
    print(':-------PythonProxy3-------:', flush=True)
    print('Listening addr: ' + LISTENING_ADDR + ' port: ' + str(port), flush=True)
    print('Default host: ' + DEFAULT_HOST, flush=True)
    server = Server(LISTENING_ADDR, port)
    server.start()
    while True:
        try:
            time.sleep(2)
        except KeyboardInterrupt:
            print('Stopping...', flush=True)
            server.close()
            break


if __name__ == '__main__':
    main()
