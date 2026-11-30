"""Loopback-only HTTP fixtures for the public simulator spike; no external traffic."""
import argparse
import json
import re
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


FIXTURES = {
    "A": {"points": 3, "total": 4, "image": "dawn"},
    "B": {"points": 45, "total": 60, "image": "dusk"},
    "C": {"points": 10, "total": 0, "image": "dawn"},
    "D": {"points": 1, "total": 2, "image": "dawn"},
    "E": {"points": 149, "total": 200, "image": "dusk"},
    "G": {"points": 42, "image": "dawn"},
    "H": {"points": True, "total": 70, "image": "dawn"},
}


def make_server(port):
    gates = {}
    lock = threading.Lock()

    class FixtureHandler(BaseHTTPRequestHandler):
        def send_json(self, status, value):
            data = json.dumps(value).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self):
            if self.path == "/health":
                return self.send_json(200, {"ready": True})
            score = re.fullmatch(r"/score/([A-Za-z0-9-]{1,64})/([A-H])", self.path)
            release = re.fullmatch(r"/release/([A-Za-z0-9-]{1,64})", self.path)
            if not (score or release):
                return self.send_json(404, {"error": "unknown fixture"})
            run = (score or release)[1]
            with lock:
                gate, started = gates.setdefault(run, (threading.Event(), threading.Event()))
            if release:
                gate.set()
                return self.send_json(200, {"released": True})
            key = score[2]
            if key == "A":
                started.set()
                if not gate.wait(timeout=75):
                    return self.send_json(504, {"error": "old fixture not released"})
            if key == "B" and not started.wait(timeout=10):
                return self.send_json(504, {"error": "older request did not start"})
            if key == "F":
                return self.send_json(503, {"error": "synthetic refresh failure"})
            self.send_json(200, FIXTURES[key])

    return ThreadingHTTPServer(("127.0.0.1", port), FixtureHandler)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=18764)
    with make_server(parser.parse_args().port) as server:
        server.serve_forever()
