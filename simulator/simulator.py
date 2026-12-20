import math
import random
import time
import requests

API_URL = "http://127.0.0.1:8000/api/v1/readings"
DEVICES = [
    {"devices_code": "ESP32-POND-A-01", "api_key": "dev-key-12345"},
    {"devices_code": "ESP32-POND-B-01", "api_key": "dev-key-12345"},
]


def generate_payload(dev: dict, step: int) -> dict:
    wave = math.sin(step / 10.0)
    # Sesekali simulasikan lonjakan TDS agar alert bisa teruji
    spike_tds = 1150.0 if (step > 0 and step % 15 == 0) else 0.0
    tds = round(350.0 + wave * 90.0 + random.uniform(-15, 15) + spike_tds, 2)
    temperature = round(28.5 + wave * 1.5 + random.uniform(-0.3, 0.3), 2)
    ph = round(7.2 + wave * 0.4 + random.uniform(-0.1, 0.1), 2)
    turbidity = round(25.0 + abs(wave) * 12.0 + random.uniform(-2, 2), 2)

    return {
        "devices_code": dev["devices_code"],
        "api_key": dev["api_key"],
        "temperature": temperature,
        "tds": tds,
        "ph": ph,
        "turbidity": turbidity,
    }


def main():
    step = 0
    print(f"Mengirim data simulasi ke {API_URL} setiap 5 detik (Ctrl+C untuk berhenti)...")
    while True:
        for dev in DEVICES:
            body = generate_payload(dev, step)
            try:
                res = requests.post(API_URL, json=body, timeout=10)
                print(f"[{dev['devices_code']}] status={res.status_code} payload={body}")
                if res.ok and res.json().get("alerts_created"):
                    print("  -> Alert dibuat:", res.json()["alerts_created"])
            except Exception as e:
                print(f"[{dev['devices_code']}] error: {e}")
        step += 1
        time.sleep(5)


if __name__ == "__main__":
    main()