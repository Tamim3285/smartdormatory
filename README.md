# 🏠 Smart Dormitory Security & Environmental Monitoring System

[![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-blue.svg)](https://flutter.dev)
[![Supabase](https://img.shields.io/badge/Supabase-Database%20%26%20Realtime-emerald.svg)](https://supabase.com)
[![ESP32](https://img.shields.io/badge/Hardware-ESP32--S3-red.svg)](https://espressif.com)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

A complete IoT-based smart dormitory monitoring and security management solution. The system features real-time environmental sensing (Temperature, Humidity, Smoke/Gas levels), intrusion detection (Door Switch, PIR Motion), automated alarm buzzing, background push notifications, and a Material 3 cross-platform Flutter app connected via Supabase.

---

## 🌟 Key Features

- ⚡ **Realtime Sensor Dashboard**: Live telemetry monitoring for Temperature (°C), Humidity (%), Air Quality (MQ-2 PPM), Door Status (Open/Closed), Occupancy state, and PIR Motion.
- 🚨 **Multi-Tiered Safety Alerts**:
  - **DANGER**: Immediate Smoke/Gas alert with high-frequency buzzer.
  - **INTRUSION**: Door or Motion trigger while armed in **Away** or **Sleep** mode.
  - **WARNING**: Door left open > 2 minutes or High Humidity (> 65% Mold Risk).
- 🔔 **Background Push Notifications**: High-priority system notifications with vibration and custom alarm sound, powered by `flutter_local_notifications` and `workmanager` (triggers even when app is closed).
- 🔕 **Smart Buzzer Control & Auto-Re-Arming**: Remote mute capability with automated re-arming logic (forces un-mute for new threats).
- 🛡️ **Arming Security Modes**:
  - `Home`: Disarmed for room movement; active smoke & gas safety monitoring.
  - `Away`: Armed; monitors door, motion, gas, and smoke.
  - `Sleep`: Night mode; armed for door intrusion, gas, and smoke (ignores internal PIR motion).
- 📜 **Historical Event Logs**: Chronological timeline of events with category filters (`All`, `Door`, `Motion`, `Gas`, `System`) and relative time formatting.
- 🎛️ **Interactive Realtime Test Panel**: Test and simulate hardware sensor states live from the mobile application.

---

## 🛠️ System Architecture & Hardware Pinout

```
+------------------+         HTTP PATCH / POST        +--------------------+
|   ESP32-S3       | -------------------------------> |   Supabase Cloud   |
|   Sensors &      | <------------------------------- |   Database & API   |
|   Piezo Buzzer   |         HTTP GET (Controls)      +--------------------+
+------------------+                                            ^
                                                                | Realtime Stream &
                                                                | REST Polling
                                                                v
                                                      +--------------------+
                                                      |  Flutter Mobile    |
                                                      |  Android App       |
                                                      +--------------------+
```

### Hardware Component Pinout (ESP32-S3)

| Component | ESP32-S3 Pin | Type / Protocol | Description |
|---|---|---|---|
| **MQ-2 Gas/Smoke** | `GPIO 4` | Analog (ADC1_CH3) | Reads gas concentrations (0-4095) |
| **DHT11 Temp & Humidity** | `GPIO 5` | Single-Wire Digital | Ambient temperature & humidity |
| **HC-SR501 PIR** | `GPIO 6` | Digital Input | Motion detection inside room |
| **Magnetic Door Switch** | `GPIO 7` | Digital Input (PULLUP) | Door open/closed switch (GND) |
| **Active Piezo Buzzer** | `GPIO 15` | Digital Output | Local alarm buzzer |

---

## 🗄️ Supabase Database Schema (SQL)

Run the following SQL script in your **Supabase Dashboard -> SQL Editor**:

```sql
-- 1. Create dorm_sensors table
CREATE TABLE IF NOT EXISTS public.dorm_sensors (
  id INT PRIMARY KEY DEFAULT 1,
  temperature DOUBLE PRECISION DEFAULT 24.5,
  humidity DOUBLE PRECISION DEFAULT 55.0,
  gas_level INT DEFAULT 180,
  gas_alert BOOLEAN DEFAULT false,
  door_open BOOLEAN DEFAULT false,
  motion_detected BOOLEAN DEFAULT false,
  occupied BOOLEAN DEFAULT true,
  buzzer_active BOOLEAN DEFAULT false,
  last_updated TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Create dorm_controls table
CREATE TABLE IF NOT EXISTS public.dorm_controls (
  id INT PRIMARY KEY DEFAULT 1,
  security_mode TEXT DEFAULT 'home',
  mute_buzzer BOOLEAN DEFAULT false,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Create dorm_logs table
CREATE TABLE IF NOT EXISTS public.dorm_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  type TEXT NOT NULL,
  message TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Seed initial row
INSERT INTO public.dorm_sensors (id, temperature, humidity, gas_level, gas_alert, door_open, motion_detected, occupied, buzzer_active)
VALUES (1, 24.5, 55.0, 180, false, false, false, true, false)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.dorm_controls (id, security_mode, mute_buzzer)
VALUES (1, 'home', false)
ON CONFLICT (id) DO NOTHING;

-- Disable RLS for prototype API access
ALTER TABLE public.dorm_sensors DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.dorm_controls DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.dorm_logs DISABLE ROW LEVEL SECURITY;

GRANT ALL ON public.dorm_sensors TO anon, authenticated, postgres, service_role;
GRANT ALL ON public.dorm_controls TO anon, authenticated, postgres, service_role;
GRANT ALL ON public.dorm_logs TO anon, authenticated, postgres, service_role;

-- Enable Realtime WebSockets
ALTER PUBLICATION supabase_realtime ADD TABLE public.dorm_sensors;
ALTER PUBLICATION supabase_realtime ADD TABLE public.dorm_controls;
ALTER PUBLICATION supabase_realtime ADD TABLE public.dorm_logs;
```

---

## 🚀 Getting Started

### Prerequisites

- [Flutter SDK](https://flutter.dev) (v3.50.0 or higher)
- [Android Studio / VS Code](https://developer.android.com/studio)
- [Arduino IDE](https://www.arduino.cc/en/software) (with ESP32 board manager installed)

### 1. Flutter Mobile Setup

1. **Clone the Repository**:
   ```bash
   git clone https://github.com/your-username/smart-dormitory.git
   cd smart-dormitory
   ```

2. **Configure Supabase Credentials**:
   Open `lib/main.dart` and insert your Supabase project credentials:
   ```dart
   const String supabaseUrl = 'https://your-project.supabase.co';
   const String supabaseAnonKey = 'your-supabase-publishable-or-anon-key';
   ```

3. **Install Dependencies & Run**:
   ```bash
   flutter pub get
   flutter run
   ```

4. **Build Release APK**:
   ```bash
   flutter build apk --release
   ```
   *The release binary will be created at:* `build/app/outputs/flutter-apk/app-release.apk`

---

## 💻 ESP32 C++ Code Highlights

The ESP32 microcontroller executes non-blocking timing routines (`millis()`) to sync data with Supabase every 3 seconds:

- **Supabase GET Controls**: Retrieves `security_mode` and `mute_buzzer` status.
- **Supabase PATCH Sensors**: Pushes `temperature`, `humidity`, `gas_level`, `gas_alert`, `door_open`, `motion_detected`, `occupied`, and `buzzer_active`.
- **Auto-Unmute Logic**: Ensures new security threats automatically re-arm the local buzzer.

---

## 📱 Folder Structure

```text
lib/
├── models/
│   ├── dorm_log.dart              # Model for system event logs
│   └── dorm_sensor_data.dart      # Models for sensor telemetry & control state
├── services/
│   ├── background_service.dart    # WorkManager background execution task
│   ├── dorm_service_interface.dart# Abstract service layer interface
│   ├── mock_dorm_service.dart     # Standalone mock stream provider for offline UI testing
│   ├── notification_service.dart  # System local push notification manager
│   └── supabase_dorm_service.dart # Realtime & REST Supabase integration service
├── screens/
│   ├── dashboard_screen.dart      # Main Material 3 sensor grid & control dashboard
│   ├── logs_screen.dart           # Filterable timeline of security event logs
│   └── main_screen.dart           # Root scaffold with bottom navigation bar
├── widgets/
│   └── security_mode_selector.dart# Material 3 SegmentedButton security mode picker
└── main.dart                      # App entry point & service initialization
```

---

## 📄 License

This project is open-source under the [MIT License](LICENSE).
