from http.server import BaseHTTPRequestHandler, HTTPServer
import ssl


class LabHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        body = b"108931 HTTPS lab\n"
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


with HTTPServer(("127.0.0.1", 8443), LabHandler) as server:
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain("server.crt", "server.key")
    server.socket = context.wrap_socket(server.socket, server_side=True)
    print("Serving HTTPS on 127.0.0.1:8443", flush=True)
    server.serve_forever()
