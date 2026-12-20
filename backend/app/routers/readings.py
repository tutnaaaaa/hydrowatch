from datetime import datetime, timedelta, timezone
from fastapi import APIRouter, HTTPException, Query
from app.database import get_db
from app.schemas import ActionLogIn, SensorReadingIn, PondCreateIn, PondUpdateIn
from fastapi import APIRouter, Depends, HTTPException, Query
from app.routers.auth import get_current_user_id
from app.schemas import ThresholdUpdateIn
from app.services.ml_predictor import predict_from_last_7_days, train_model_from_real_dataset

router = APIRouter(prefix="/api/v1", tags=["IoT & Monitoring"])


def _evaluate_level(val: float, row: dict) -> str | None:
    w_min, w_max = row.get("waspada_min"), row.get("waspada_max")
    b_min, b_max = row.get("bahaya_min"), row.get("bahaya_max")

    if (b_min is not None and val < float(b_min)) or (b_max is not None and val > float(b_max)):
        return "Bahaya"
    if (w_min is not None and val < float(w_min)) or (w_max is not None and val > float(w_max)):
        return "Waspada"
    return None


@router.post("/readings")
def create_reading(payload: SensorReadingIn):
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                select id, pond_id, api_key_hash
                from public.devices
                where devices_code = %s
                """,
                (payload.devices_code,),
            )
            device = cur.fetchone()
            if not device or not device["pond_id"]:
                raise HTTPException(status_code=404, detail="Device atau pond belum terdaftar")

            if device["api_key_hash"] and payload.api_key and payload.api_key != device["api_key_hash"]:
                raise HTTPException(status_code=401, detail="API key tidak valid")

            now_utc = datetime.now(timezone.utc)
            rec_at = payload.record_at or now_utc

            cur.execute(
                """
                insert into public.sensor_readings
                (pond_id, device_id, temperature, tds, ph, turbidity, record_at, received_at)
                values (%s, %s, %s, %s, %s, %s, %s, %s)
                returning id, pond_id, temperature, tds, ph, turbidity, record_at
                """,
                (
                    device["pond_id"],
                    device["id"],
                    payload.temperature,
                    payload.tds,
                    payload.ph,
                    payload.turbidity,
                    rec_at,
                    now_utc,
                ),
            )
            reading = cur.fetchone()

            cur.execute(
                """
                update public.devices
                set status = 'online', last_seen_at = %s
                where id = %s
                """,
                (now_utc, device["id"]),
            )

            cur.execute(
                """
                select parameter, waspada_min, waspada_max, bahaya_min, bahaya_max
                from public.thresholds
                where pond_id = %s
                """,
                (device["pond_id"],),
            )
            thresholds = cur.fetchall()

            values_map = {
                "temperature": payload.temperature,
                "tds": payload.tds,
                "ph": payload.ph,
                "turbidity": payload.turbidity,
            }

            created_alerts = []
            for th in thresholds:
                param = th["parameter"]
                val = values_map.get(param)
                if val is None:
                    continue
                level = _evaluate_level(val, th)
                if level:
                    msg = f"{param} terukur {val} (status {level})"
                    cur.execute(
                        """
                        insert into public.alerts
                        (pond_id, reading_id, source, parameter, level, message, status)
                        values (%s, %s, 'sensor', %s, %s, %s, 'baru')
                        returning id, parameter, level, message
                        """,
                        (device["pond_id"], reading["id"], param, level, msg),
                    )
                    created_alerts.append(cur.fetchone())

            return {"reading": reading, "alerts_created": created_alerts}


@router.get("/ponds")
def list_ponds(current_user_id: str = Depends(get_current_user_id)):
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "select * from public.ponds where user_id = %s::uuid order by created_at asc",
                (current_user_id,),
            )
            return cur.fetchall()


@router.get("/ponds/{pond_id}/dashboard")
def get_dashboard(pond_id: str):
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute("select * from public.ponds where id = %s", (pond_id,))
            pond = cur.fetchone()
            if not pond:
                raise HTTPException(status_code=404, detail="Kolam tidak ditemukan")

            cur.execute(
                """
                select * from public.sensor_readings
                where pond_id = %s
                order by record_at desc
                limit 1
                """,
                (pond_id,),
            )
            latest_reading = cur.fetchone()

            cur.execute(
                """
                select * from public.predictions
                where pond_id = %s
                order by predicted_at desc
                limit 1
                """,
                (pond_id,),
            )
            latest_prediction = cur.fetchone()

            cur.execute(
                """
                select * from public.alerts
                where pond_id = %s and status != 'selesai'
                order by created_at desc
                limit 20
                """,
                (pond_id,),
            )
            active_alerts = cur.fetchall()

            return {
                "pond": pond,
                "latest_reading": latest_reading,
                "latest_prediction": latest_prediction,
                "active_alerts": active_alerts,
            }


@router.get("/ponds/{pond_id}/history")
def get_history(
    pond_id: str,
    hours: int = Query(default=24, ge=1, le=168),
):
    now_utc = datetime.now(timezone.utc)
    from_ts = now_utc - timedelta(hours=hours)
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "select * from public.avg_readings_per_hour(%s::uuid, %s, %s)",
                (pond_id, from_ts, now_utc),
            )
            return cur.fetchall()


@router.post("/alerts/{alert_id}/actions")
def create_action(alert_id: str, payload: ActionLogIn):
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                insert into public.action_logs (alert_id, user_id, jenis_tindakan, catatan)
                values (%s::uuid, %s::uuid, %s, %s)
                returning *
                """,
                (alert_id, payload.user_id, payload.jenis_tindakan, payload.catatan),
            )
            log = cur.fetchone()
            if not log:
                raise HTTPException(status_code=400, detail="Gagal menyimpan tindakan")

            cur.execute(
                "update public.alerts set status = 'selesai' where id = %s::uuid",
                (alert_id,),
            )
            return log
        
@router.post("/ponds")
def create_pond(
    payload: PondCreateIn,
    current_user_id: str = Depends(get_current_user_id),
):
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute("select column_name from information_schema.columns where table_schema='public' and table_name='ponds'")
            cols = {r["column_name"] for r in cur.fetchall()}

            insert_cols = ["nama_kolam"]
            insert_vals: list = [payload.nama_kolam]

            if "user_id" in cols and current_user_id:
                insert_cols.append("user_id")
                insert_vals.append(current_user_id)

            optional_map = {
                "jenis_ikan": payload.jenis_ikan,
                "komoditas": payload.jenis_ikan,
                "jumlah_ikan": payload.jumlah_ikan,
                "volume_m3": payload.volume_m3,
                "lokasi": payload.lokasi,
            }
            for col_name, val in optional_map.items():
                if col_name in cols and val is not None and col_name not in insert_cols:
                    insert_cols.append(col_name)
                    insert_vals.append(val)

            placeholders = ", ".join(["%s"] * len(insert_cols))
            col_sql = ", ".join(insert_cols)
            cur.execute(
                f"insert into public.ponds ({col_sql}) values ({placeholders}) returning *",
                tuple(insert_vals),
            )
            pond = cur.fetchone()

            if payload.kode_alat:
                kode = payload.kode_alat.strip()
                cur.execute(
                    """
                    select d.id, d.pond_id, p.nama_kolam
                    from public.devices d
                    left join public.ponds p on p.id = d.pond_id
                    where d.devices_code = %s
                    """,
                    (kode,),
                )
                existing_dev = cur.fetchone()
                if existing_dev:
                    if existing_dev["pond_id"] is not None and str(existing_dev["pond_id"]) != str(pond["id"]):
                        nama_kolam_lama = existing_dev["nama_kolam"] or str(existing_dev["pond_id"])
                        raise HTTPException(
                        status_code=409,
                        detail=f"Kode alat '{kode}' sudah digunakan oleh kolam '{nama_kolam_lama}'.",
)
                    cur.execute(
                        """
                        update public.devices
                        set pond_id = %s
                        where id = %s
                        """,
                        (pond["id"], existing_dev["id"]),
                    )
                else:
                    cur.execute(
                        """
                        insert into public.devices (pond_id, devices_code, api_key_hash, status)
                        values (%s, %s, 'dev-key-12345', 'offline')
                        """,
                        (pond["id"], kode),
                    )
                    
                    # Otomatis isi threshold default agar sistem peringatan dini langsung aktif
            default_thresholds = [
                ("tds", 150, 800, 50, 1000),
                ("ph", 6.5, 8.5, 5.5, 9.0),
                ("temperature", 25.0, 31.0, 22.0, 34.0),
                ("turbidity", None, 40.0, None, 80.0),
            ]
            for param, w_min, w_max, b_min, b_max in default_thresholds:
                cur.execute(
                    """
                    insert into public.thresholds
                    (pond_id, parameter, waspada_min, waspada_max, bahaya_min, bahaya_max)
                    values (%s, %s, %s, %s, %s, %s)
                    """,
                    (pond["id"], param, w_min, w_max, b_min, b_max),
                )

            return pond

@router.put("/ponds/{pond_id}")
def update_pond(pond_id: str, payload: PondUpdateIn):
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute("select column_name from information_schema.columns where table_schema='public' and table_name='ponds'")
            cols = {r["column_name"] for r in cur.fetchall()}

            updates = ["nama_kolam = %s"]
            vals: list = [payload.nama_kolam]

            optional_map = {
                "jenis_ikan": payload.jenis_ikan,
                "komoditas": payload.jenis_ikan,
                "jumlah_ikan": payload.jumlah_ikan,
                "volume_m3": payload.volume_m3,
                "lokasi": payload.lokasi,
            }
            for col_name, val in optional_map.items():
                if col_name in cols and " = %s" not in " ".join(updates):
                    updates.append(f"{col_name} = %s")
                    vals.append(val)

            vals.append(pond_id)
            cur.execute(
                f"update public.ponds set {', '.join(updates)} where id = %s::uuid returning *",
                tuple(vals),
            )
            updated = cur.fetchone()
            if not updated:
                raise HTTPException(status_code=404, detail="Kolam tidak ditemukan")
            return updated
        
@router.get("/ponds/{pond_id}/logs")
def get_pond_logs(
    pond_id: str,
    date_str: str | None = Query(default=None, description="Format YYYY-MM-DD"),
    limit: int = Query(default=50, ge=1, le=200),
):
    with get_db() as conn:
        with conn.cursor() as cur:
            if date_str:
                cur.execute(
                    """
                    select id, temperature, tds, ph, turbidity, record_at
                    from public.sensor_readings
                    where pond_id = %s::uuid
                    and date(record_at at time zone 'Asia/Makassar') = %s::date
                    order by record_at desc
                    limit %s
                    """,
                    (pond_id, date_str, limit),
                )
            else:
                cur.execute(
                    """
                    select id, temperature, tds, ph, turbidity, record_at
                    from public.sensor_readings
                    where pond_id = %s::uuid
                    order by record_at desc
                    limit %s
                    """,
                    (pond_id, limit),
                )
            return cur.fetchall()


@router.get("/ponds/{pond_id}/alerts/history")
def get_pond_alert_history(
    pond_id: str,
    level: str | None = Query(default=None),
):
    with get_db() as conn:
        with conn.cursor() as cur:
            if level and level.lower() != "semua":
                cur.execute(
                    """
                    select id, parameter, level, message, status, created_at
                    from public.alerts
                    where pond_id = %s::uuid and lower(level) = lower(%s)
                    order by created_at desc
                    limit 100
                    """,
                    (pond_id, level),
                )
            else:
                cur.execute(
                    """
                    select id, parameter, level, message, status, created_at
                    from public.alerts
                    where pond_id = %s::uuid
                    order by created_at desc
                    limit 100
                    """,
                    (pond_id,),
                )
            return cur.fetchall()


@router.get("/ponds/{pond_id}/thresholds")
def get_thresholds(pond_id: str):
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                select id, parameter, waspada_min, waspada_max, bahaya_min, bahaya_max
                from public.thresholds
                where pond_id = %s::uuid
                order by parameter asc
                """,
                (pond_id,),
            )
            return cur.fetchall()


@router.put("/ponds/{pond_id}/thresholds")
def update_thresholds(pond_id: str, items: list[ThresholdUpdateIn]):
    with get_db() as conn:
        with conn.cursor() as cur:
            for item in items:
                cur.execute(
                    """
                    update public.thresholds
                    set waspada_min = %s,
                        waspada_max = %s,
                        bahaya_min = %s,
                        bahaya_max = %s
                    where pond_id = %s::uuid and lower(parameter) = lower(%s)
                    """,
                    (
                        item.waspada_min,
                        item.waspada_max,
                        item.bahaya_min,
                        item.bahaya_max,
                        pond_id,
                        item.parameter,
                    ),
                )
            return {"status": "ok"}

@router.post("/ml/train")
def train_ai_from_real_data():
    """Melatih ulang RandomForestRegressor menggunakan 100% dataset asli di tabel sensor_readings."""
    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                select pond_id, temperature, ph, tds, turbidity, record_at
                from public.sensor_readings
                where temperature is not null
                  and ph is not null
                  and tds is not null
                  and turbidity is not null
                order by record_at asc
                """
            )
            all_rows = [dict(r) for r in cur.fetchall()]

    try:
        return train_model_from_real_dataset(all_rows)
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/ponds/{pond_id}/predict")
def get_pond_prediction(pond_id: str):
    """Memprediksi nilai parameter setiap 4 jam selama 24 jam ke depan dari data 7 hari terakhir."""
    with get_db() as conn:
        with conn.cursor() as cur:
            # 1. Ambil seluruh data sensor kolam ini dalam 7 hari terakhir
            cur.execute(
                """
                select temperature, ph, tds, turbidity, record_at
                from public.sensor_readings
                where pond_id = %s::uuid
                  and record_at >= (now() - interval '7 days')
                order by record_at asc
                """,
                (pond_id,),
            )
            rows_7d = [dict(r) for r in cur.fetchall()]

            if not rows_7d:
                raise HTTPException(
                    status_code=404,
                    detail="Belum ada data sensor dalam 7 hari terakhir untuk diprediksi.",
                )

            # 2. Ambil threshold milik kolam ini
            cur.execute(
                """
                select parameter, waspada_min, waspada_max, bahaya_min, bahaya_max
                from public.thresholds
                where pond_id = %s::uuid
                """,
                (pond_id,),
            )
            thresholds = [dict(r) for r in cur.fetchall()]

    try:
        return predict_from_last_7_days(rows_7d=rows_7d, thresholds=thresholds)
    except RuntimeError as e:
        raise HTTPException(status_code=503, detail=str(e))
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))