import socket, threading

SERVICES = [
    ("127.0.0.3", 8443, "web"),
    ("127.0.0.4", 8080, "app"),
    ("127.0.0.3", 2222, "web-admin"),
    ("127.0.0.4", 2222, "app-admin"),
]


def serve(ip, port, name):
    s = socket.socket()
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind((ip, port))
    s.listen(5)
    print("listening", name, ip, port, flush=True)
    while True:
        c, a = s.accept()
        c.sendall(f"HTTP/1.1 200 OK\r\nContent-Length: {len(name)}\r\n\r\n{name}".encode())
        c.close()


for ip, port, name in SERVICES:
    threading.Thread(target=serve, args=(ip, port, name), daemon=True).start()

threading.Event().wait()
