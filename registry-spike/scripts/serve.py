#!/usr/bin/env python3
"""Static file server for the spike, logging every request.

  serve.py index  PORT DIR            plain static files (stands in for GitHub Pages)
  serve.py assets PORT DIR BLOBPORT   answers /releases/download/<tag>/<name> with a 302 to the
                                      blob server, as github.com does for release assets
  serve.py blob   PORT DIR            serves <tag>/<name> from DIR (objects.githubusercontent.com)
"""
import http.server, os, sys, urllib.parse, functools

mode, port, root = sys.argv[1], int(sys.argv[2]), sys.argv[3]
blobport = int(sys.argv[4]) if len(sys.argv) > 4 else None

class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, fmt, *args):
        sys.stderr.write(f"[{mode}:{port}] {self.command} {self.path} -> {args[1] if len(args) > 1 else ''}\n")
        sys.stderr.flush()
    def do_GET(self):
        if mode == "assets":
            p = self.path
            pre = "/releases/download/"
            if not p.startswith(pre):
                return self.send_error(404)
            self.send_response(302)
            self.send_header("Location", f"http://127.0.0.1:{blobport}/{p[len(pre):]}")
            self.end_headers()
            return
        return super().do_GET()

http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(H, directory=root)).serve_forever()
