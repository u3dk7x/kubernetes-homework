"""Kubernetes homework – Python backend + load generator in one image.

APP_MODE=server          -> Flask API on port 5000
APP_MODE=load-generator  -> sends batches of /api/compute requests to BACKEND_URL
"""
import logging
import math
import os
import socket
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed

VERSION = "2.0"          # bump together with MESSAGE + image tag for the rolling-update experiment
MESSAGE = "Hello from Python v2 – rolling update!"
MAX_COMPUTE_SECONDS = 15.0

logging.basicConfig(level=logging.INFO, stream=sys.stdout,
                    format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger("app")


def hostname() -> str:
    return os.environ.get("HOSTNAME") or socket.gethostname()


# --------------------------------------------------------------------------- server
def create_app():
    from flask import Flask, jsonify, request

    app = Flask(__name__)

    @app.get("/api/message")
    def message():
        return jsonify(message=MESSAGE, application="Kubernetes homework")

    @app.get("/api/info")
    def info():
        return jsonify(hostname=hostname(), version=VERSION)

    @app.get("/api/compute")
    def compute():
        try:
            seconds = float(request.args.get("seconds", 5))
        except ValueError:
            return jsonify(error="seconds must be a number"), 400
        seconds = max(0.0, min(seconds, MAX_COMPUTE_SECONDS))
        start = time.monotonic()
        deadline = start + seconds
        primes, n = 0, 2
        while True:                      # count primes until the time is up
            if all(n % d for d in range(2, int(math.isqrt(n)) + 1)):
                primes += 1
            n += 1
            if n % 200 == 0 and time.monotonic() >= deadline:
                break
        elapsed = round(time.monotonic() - start, 2)
        return jsonify(hostname=hostname(), execution_time=elapsed,
                       requested_seconds=seconds,
                       calculation="prime numbers", result=primes)

    @app.get("/health")
    def health():
        return jsonify(status="ok", hostname=hostname()), 200

    return app


# --------------------------------------------------------------------------- load generator
def env_num(name, default, cast=float):
    raw = os.environ.get(name)
    if raw is None or raw == "":
        log.warning("%s not set, using default %s", name, default)
        return cast(default)
    return cast(raw)


def run_load_generator():
    import requests

    url = os.environ.get("BACKEND_URL", "").rstrip("/")
    if not url:
        log.error("BACKEND_URL is not set – exiting")
        sys.exit(1)
    interval = env_num("REQUEST_INTERVAL", 1)
    duration = env_num("COMPUTE_DURATION", 5)
    concurrency = env_num("CONCURRENT_REQUESTS", 3, int)
    log.info("load-generator start: url=%s interval=%ss duration=%ss concurrency=%d",
             url, interval, duration, concurrency)

    def one(i):
        t0 = time.monotonic()
        r = requests.get(f"{url}/api/compute", params={"seconds": duration},
                         timeout=duration + 30)
        r.raise_for_status()
        d = r.json()
        return i, d.get("hostname"), d.get("execution_time"), round(time.monotonic() - t0, 2)

    batch = 0
    with ThreadPoolExecutor(max_workers=concurrency) as pool:
        while True:
            batch += 1
            futures = [pool.submit(one, i) for i in range(concurrency)]
            ok, hosts = 0, {}
            for f in as_completed(futures):
                try:
                    i, host, exec_t, total = f.result()
                    ok += 1
                    hosts[host] = hosts.get(host, 0) + 1
                    log.info("batch %d req %d -> %s compute=%ss total=%ss", batch, i, host, exec_t, total)
                except Exception as e:  # connection errors, timeouts, 5xx
                    log.error("batch %d request failed: %s", batch, e)
            log.info("batch %d done: %d/%d ok, backends=%s", batch, ok, concurrency, hosts)
            time.sleep(interval)


# --------------------------------------------------------------------------- entry point
mode = os.environ.get("APP_MODE", "server")
app = create_app() if mode == "server" else None

if __name__ == "__main__":
    if mode == "server":
        app.run(host="0.0.0.0", port=5000)
    elif mode == "load-generator":
        run_load_generator()
    else:
        log.error("unknown APP_MODE=%r (use 'server' or 'load-generator')", mode)
        sys.exit(2)
