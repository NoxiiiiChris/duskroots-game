"""Serves the Dämmerkodex review build and stores PUT /capture/<name>.png uploads."""
import http.server, os, sys
ROOT, OUT, PORT = sys.argv[1], sys.argv[2], int(sys.argv[3])
os.makedirs(OUT, exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k): super().__init__(*a, directory=ROOT, **k)
    def do_PUT(self):
        name = os.path.basename(self.path)
        if not self.path.startswith("/capture/") or not name.endswith(".png"):
            self.send_response(400); self.end_headers(); return
        data = self.rfile.read(int(self.headers["Content-Length"]))
        open(os.path.join(OUT, name), "wb").write(data)
        self.send_response(204); self.end_headers()
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
