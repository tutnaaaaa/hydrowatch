from typing import Optional
from pydantic import BaseModel, Field
from datetime import datetime
from typing import Optional
from pydantic import BaseModel, Field


class SensorReadingIn(BaseModel):
    devices_code: str
    api_key: str
    temperature: Optional[float] = None
    tds: Optional[float] = None
    ph: Optional[float] = None
    turbidity: Optional[float] = None
    record_at: Optional[datetime] = None


class ActionLogIn(BaseModel):
    jenis_tindakan: str
    catatan: Optional[str] = None


class PondCreateIn(BaseModel):
    nama_kolam: str
    jenis_ikan: Optional[str] = None
    jumlah_ikan: Optional[int] = None
    volume_m3: Optional[float] = None
    lokasi: Optional[str] = None
    kode_alat: Optional[str] = None


class PondUpdateIn(BaseModel):
    nama_kolam: str
    jenis_ikan: Optional[str] = None
    jumlah_ikan: Optional[int] = None
    volume_m3: Optional[float] = None
    lokasi: Optional[str] = None


class RegisterIn(BaseModel):
    nama: str = Field(..., min_length=2)
    email: str = Field(..., min_length=5)
    no_hp: Optional[str] = None
    password: str = Field(..., min_length=4)


class LoginIn(BaseModel):
    identifier: str = Field(..., min_length=1)  # nama atau email
    password: str = Field(..., min_length=1)


class UserOut(BaseModel):
    id: str
    nama: str
    email: str
    no_hp: Optional[str] = None


class AuthResponse(BaseModel):
    user: UserOut
    token: str
    

class ThresholdUpdateIn(BaseModel):
    parameter: str
    waspada_min: Optional[float] = None
    waspada_max: Optional[float] = None
    bahaya_min: Optional[float] = None
    bahaya_max: Optional[float] = None