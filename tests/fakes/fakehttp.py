# fakehttp.py <fake dir>: the HTTP servers for the serverhttp phase on
# 127.0.0.1 (a free port, written to <fake>/http.port). Paths:
#   /prom/api/v1/query?query=…   Prometheus; <fake>/prom.mode ok|down|error|empty;
#                                every query to <fake>/queries.log
#   /node/metrics                node_exporter; CPU counters grow 22 busy / 78 idle per read
#   /auth/<prom path>            401 unless Authorization is Bearer tok-XYZ or Basic u:pw-S3CRET-ü
#   /slow/…                      answers after 30 s
#   /e503/…                      503
#   /redir/<prom path>           302 to http://localhost:<port>/<prom path>
# Each request's path and Authorization header to <fake>/http.log.
import base64
import json
import os
import sys
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

F = sys.argv[1]
reads = {"node": 0}
lock = threading.Lock()


def mode():
    try:
        return open(os.path.join(F, "prom.mode")).read().strip() or "ok"
    except OSError:
        return "ok"


def vec(v):
    return {
        "status": "success",
        "data": {
            "resultType": "vector",
            "result": []
            if v is None
            else [{"metric": {}, "value": [1700000000, str(v)]}],
        },
        "leak": "TOKEN=leak123",
    }


def prom(q):
    with open(os.path.join(F, "queries.log"), "a") as f:
        f.write(q + "\n")
    m = mode()
    if m == "error":
        return {"status": "error", "errorType": "bad_data", "error": "TOKEN=leak123"}
    if m == "empty":
        return vec(None)
    if q.startswith("up{"):
        return vec(0 if m == "down" else 1)
    for k, v in (
        ("node_cpu", 22.4),
        ("MemAvailable", 48.2),
        ("filesystem", 61.3),
        ("node_time_seconds", 1209600.7),
        ("node_load1", 0.52),
        ("svc_up", 1),
        ("svc_down", 0),
    ):
        if k in q:
            return vec(v)
    return vec(None)


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, body, ctype="application/json", extra=()):
        b = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(b)))
        for k, v in extra:
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        auth = self.headers.get("Authorization", "")
        with lock, open(os.path.join(F, "http.log"), "a") as f:
            f.write(f"{self.path} {auth}\n")
        path = self.path
        if path.startswith("/slow/"):
            time.sleep(30)
            return self.send(200, "{}")
        if path.startswith("/e503/"):
            return self.send(503, "TOKEN=leak123", "text/plain")
        if path.startswith("/redir/"):
            port = self.server.server_address[1]
            return self.send(
                302,
                "",
                extra=[
                    ("Location", f"http://localhost:{port}/{path[len('/redir/') :]}")
                ],
            )
        if path.startswith("/auth/"):
            ok = (
                auth == "Bearer tok-XYZ"
                or auth
                == "Basic " + base64.b64encode("u:pw-S3CRET-ü".encode()).decode()
            )
            if not ok:
                return self.send(401, '{"error": "TOKEN=leak123"}')
            path = path[len("/auth") :]
        if path.startswith("/prom/api/v1/query"):
            q = urllib.parse.parse_qs(urllib.parse.urlparse(path).query).get(
                "query", [""]
            )[0]
            return self.send(200, json.dumps(prom(q)))
        for pre, v5 in (("/gl5/api/", True), ("/gl4/api/", False)):
            if path.startswith(pre):
                ver, what = path[len(pre) :].split("/", 1)
                if ver == "5" and not v5:
                    return self.send(404, '{"detail": "Not Found"}')
                body = {
                    "quicklook": {"cpu": 22.4, "mem": 48.2, "swap": 0},
                    "fs": [
                        {"mnt_point": "/boot", "percent": 10.0},
                        {"mnt_point": "/", "percent": 61.3},
                    ],
                    "uptime": 1209600 if v5 else "14 days, 0:00:00",
                    "load": {"min1": 0.52, "min5": 0.4, "min15": 0.3},
                }.get(what)
                return (
                    self.send(200, json.dumps(body))
                    if body is not None
                    else self.send(404, "{}")
                )
        if path == "/kuma/api/status-page/main":
            with lock, open(os.path.join(F, "kuma.log"), "a") as f:
                f.write("page\n")
            return self.send(
                200,
                json.dumps(
                    {
                        "config": {"slug": "main"},
                        "publicGroupList": [
                            {
                                "name": "Services",
                                "monitorList": [
                                    {"id": 1, "name": "web"},
                                    {"id": 2, "name": "db"},
                                    {"id": 3, "name": "mail"},
                                    {"id": 4, "name": "dns"},
                                    {"id": 5, "name": "new"},
                                ],
                            }
                        ],
                    }
                ),
            )
        if path == "/kuma/api/status-page/heartbeat/main":
            # newest last for 1, newest first for 2 (the order isn't relied on)
            return self.send(
                200,
                json.dumps(
                    {
                        "heartbeatList": {
                            "1": [
                                {"status": 0, "time": "2026-12-17 10:00:00"},
                                {"status": 1, "time": "2026-12-17 10:01:00"},
                            ],
                            "2": [
                                {"status": 0, "time": "2026-12-17 10:01:00"},
                                {"status": 1, "time": "2026-12-17 10:00:00"},
                            ],
                            "3": [{"status": 3, "time": "2026-12-17 10:01:00"}],
                            "4": [{"status": 2, "time": "2026-12-17 10:01:00"}],
                        },
                        "uptimeList": {},
                    }
                ),
            )
        if path == "/node/metrics":
            with lock:
                reads["node"] += 1
                n = reads["node"]
            busy, idle = 1000 + 22 * n, 9000 + 78 * n
            body = "\n".join(
                [
                    "# HELP node_cpu_seconds_total Seconds the CPUs spent in each mode.",
                    "# TYPE node_cpu_seconds_total counter",
                    f'node_cpu_seconds_total{{cpu="0",mode="idle"}} {idle}',
                    f'node_cpu_seconds_total{{cpu="0",mode="user"}} {busy}',
                    "node_memory_MemAvailable_bytes 4.0e+08",
                    "node_memory_MemTotal_bytes 1.0e+09",
                    'node_filesystem_avail_bytes{device="/dev/sda1",fstype="ext4",mountpoint="/"} 3.9e+10',
                    'node_filesystem_size_bytes{device="/dev/sda1",fstype="ext4",mountpoint="/"} 1.0e+11',
                    'node_filesystem_avail_bytes{device="/dev/sdb1",fstype="ext4",mountpoint="/data"} 1.0e+10',
                    'node_filesystem_size_bytes{device="/dev/sdb1",fstype="ext4",mountpoint="/data"} 1.0e+11',
                    "node_time_seconds 1.7012096e+09",
                    "node_boot_time_seconds 1.7e+09",
                    "node_load1 0.52",
                    "# TOKEN=leak123",
                    "",
                ]
            )
            return self.send(200, body, "text/plain")
        self.send(404, "not found", "text/plain")


s = ThreadingHTTPServer(("127.0.0.1", 0), H)
s.daemon_threads = True
tmp = os.path.join(F, "http.port.tmp")
open(tmp, "w").write(str(s.server_address[1]))
os.replace(tmp, os.path.join(F, "http.port"))
s.serve_forever()
