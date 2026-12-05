#!/usr/bin/env python3
"""
Serve the Godot web build (../spike-godot-web) over HTTPS on your local network,
so you can open it on your phone.

Why: Godot web builds only start in a "secure context" (https://, or localhost
on the same computer). A plain http://192.168.x.x address is not one.

It makes a self-signed certificate the first time (kept in your home folder,
not in the project). Your phone will warn that the connection is not private:
that is expected for a certificate made on your own Mac. Choose
"Show Details -> visit this website" (iPhone) or "Advanced -> Proceed" (Android).

Usage (from the repo root or anywhere):
    python3 spike-godot/serve_https.py          # port 8443
    python3 spike-godot/serve_https.py 9443     # another port
Stop it with Ctrl+C.
"""
import email.utils
import functools
import gzip
import http.server
import pathlib
import socket
import ssl
import subprocess
import sys

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8443
WEB_DIR = pathlib.Path(__file__).resolve().parent.parent / "spike-godot-web"
CERT_DIR = pathlib.Path.home() / ".istanbulite-dev-cert"


def local_ip():
    # The address other devices on your Wi-Fi use to reach this computer.
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("10.255.255.255", 1))   # no data is sent
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        s.close()


def make_certificate(ip):
    # A certificate for this Mac's current address (made again if it changes).
    CERT_DIR.mkdir(exist_ok=True)
    cert, key, ip_file = CERT_DIR / "cert.pem", CERT_DIR / "key.pem", CERT_DIR / "ip.txt"
    if cert.exists() and key.exists() and ip_file.exists() and ip_file.read_text() == ip:
        return cert, key
    subprocess.run([
        "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "30",
        "-keyout", str(key), "-out", str(cert),
        "-subj", "/CN=istanbulite-dev",
        "-addext", f"subjectAltName=IP:{ip},DNS:localhost",
    ], check=True, capture_output=True)
    key.chmod(0o600)
    ip_file.write_text(ip)
    return cert, key


# Files worth compressing. index.wasm (the Godot engine) shrinks from about
# 40 MB to about 10 MB, like on a real web host.
COMPRESS = (".wasm", ".js", ".pck", ".html")
_gzip_cache = {}   # path -> (modified time, compressed bytes)


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        # "no-cache" = the phone may keep files, but asks each time whether
        # they changed. Unchanged files are not downloaded again (reloads are
        # fast), and a new export is picked up straight away.
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def do_GET(self):
        path = pathlib.Path(self.translate_path(self.path))
        wants_gzip = "gzip" in self.headers.get("Accept-Encoding", "")
        if not (wants_gzip and path.suffix in COMPRESS and path.is_file()):
            return super().do_GET()

        mtime = path.stat().st_mtime
        last_modified = email.utils.formatdate(mtime, usegmt=True)

        # Unchanged since the phone's copy? Then say so instead of sending it.
        since = self.headers.get("If-Modified-Since")
        if since:
            try:
                if int(mtime) <= email.utils.parsedate_to_datetime(since).timestamp():
                    self.send_response(304)
                    self.send_header("Last-Modified", last_modified)
                    self.end_headers()
                    return
            except (TypeError, ValueError):
                pass

        cached = _gzip_cache.get(path)
        if not cached or cached[0] != mtime:
            cached = (mtime, gzip.compress(path.read_bytes(), compresslevel=6))
            _gzip_cache[path] = cached
        body = cached[1]

        self.send_response(200)
        self.send_header("Content-Type", self.guess_type(str(path)))
        self.send_header("Content-Encoding", "gzip")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Last-Modified", last_modified)
        self.send_header("Vary", "Accept-Encoding")
        self.end_headers()
        self.wfile.write(body)


def main():
    if not (WEB_DIR / "index.html").exists():
        sys.exit(f"No web build found in {WEB_DIR}. Export the project from Godot first.")

    ip = local_ip()
    cert, key = make_certificate(ip)

    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, key)

    server = http.server.ThreadingHTTPServer(("0.0.0.0", PORT), functools.partial(Handler, directory=str(WEB_DIR)))
    server.socket = context.wrap_socket(server.socket, server_side=True)

    print(f"Serving {WEB_DIR}")
    print(f"On your phone (same Wi-Fi), open:  https://{ip}:{PORT}")
    print("Stop with Ctrl+C.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
