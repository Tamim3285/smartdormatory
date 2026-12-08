# Project: Smart Dormitory Monitoring & Security App

## Tech Stack & Constraints
- Framework: Flutter (Dart, Material 3) targeting Android.
- Backend: Firebase Realtime Database (`firebase_core`, `firebase_database`).
- Architecture: Clean feature-based folders (`lib/models`, `lib/services`, `lib/screens`, `lib/widgets`).
- State Management: `StreamBuilder` or `Provider` (keep dependencies minimal).
- Do NOT invent extra hardware features (no smart lights, relays, or door locks).
- Always run `flutter analyze` after edits and fix any warnings before finishing.

## Hardware Connected to ESP32
1. DHT11: Temperature (°C) and Humidity (%).
2. MQ-2: Smoke/Gas analog level and boolean danger alert.
3. HC-SR501 PIR: Motion detection inside the room.
4. Magnetic Door Switch (AMS): Door open/closed state.
5. Active Piezo Buzzer: Local alarm controlled/muted remotely.

## Firebase Realtime Database Schema
```json
{
  "dorm": {
    "sensors": {
      "temperature": 24.5,
      "humidity": 55.0,
      "gasLevel": 180,
      "gasAlert": false,
      "doorOpen": false,
      "motionDetected": false,
      "occupied": true,
      "buzzerActive": false,
      "lastUpdated": 1732640000
    },
    "controls": {
      "securityMode": "home",
      "muteBuzzer": false
    },
    "logs": {
      "log_001": {
        "type": "door",
        "message": "Door opened while in Away Mode",
        "timestamp": 1732640000
      }
    }
  }
}