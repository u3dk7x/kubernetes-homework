from flask import Flask, jsonify, request
import os
import socket
import sys
import time

app = Flask(__name__)
VERSION = '1.0.0'

def is_prime(n):
    if n <= 1:
        return False
    for i in range(2, int(n**0.5) + 1):
        if n % i == 0:
            return False
    return True

@app.get('/api/message')
def message():
    return jsonify({'message': 'Itt vagyok!', 'application': 'Kubernetes homework'})

@app.get('/health')
def health():
    return jsonify({'status': 'healthy'})

@app.get('/api/info')
def info():
    hostname = socket.gethostname()
    return jsonify({'hostname': hostname, 'version': VERSION})

@app.get('/api/compute')
def compute():
    seconds = request.args.get('seconds', 0)
    try:
        seconds = int(seconds)
        if seconds > 15:
            seconds = 15
        if seconds < 0:
            return jsonify({'error': 'Seconds parameter must be non-negative'}), 400
        
        start_time = time.time()
        talalt = 0
        n = 2

        while True:
            if is_prime(n):
                talalt += 1
            n += 1

            if time.time() - start_time >= seconds:
                break

        return jsonify({
            'hostname': socket.gethostname(),
            'execution_time': round(time.time() - start_time, 2),
            'calculation': 'prime numbers',
            'result': talalt,
        })
    except ValueError:
        return jsonify({'error': 'Invalid seconds parameter'}), 400

def run_load_generator():
    import requests
    from concurrent.futures import ThreadPoolExecutor, as_completed

    backend_url = os.environ.get('BACKEND_URL')
    if not backend_url:
        print('BACKEND_URL nincs megadva', flush=True)
        sys.exit(1)
    interval = float(os.environ.get('REQUEST_INTERVAL', 1))
    duration = int(os.environ.get('COMPUTE_DURATION', 5))
    concurrent = int(os.environ.get('CONCURRENT_REQUESTS', 3))
    print(f'load generator indul: url={backend_url} interval={interval}s '
          f'duration={duration}s concurrent={concurrent}', flush=True)

    def egy_keres():
        r = requests.get(f'{backend_url}/api/compute',
                         params={'seconds': duration}, timeout=duration + 30)
        r.raise_for_status()
        valasz = r.json()
        return valasz['hostname'], valasz['execution_time']

    kor = 0
    with ThreadPoolExecutor(max_workers=concurrent) as pool:
        while True:
            kor += 1
            futures = [pool.submit(egy_keres) for _ in range(concurrent)]
            sikeres = 0
            for f in as_completed(futures):
                try:
                    hostname, ido = f.result()
                    sikeres += 1
                    print(f'[{kor}. kör] {hostname} számolt {ido}s-ig', flush=True)
                except Exception as e:
                    print(f'[{kor}. kör] HIBA: {e}', flush=True)
            print(f'[{kor}. kör] kész: {sikeres}/{concurrent} sikeres', flush=True)
            time.sleep(interval)


if __name__ == '__main__':
    mode = os.environ.get('APP_MODE', 'server')
    if mode == 'server':
        app.run(host='0.0.0.0', port=5000)
    elif mode == 'load-generator':
        run_load_generator()
    else:
        print(f'Ismeretlen APP_MODE: {mode} (server vagy load-generator)')
        sys.exit(1)