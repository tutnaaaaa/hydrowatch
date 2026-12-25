#include <WiFi.h>
#include <HTTPClient.h>
#include <Wire.h>
#include <Adafruit_ADS1X15.h>
#include <OneWire.h>
#include <DallasTemperature.h>

// =====================================================================
// 1. PENGATURAN WI-FI & ENDPOINT SERVER (ISI KEMBALI SESUAI PUNYAMU)
// =====================================================================
const char* WIFI_SSID     = "";       // pastikan sama dengan Wi-Fi laptop
const char* WIFI_PASSWORD = "";  // password Wi-Fi tersebut
const char* SERVER_URL    = "http://192.168.x.x:8000/api/v1/readings"; // ganti 192.168.x.x dengan IPv4 laptop

const char* DEVICE_CODE   = "XXX";
const char* API_KEY       = "XXX";
// =====================================================================

#define ONE_WIRE_BUS 4  // Pin D4 (GPIO 4) untuk sensor suhu DS18B20

Adafruit_ADS1115 ads;
OneWire oneWire(ONE_WIRE_BUS);
DallasTemperature sensors(&oneWire);

// =====================================================================
// 2. KONSTANTA KALIBRASI SENSOR (4 SENSOR TERKALIBRASI LENGKAP)
// =====================================================================
const float V_686         = 2.5423; // Tegangan terukur di buffer pH 6.86 (A0)
const float V_401         = 3.0483; // Tegangan terukur di buffer pH 4.01 (A0)
const float V_TURB_JERNIH = 3.220;  // Tegangan jernih 0 NTU (A1)
const float K_VALUE_TDS   = 1.0;   // Faktor kalibrasi probe TDS pada air Aqua (A2)
// =====================================================================

unsigned long waktuKirimSebelumnya = 0;
const unsigned long INTERVAL_KIRIM = 300000UL; // Kirim data setiap 5 detik
int hitunganJam = 0;

void hubungkanWiFi() {
  Serial.print("Menghubungkan ke Wi-Fi: ");
  Serial.println(WIFI_SSID);

  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  int percobaan = 0;
  while (WiFi.status() != WL_CONNECTED && percobaan < 20) {
    delay(500);
    Serial.print(".");
    percobaan++;
  }
  Serial.println();

  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("Wi-Fi TERHUBUNG!");
    Serial.print("IP Address ESP32 : ");
    Serial.println(WiFi.localIP());
  } else {
    Serial.println("PERINGATAN: Gagal terhubung ke Wi-Fi (Mode Offline aktif).");
  }
}

int16_t bacaAdcStabil(uint8_t channel) {
  const int N = 20;
  int16_t sampel[N];

  for (int i = 0; i < N; i++) {
    sampel[i] = ads.readADC_SingleEnded(channel);
    delay(10);
  }

  for (int i = 1; i < N; i++) {
    int16_t key = sampel[i];
    int j = i - 1;
    while (j >= 0 && sampel[j] > key) {
      sampel[j + 1] = sampel[j];
      j--;
    }
    sampel[j + 1] = key;
  }

  long total = 0;
  for (int i = 4; i < 16; i++) {
    total += sampel[i];
  }
  return (int16_t)(total / 12);
}

float hitungNTU(float voltTurb) {
  const float V_JERNIH = 3.783; // Rata-rata air bersih
  const float V_KERUH  = 0.084; // Rata-rata air kotor

  if (voltTurb >= V_JERNIH) return 0.0;
  if (voltTurb <= V_KERUH)  return 1000.0;

  // Pemetaan linear dari 0 NTU (V_JERNIH) ke 1000 NTU (V_KERUH)
  float ntu = (V_JERNIH - voltTurb) * (1000.0 / (V_JERNIH - V_KERUH));
  return ntu;
}

float hitungTDS(float voltTDS, float suhuC, bool suhuValid) {
  if (voltTDS <= 0.0) return 0.0;

  float suhuKompensasi = suhuValid ? suhuC : 25.0;
  float compensationCoeff = 1.0 + 0.02 * (suhuKompensasi - 25.0);
  float compensationVoltage = voltTDS / compensationCoeff;

  float tds = (133.42 * pow(compensationVoltage, 3)
             - 255.86 * pow(compensationVoltage, 2)
             + 857.39 * compensationVoltage) * 0.5 * K_VALUE_TDS;

  if (tds < 0.0) tds = 0.0;
  return tds;
}

String evaluasiStatusAir(float suhu, float ph, float ntu, float tds, bool suhuValid) {
  int level = 0; // 0 = NORMAL, 1 = WASPADA, 2 = BAHAYA

  if (suhuValid) {
    if (suhu < 22.0 || suhu > 32.0) level = max(level, 2);
    else if (suhu < 25.0 || suhu > 30.0) level = max(level, 1);
  }

  if (ph < 6.0 || ph > 8.5) level = max(level, 2);
  else if (ph < 6.5 || ph > 8.0) level = max(level, 1);

  if (ntu > 300.0) level = max(level, 2);
  else if (ntu > 100.0) level = max(level, 1);

  if (tds > 1000.0) level = max(level, 2);
  else if (tds > 500.0) level = max(level, 1);

  if (level == 2) return "BAHAYA";
  if (level == 1) return "WASPADA";
  return "NORMAL";
}

void bacaDanKirimData() {
  // 1. Baca keempat sensor
  sensors.requestTemperatures();
  float suhuC = sensors.getTempCByIndex(0);
  bool suhuValid = (suhuC != DEVICE_DISCONNECTED_C && suhuC > -50.0);

  int16_t adcPH = bacaAdcStabil(0);
  float voltPH  = ads.computeVolts(adcPH);
  float slope   = (6.86 - 4.01) / (V_686 - V_401);
  float nilaiPH = 6.86 + slope * (voltPH - V_686);
  if (nilaiPH < 0.0) nilaiPH = 0.0;
  if (nilaiPH > 14.0) nilaiPH = 14.0;

  int16_t adcTurb = bacaAdcStabil(1);
  float voltTurb  = ads.computeVolts(adcTurb);
  float nilaiNTU  = hitungNTU(voltTurb);

  int16_t adcTDS = bacaAdcStabil(2);
  float voltTDS  = ads.computeVolts(adcTDS);
  float nilaiTDS = hitungTDS(voltTDS, suhuC, suhuValid);

  Serial.printf("RAW | V_pH: %.3f V | V_Turb: %.3f V | V_TDS: %.3f V\n", voltPH, voltTurb, voltTDS);

  String statusEdge = evaluasiStatusAir(suhuC, nilaiPH, nilaiNTU, nilaiTDS, suhuValid);

  // 2. Susun JSON Payload
  String jsonPayload = "{";
  jsonPayload += "\"devices_code\":\"" + String(DEVICE_CODE) + "\",";
  jsonPayload += "\"api_key\":\"" + String(API_KEY) + "\",";
  jsonPayload += "\"temperature\":" + String(suhuValid ? suhuC : 0.0, 2) + ",";
  jsonPayload += "\"tds\":" + String(nilaiTDS, 2) + ",";
  jsonPayload += "\"ph\":" + String(nilaiPH, 2) + ",";
  jsonPayload += "\"turbidity\":" + String(nilaiNTU, 2);
  jsonPayload += "}";

  Serial.print("\n[Log ke-");
  Serial.print(hitunganJam);
  Serial.println("] " + jsonPayload);
  hitunganJam++;

  // 3. Pastikan Wi-Fi terhubung sebelum mengirim
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("[Offline] Wi-Fi terputus, mencoba reconnect...");
    WiFi.disconnect();
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
    delay(3000);
  }

  if (WiFi.status() == WL_CONNECTED) {
    HTTPClient http;
    http.begin(SERVER_URL);
    http.addHeader("Content-Type", "application/json");

    int httpCode = http.POST(jsonPayload);

    if (httpCode > 0) {
      String responServer = http.getString();
      Serial.print("[AI Server - HTTP ");
      Serial.print(httpCode);
      Serial.print("] ");
      Serial.println(responServer);
    } else {
      Serial.print("[Gagal POST] Kode Error: ");
      Serial.println(httpCode);
    }
    http.end();
  }
}

void setup() {
  Serial.begin(115200);
  Wire.begin(21, 22);
  sensors.begin();

  if (!ads.begin(0x48)) {
    Serial.println("GAGAL: ADS1115 tidak terdeteksi! Cek wiring I2C.");
    while (1);
  }

  ads.setGain(GAIN_TWOTHIRDS);
  Serial.println("==========================================================");
  Serial.println("HydroWatch AI - Mode Logging 4 Sensor Per Jam (24 Jam)");
  Serial.println("==========================================================");

  hubungkanWiFi();

  // Kirim data awal (Jam ke-0) segera setelah alat menyala
  bacaDanKirimData();
  waktuKirimSebelumnya = millis();
}

void loop() {
  unsigned long sekarang = millis();
  if (sekarang - waktuKirimSebelumnya >= INTERVAL_KIRIM) {
    waktuKirimSebelumnya = sekarang;
    bacaDanKirimData();
  }
}
