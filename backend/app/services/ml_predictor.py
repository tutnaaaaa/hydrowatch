import os
import math
from datetime import datetime, timedelta, timezone
import joblib
import numpy as np
from sklearn.ensemble import RandomForestRegressor

MODEL_PATH = os.path.join(os.path.dirname(__file__), "rf_7d_to_24h_real.joblib")


def _extract_7d_features(window_rows: list[dict], h_ahead: float) -> list[float]:
    """
    Mengekstrak fitur dari rangkaian data 7 hari terakhir (urutan waktu naik)
    untuk memprediksi nilai pada +h_ahead jam ke depan.
    Total 23 fitur:
    - Nilai terbaru (4): temp, ph, tds, turb
    - Rata-rata 7 hari (4): mean_temp, mean_ph, mean_tds, mean_turb
    - Standar deviasi 7 hari (4): std_temp, std_ph, std_tds, std_turb
    - Min & Max 7 hari (4): min_temp, max_temp, max_tds, max_turb
    - Laju perubahan per jam terakhir (4): d_temp, d_ph, d_tds, d_turb
    - Siklus waktu & horizon (3): sin_hour, cos_hour, h_ahead
    """
    latest = window_rows[-1]
    t_now = latest["record_at"]

    temps = np.array([float(r["temperature"]) for r in window_rows if r["temperature"] is not None], dtype=float)
    phs = np.array([float(r["ph"]) for r in window_rows if r["ph"] is not None], dtype=float)
    tdss = np.array([float(r["tds"]) for r in window_rows if r["tds"] is not None], dtype=float)
    turbs = np.array([float(r["turbidity"]) for r in window_rows if r["turbidity"] is not None], dtype=float)

    temp = float(latest["temperature"] if latest["temperature"] is not None else np.mean(temps))
    ph = float(latest["ph"] if latest["ph"] is not None else np.mean(phs))
    tds = float(latest["tds"] if latest["tds"] is not None else np.mean(tdss))
    turb = float(latest["turbidity"] if latest["turbidity"] is not None else np.mean(turbs))

    mean_temp, std_temp = float(np.mean(temps)), float(np.std(temps))
    mean_ph, std_ph = float(np.mean(phs)), float(np.std(phs))
    mean_tds, std_tds = float(np.mean(tdss)), float(np.std(tdss))
    mean_turb, std_turb = float(np.mean(turbs)), float(np.std(turbs))

    min_temp, max_temp = float(np.min(temps)), float(np.max(temps))
    max_tds, max_turb = float(np.max(tdss)), float(np.max(turbs))

    if len(window_rows) >= 2:
        prev = window_rows[-2]
        dt_hours = max((t_now - prev["record_at"]).total_seconds() / 3600.0, 0.05)
        d_temp = (temp - float(prev["temperature"] or temp)) / dt_hours
        d_ph = (ph - float(prev["ph"] or ph)) / dt_hours
        d_tds = (tds - float(prev["tds"] or tds)) / dt_hours
        d_turb = (turb - float(prev["turbidity"] or turb)) / dt_hours
    else:
        d_temp = d_ph = d_tds = d_turb = 0.0

    hour_now = t_now.hour + t_now.minute / 60.0
    sin_now = math.sin(2 * math.pi * hour_now / 24.0)
    cos_now = math.cos(2 * math.pi * hour_now / 24.0)

    return [
        temp, ph, tds, turb,
        mean_temp, mean_ph, mean_tds, mean_turb,
        std_temp, std_ph, std_tds, std_turb,
        min_temp, max_temp, max_tds, max_turb,
        d_temp, d_ph, d_tds, d_turb,
        sin_now, cos_now, float(h_ahead),
    ]


def train_model_from_real_dataset(all_rows: list[dict]) -> dict:
    """
    Melatih RandomForestRegressor 100% menggunakan dataset asli dari sensor_readings.
    Setiap titik waktu t_0 mengambil jendela data 7 hari sebelumnya (168 jam)
    sebagai input fitur X, dan nilai sensor aktual pada t_0 + h (1..24 jam) sebagai target y.
    """
    by_pond: dict[str, list[dict]] = {}
    for r in all_rows:
        if (
            r.get("temperature") is None
            or r.get("ph") is None
            or r.get("tds") is None
            or r.get("turbidity") is None
        ):
            continue
        pid = str(r["pond_id"])
        by_pond.setdefault(pid, []).append(r)

    X_list: list[list[float]] = []
    y_list: list[list[float]] = []

    for pid, rows in by_pond.items():
        rows.sort(key=lambda x: x["record_at"])
        n = len(rows)
        if n < 5:
            continue

        left_idx = 0
        for i in range(1, n):
            t0 = rows[i]["record_at"]
            cutoff_7d = t0 - timedelta(days=7)

            # Geser pointer kiri agar hanya mencakup maksimal 7 hari terakhir sebelum t0
            while left_idx < i and rows[left_idx]["record_at"] < cutoff_7d:
                left_idx += 1

            window_7d = rows[left_idx : i + 1]
            if len(window_7d) < 2:
                continue

            # Pasangkan dengan pembacaan aktual dalam rentang 1..24 jam ke depan
            for j in range(i + 1, n):
                fut = rows[j]
                h_ahead = (fut["record_at"] - t0).total_seconds() / 3600.0
                if h_ahead < 0.5:
                    continue
                if h_ahead > 24.0:
                    break

                X_list.append(_extract_7d_features(window_7d, h_ahead))
                y_list.append([
                    float(fut["temperature"]),
                    float(fut["ph"]),
                    float(fut["tds"]),
                    float(fut["turbidity"]),
                ])

    if len(X_list) < 10:
        raise ValueError(
            f"Dataset asli belum cukup untuk melatih model (baru terbentuk {len(X_list)} pasangan sampel, minimal 10). "
            "Pastikan sensor/simulator telah mengirim data historis lintas jam/hari."
        )

    X = np.array(X_list, dtype=float)
    y = np.array(y_list, dtype=float)

    reg = RandomForestRegressor(
        n_estimators=200,
        max_depth=14,
        min_samples_leaf=2,
        random_state=42,
        n_jobs=-1,
    )
    reg.fit(X, y)
    joblib.dump(reg, MODEL_PATH)

    # Hitung R^2 score pada dataset pelatihan sebagai indikator kecocokan
    r2_score = round(float(reg.score(X, y)), 4)

    return {
        "status": "trained_from_real_dataset",
        "model_file": os.path.basename(MODEL_PATH),
        "ponds_count": len(by_pond),
        "raw_readings_used": sum(len(v) for v in by_pond.values()),
        "training_pairs_7d_to_24h": len(X_list),
        "r2_score": r2_score,
    }


def load_trained_model() -> RandomForestRegressor:
    if not os.path.exists(MODEL_PATH):
        raise RuntimeError(
            "Model AI belum dilatih dari dataset asli. Jalankan endpoint POST /api/v1/ml/train terlebih dahulu."
        )
    return joblib.load(MODEL_PATH)


def _evaluate_param_status(value: float, th: dict | None) -> str:
    if not th:
        return "AMAN"
    b_min, b_max = th.get("bahaya_min"), th.get("bahaya_max")
    w_min, w_max = th.get("waspada_min"), th.get("waspada_max")

    if (b_min is not None and value < float(b_min)) or (
        b_max is not None and value > float(b_max)
    ):
        return "BAHAYA"
    if (w_min is not None and value < float(w_min)) or (
        w_max is not None and value > float(w_max)
    ):
        return "WASPADA"
    return "AMAN"


def _compute_risk_score(status: str, vals: dict, th_map: dict) -> float:
    if status == "BAHAYA":
        return 85.0
    if status == "WASPADA":
        return 42.5

    ratios = []
    for key, val in vals.items():
        th = th_map.get(key)
        if th and th.get("waspada_min") is not None and th.get("waspada_max") is not None:
            w_min = float(th["waspada_min"])
            w_max = float(th["waspada_max"])
            mid = (w_min + w_max) / 2.0
            half = max((w_max - w_min) / 2.0, 0.001)
            ratios.append(min(1.0, abs(val - mid) / half))

    if not ratios:
        return 1.2
    avg_ratio = sum(ratios) / len(ratios)
    return round(1.0 + avg_ratio * 12.0, 1)


def predict_from_last_7_days(
    rows_7d: list[dict],
    thresholds: list[dict],
) -> dict:
    """
    Memprediksi nilai parameter setiap 4 jam untuk 24 jam ke depan (0, 4, 8, 12, 16, 20, 24 Jam)
    menggunakan input data sensor 7 hari terakhir dan threshold milik kolam tersebut.
    """
    reg = load_trained_model()

    valid_rows = [
        r for r in rows_7d
        if r.get("temperature") is not None
        and r.get("ph") is not None
        and r.get("tds") is not None
        and r.get("turbidity") is not None
    ]
    if not valid_rows:
        raise ValueError("Data sensor 7 hari terakhir kosong atau belum lengkap.")

    valid_rows.sort(key=lambda x: x["record_at"])
    latest = valid_rows[-1]
    base_time = latest["record_at"]

    temp_now = float(latest["temperature"])
    ph_now = float(latest["ph"])
    tds_now = float(latest["tds"])
    turb_now = float(latest["turbidity"])

    th_map: dict[str, dict] = {}
    for row in thresholds:
        p = str(row.get("parameter", "")).lower().strip()
        if "temp" in p or "suhu" in p:
            th_map["temperature"] = row
        elif "ph" in p:
            th_map["ph"] = row
        elif "tds" in p:
            th_map["tds"] = row
        elif "turb" in p:
            th_map["turbidity"] = row

    horizons = [0, 4, 8, 12, 16, 20, 24]
    batch_X = np.array(
        [_extract_7d_features(valid_rows, float(h)) for h in horizons],
        dtype=float,
    )
    preds = reg.predict(batch_X)

    status_rank = {"AMAN": 0, "WASPADA": 1, "BAHAYA": 2}
    steps = []

    for idx, h in enumerate(horizons):
        if h == 0:
            p_temp, p_ph, p_tds, p_turb = (
                round(temp_now, 1),
                round(ph_now, 1),
                round(tds_now, 0),
                round(turb_now, 0),
            )
        else:
            p_temp = round(float(preds[idx][0]), 1)
            p_ph = round(float(preds[idx][1]), 1)
            p_tds = round(float(preds[idx][2]), 0)
            p_turb = round(float(preds[idx][3]), 0)

        s_temp = _evaluate_param_status(p_temp, th_map.get("temperature"))
        s_ph = _evaluate_param_status(p_ph, th_map.get("ph"))
        s_tds = _evaluate_param_status(p_tds, th_map.get("tds"))
        s_turb = _evaluate_param_status(p_turb, th_map.get("turbidity"))

        point_status = max([s_temp, s_ph, s_tds, s_turb], key=lambda s: status_rank[s])
        risk_score = _compute_risk_score(
            point_status,
            {"temperature": p_temp, "ph": p_ph, "tds": p_tds, "turbidity": p_turb},
            th_map,
        )

        max_t = th_map.get("temperature", {}).get("waspada_max", 30)
        temp_title = (
            "Suhu Meningkat perlahan"
            if p_temp > temp_now + 0.2
            else ("Suhu Menurun perlahan" if p_temp < temp_now - 0.2 else "Suhu Stabil")
        )
        temp_desc = (
            f"Prakiraan {p_temp}°C (Status: {s_temp})\n"
            f"Siapkan sirkulasi jika > {max_t}°C"
        )

        ph_title = "Panduan AI" if s_ph == "AMAN" else f"Peringatan pH ({s_ph})"
        ph_desc = (
            f"pH Stabil (Prakiraan {p_ph}) pertahankan aerasi saat ini"
            if s_ph == "AMAN"
            else f"Prakiraan pH {p_ph}, siapkan buffer atau sirkulasi air parsial"
        )

        tds_title = (
            "Kenaikan TDS"
            if p_tds > tds_now + 15
            else ("TDS Stabil" if s_tds == "AMAN" else f"Peringatan TDS ({s_tds})")
        )
        tds_desc = (
            f"Prakiraan {int(p_tds)} ppm ({s_tds}), pertahankan jadwal pakan"
            if s_tds == "AMAN"
            else f"Prakiraan {int(p_tds)} ppm, kurangi sisa pakan & aktifkan aerator"
        )

        turb_title = "Kekeruhan Optimal" if s_turb == "AMAN" else f"Kekeruhan {s_turb}"
        turb_desc = (
            f"Prakiraan {int(p_turb)} NTU • Pemeliharaan penyaringan"
            if s_turb == "AMAN"
            else f"Prakiraan {int(p_turb)} NTU • Bersihkan filter & sirkulasi air"
        )

        target_dt = base_time.astimezone() + timedelta(hours=h)
        steps.append({
            "hours_ahead": h,
            "time_label": target_dt.strftime("%H:%M"),
            "status": point_status,
            "risk_score": risk_score,
            "temperature": p_temp,
            "temperature_status": s_temp,
            "temperature_title": temp_title,
            "temperature_desc": temp_desc,
            "ph": p_ph,
            "ph_status": s_ph,
            "ph_title": ph_title,
            "ph_desc": ph_desc,
            "tds": p_tds,
            "tds_status": s_tds,
            "tds_title": tds_title,
            "tds_desc": tds_desc,
            "turbidity": p_turb,
            "turbidity_status": s_turb,
            "turbidity_title": turb_title,
            "turbidity_desc": turb_desc,
        })

    return {
        "model": "RandomForestRegressor (Dataset Asli • Window 7 Hari)",
        "window_days": 7,
        "samples_used_7d": len(valid_rows),
        "interval_hours": 4,
        "steps": steps,
    }