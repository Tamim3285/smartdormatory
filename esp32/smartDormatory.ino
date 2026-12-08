#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <DHT.h>
#include <time.h>

// ===================== USER CONFIGURATION =====================
const char* WIFI_SSID     = "WIFI_SSID";
const char* WIFI_PASSWORD = "WIFI_PASSWORD";

// Supabase REST Endpoints & API Key
const char* SUPABASE_URL  = "YOUR_SUPABASE_URL";
const char* SUPABASE_KEY  = "YoUR_SUPABASE_KEY";

// ===================== PIN DEFINITIONS (ESP32-S3) =====================
#define MQ2_PIN     4   // ADC1_CH3 (Analog Output)
#define DHT_PIN     5   // DHT11 Data
#define PIR_PIN     6   // HC-SR501 Output
#define DOOR_PIN    7   // Magnetic Switch (wired to GND, uses INPUT_PULLUP)
#define BUZZER_PIN  15  // Active Piezo Buzzer (+)

#define DHT_TYPE    DHT11
DHT dht(DHT_PIN, DHT_TYPE);

// ===================== THRESHOLDS & TIMERS =====================
const int GAS_THRESHOLD = 1800;               // 0-4095 (adjust after warm-up)
const unsigned long SYNC_INTERVAL_MS = 3000;  // Sync with Supabase every 3 sec
const unsigned long DOOR_WARN_MS     = 120000;// 2 minutes door-left-open warning
const unsigned long OCCUPIED_HOLD_MS = 600000;// 10 minutes without motion = empty

// ===================== STATE VARIABLES =====================
float temperature = 0.0;
float humidity    = 0.0;
int   gasLevel    = 0;
bool  gasAlert    = false;
bool  doorOpen    = false;
bool  motionDetected = false;
bool  occupied    = false;
bool  buzzerActive = false;

String securityMode = "home"; // "home", "away", "sleep"
bool   muteBuzzer   = false;

unsigned long lastSyncTime      = 0;
unsigned long doorOpenedAt      = 0;
unsigned long lastMotionTime    = 0;
unsigned long lastBeepToggle    = 0;
bool          buzzerPinState    = false;

// Prevent duplicate event logs
bool prevGasAlert       = false;
bool prevIntrusionAlert = false;
bool prevDoorWarnAlert  = false;

WiFiClientSecure secureClient;

// ===================== SUPABASE: GET CONTROLS =====================
void fetchControlsFromSupabase() {
  if (WiFi.status() != WL_CONNECTED) return;

  HTTPClient http;
  String url = String(SUPABASE_URL) + "/rest/v1/dorm_controls?id=eq.1&select=security_mode,mute_buzzer";
  http.begin(secureClient, url);
  http.addHeader("apikey", SUPABASE_KEY);
  http.addHeader("Authorization", String("Bearer ") + SUPABASE_KEY);

  int httpCode = http.GET();
  if (httpCode == 200) {
    String payload = http.getString();
    JsonDocument doc;
    DeserializationError err = deserializeJson(doc, payload);
    if (!err && doc.is<JsonArray>() && doc.size() > 0) {
      JsonObject obj = doc[0];
      if (obj["security_mode"].is<const char*>()) {
        securityMode = obj["security_mode"].as<String>();
      }
      if (obj["mute_buzzer"].is<bool>()) {
        muteBuzzer = obj["mute_buzzer"].as<bool>();
      }
    }
  } else {
    Serial.printf("[Supabase] GET controls failed (HTTP %d)\n", httpCode);
  }
  http.end();
}

// ===================== SUPABASE: PUSH SENSOR DATA =====================
void pushSensorsToSupabase() {
  if (WiFi.status() != WL_CONNECTED) return;

  HTTPClient http;
  String url = String(SUPABASE_URL) + "/rest/v1/dorm_sensors?id=eq.1";
  http.begin(secureClient, url);
  http.addHeader("apikey", SUPABASE_KEY);
  http.addHeader("Authorization", String("Bearer ") + SUPABASE_KEY);
  http.addHeader("Content-Type", "application/json");

  JsonDocument doc;
  doc["temperature"]    = round(temperature * 10.0) / 10.0;
  doc["humidity"]       = round(humidity * 10.0) / 10.0;
  doc["gas_level"]      = gasLevel;
  doc["gas_alert"]      = gasAlert;
  doc["door_open"]      = doorOpen;
  doc["motion_detected"]= motionDetected;
  doc["occupied"]       = occupied;
  doc["buzzer_active"]  = buzzerActive;

  String jsonBody;
  serializeJson(doc, jsonBody);

  int httpCode = http.PATCH(jsonBody);
  if (httpCode >= 200 && httpCode < 300) {
    Serial.printf("[Supabase] Sensors updated (HTTP %d)\n", httpCode);
  } else {
    Serial.printf("[Supabase] PATCH failed (HTTP %d)\n", httpCode);
  }
  http.end();
}

// ===================== SUPABASE: PUSH EVENT LOG =====================
void logEventToSupabase(const char* type, const char* message) {
  if (WiFi.status() != WL_CONNECTED) return;

  HTTPClient http;
  String url = String(SUPABASE_URL) + "/rest/v1/dorm_logs";
  http.begin(secureClient, url);
  http.addHeader("apikey", SUPABASE_KEY);
  http.addHeader("Authorization", String("Bearer ") + SUPABASE_KEY);
  http.addHeader("Content-Type", "application/json");

  JsonDocument doc;
  doc["type"]    = type;
  doc["message"] = message;

  String jsonBody;
  serializeJson(doc, jsonBody);

  int httpCode = http.POST(jsonBody);
  if (httpCode >= 200 && httpCode < 300) {
    Serial.printf("[Log] (%s) %s\n", type, message);
  } else {
    Serial.printf("[Supabase] Log failed (HTTP %d)\n", httpCode);
  }
  http.end();
}

// ===================== BUZZER PATTERN HANDLER =====================
bool lastThreatState = false;

void updateBuzzer(bool intrusionAlert, bool doorWarnAlert) {
  bool shouldSound = gasAlert || intrusionAlert || doorWarnAlert;

  // Automatically UN-MUTE buzzer when a NEW threat appears!
  if (shouldSound && !lastThreatState) {
    muteBuzzer = false;
  }
  lastThreatState = shouldSound;

  // Auto-reset muteBuzzer when all threats clear
  if (!shouldSound && muteBuzzer) {
    muteBuzzer = false;
  }

  buzzerActive = shouldSound && !muteBuzzer;

  if (!buzzerActive) {
    digitalWrite(BUZZER_PIN, LOW);
    buzzerPinState = false;
    return;
  }

  unsigned long now = millis();
  unsigned long interval = 500;

  if (gasAlert) {
    interval = 120;
  } else if (intrusionAlert) {
    interval = 300;
  } else if (doorWarnAlert) {
    interval = 1000;
  }

  if (now - lastBeepToggle >= interval) {
    lastBeepToggle = now;
    buzzerPinState = !buzzerPinState;
    digitalWrite(BUZZER_PIN, buzzerPinState ? HIGH : LOW);
  }
}

// ===================== SETUP =====================
void setup() {
  Serial.begin(115200);
  delay(1000);

  pinMode(PIR_PIN, INPUT);
  pinMode(DOOR_PIN, INPUT_PULLUP);
  pinMode(BUZZER_PIN, OUTPUT);
  digitalWrite(BUZZER_PIN, LOW);

  analogReadResolution(12); // 0 - 4095 for MQ-2
  dht.begin();

  // Connect to Wi-Fi
  Serial.printf("Connecting to %s", WIFI_SSID);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println("\nWi-Fi connected!");

  // Skip SSL cert verification for fast prototype setup
  secureClient.setInsecure();
}

// ===================== MAIN LOOP =====================
void loop() {
  unsigned long now = millis();

  // 1. Read fast digital sensors continuously
  doorOpen = (digitalRead(DOOR_PIN) == LOW);
  motionDetected = (digitalRead(PIR_PIN) == HIGH);

  if (motionDetected) {
    occupied = true;
    lastMotionTime = now;
  } else if (occupied && (now - lastMotionTime > OCCUPIED_HOLD_MS)) {
    occupied = false;
  }

  // Track door open duration
  if (doorOpen) {
    if (doorOpenedAt == 0) doorOpenedAt = now;
  } else {
    doorOpenedAt = 0;
  }

  // 2. Evaluate alert conditions
  bool intrusionAlert = false;
  if (securityMode == "away" && (doorOpen || motionDetected)) {
    intrusionAlert = true;
  } else if (securityMode == "sleep" && doorOpen) {
    intrusionAlert = true;
  }

  bool doorWarnAlert = (doorOpen && doorOpenedAt > 0 && (now - doorOpenedAt >= DOOR_WARN_MS));

  // 3. Drive non-blocking buzzer
  updateBuzzer(intrusionAlert, doorWarnAlert);

  // 4. Periodic sensor read + Supabase sync (every 3 seconds)
  if (now - lastSyncTime >= SYNC_INTERVAL_MS) {
    lastSyncTime = now;

    // Read DHT11
    float t = dht.readTemperature();
    float h = dht.readHumidity();
    if (!isnan(t) && !isnan(h)) {
      temperature = t;
      humidity = h;
    }

    // Read MQ-2
    gasLevel = analogRead(MQ2_PIN);
    gasAlert = (gasLevel >= GAS_THRESHOLD);

    // Log new alerts once per trigger
    if (gasAlert && !prevGasAlert) {
      logEventToSupabase("gas", "High smoke or gas level detected!");
    }
    if (intrusionAlert && !prevIntrusionAlert) {
      logEventToSupabase("motion", "Intrusion detected while armed!");
    }
    if (doorWarnAlert && !prevDoorWarnAlert) {
      logEventToSupabase("door", "Dorm door left open for over 2 minutes");
    }

    prevGasAlert       = gasAlert;
    prevIntrusionAlert = intrusionAlert;
    prevDoorWarnAlert  = doorWarnAlert;

    // Sync with Supabase
    fetchControlsFromSupabase();
    pushSensorsToSupabase();

    Serial.printf("T:%.1fC H:%.1f%% Gas:%d Door:%d PIR:%d Mode:%s\n",
                  temperature, humidity, gasLevel, doorOpen, motionDetected, securityMode.c_str());
  }
}