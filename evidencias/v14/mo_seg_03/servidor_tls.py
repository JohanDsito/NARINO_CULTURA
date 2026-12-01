"""MO-SEG-03: servidor HTTPS con un certificado autofirmado (no confiable para Android). Anota cada petición HTTP que
logra llegarle; si la app valida el certificado, el saludo TLS falla y no llega ninguna."""
import http.server, ssl, sys, json, datetime
REGISTRO = sys.argv[1]
class Manejador(http.server.BaseHTTPRequestHandler):
    def _anotar(self):
        with open(REGISTRO, 'a') as f:
            f.write(f"{datetime.datetime.now(datetime.UTC).isoformat()} PETICION {self.command} {self.path}\n")
        cuerpo = json.dumps({"access": "x", "refresh": "y"}).encode()
        self.send_response(200); self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(cuerpo))); self.end_headers(); self.wfile.write(cuerpo)
    do_GET = do_POST = _anotar
    def log_message(self, *a): pass
ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); ctx.load_cert_chain('cert.pem', 'clave.pem')
class Servidor(http.server.ThreadingHTTPServer):
    def get_request(self):
        sock, addr = self.socket.accept()
        try:
            return ctx.wrap_socket(sock, server_side=True), addr
        except Exception as e:  # el cliente rechazó el certificado: se anota el saludo fallido
            with open(REGISTRO, 'a') as f:
                f.write(f"{datetime.datetime.now(datetime.UTC).isoformat()} SALUDO_TLS_FALLIDO {type(e).__name__}: {e}\n")
            sock.close()
            raise OSError('saludo TLS rechazado')
    def handle_error(self, request, client_address):
        # Con TLS 1.3 el cliente rechaza el certificado después del saludo: la conexión se corta sin petición HTTP
        with open(REGISTRO, 'a') as f:
            f.write(f"{datetime.datetime.now(datetime.UTC).isoformat()} CONEXION_CORTADA_SIN_PETICION {sys.exc_info()[0].__name__}\n")
Servidor(('127.0.0.1', 8443), Manejador).serve_forever()
