"""Live smoke test of the security surface against a running API.

Run it with the API already running:

    python scripts/smoke_security.py

It checks the things that can be verified from outside the server:
the CAPTCHA endpoint, the refusals, the security headers and the
role gates. The full flow (correct CAPTCHA -> emailed code -> session)
is covered by the test suite, which runs the app in-process.
"""
import json
import urllib.error
import urllib.request

API = "http://localhost:8000/api/v1"


def call(method, path, body=None, headers=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        API + path, data=data, method=method,
        headers={"Content-Type": "application/json", **(headers or {})},
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            raw = resp.read()
            try:
                return resp.status, resp.headers, json.loads(raw)
            except Exception:
                return resp.status, resp.headers, raw
    except urllib.error.HTTPError as exc:
        raw = exc.read()
        try:
            return exc.code, exc.headers, json.loads(raw)
        except Exception:
            return exc.code, exc.headers, raw[:200]


def main():
    ok = True

    # 1. The CAPTCHA endpoint hands out an image and an id.
    status, headers, raw = call("GET", "/auth/captcha")
    captcha_id = headers.get("X-Captcha-Id")
    size = len(raw) if isinstance(raw, (bytes, bytearray)) else 0
    print(f"1. captcha endpoint    -> {status}, id={str(captcha_id)[:10]}..., "
          f"{size} png bytes")
    ok &= status == 200 and bool(captcha_id)

    # 2. A wrong CAPTCHA is refused (the answer never leaves the server).
    status, _, body = call("POST", "/auth/login", {
        "username": "customer01", "password": "Customer123",
        "captcha": "WRONG1", "captcha_id": captcha_id,
    })
    print(f"2. wrong captcha       -> {status} {body['error']['code']}")
    ok &= status == 400

    # 3. No CAPTCHA at all is refused - deleting the widget changes nothing.
    status, _, body = call("POST", "/auth/login", {
        "username": "customer01", "password": "Customer123",
    })
    print(f"3. missing captcha     -> {status} {body['error']['code']}")
    ok &= status == 400

    # 4. The security questions are the seeded ones.
    status, _, body = call("GET", "/auth/security-questions")
    numbers = [q["number"] for q in body.get("questions", [])]
    print(f"4. seeded questions    -> {status} {numbers}")
    ok &= status == 200 and numbers == [5, 8, 2]

    # 5. Security headers on every response.
    status, headers, _ = call("GET", "/health")
    print(f"5. security headers    -> X-Frame-Options="
          f"{headers.get('X-Frame-Options')} nosniff="
          f"{headers.get('X-Content-Type-Options')}")
    ok &= headers.get("X-Frame-Options") == "DENY"

    # 6. The monitoring dashboard is closed to anonymous callers.
    status, _, body = call("GET", "/admin/security/dashboard")
    print(f"6. dashboard (anon)    -> {status} {body.get('error', {}).get('code')}")
    ok &= status == 401

    # 7. The monitoring script is not reachable over HTTP.
    status, _, _ = call("GET", "/scripts/monitor.py")
    print(f"7. monitor.py over HTTP-> {status}")
    ok &= status == 404

    print()
    print("SMOKE TEST PASSED" if ok else "SMOKE TEST FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
