# StumpTrac 🏏

StumpTrac (`com.stumptrac.app`) is a high-performance, real-time cricket tracking and statistics application built with **Flutter**, **Dart**, and **Firebase Cloud Firestore**. It features a unified 3-tab engine designed for local tournament organizers and spectators to log matches, analyze performance metrics, and manage player directories seamlessly.

🌐 **Live Web App:** [stumptrac.web.app](https://stumptrac.web.app)

---

## 📱 Features & Core Architecture

### 1. Unified 3-Tab Engine
* **Matches Tab:** Real-time stream of live matches, cursor-paginated logs of completed fixtures (loading 3 at a time), and a single-scroll match setup pipeline (squad configuration, captain designation, and custom overs/extras rules).
* **Stats Tab (Dynamic Aggregation Engine):** Live, real-time leaderboard computations calculating Orange Cap (Batting) rankings, Purple Cap (Bowling) rankings, and milestone metrics (Sixes King, Fours King, The Wall, Dot Ball King) across all standard matches.
* **Players Tab:** Group-filtered roster directory ("Varsity", "Class 12", etc.) sorted alphabetically ($A$ to $Z$) with deep-dive career profiles mapping individual performance grids.

### 2. State & Data Management
* **Persistent Analytics Layer:** Built entirely on top of Cloud Firestore tracking complex, deeply nested innings-level maps (`batting_scorecard`, `bowling_scorecard`, `fall_of_wickets`, and `extras`).
* **Write Privileges Filtering:** Device-specific write access validated locally using unique device UUIDs through `SharedPreferences` without requiring mandatory user registration accounts. 
* *Spectator Mode:* Real-time, reactive stream subscription for non-creators watching live games.

### 3. Advanced Live Scoring Logic
* Automated striker/non-striker switching on odd runs or over-ends.
* Dynamic overlay sheets for immediate wicket roster replacements.
* **Super Over Tie-Breaker Logic:** Auto-intercepts identical Innings 2 totals to launch an independent micro-innings lifecycle (1 over limit, 2 wicket cap) stored cleanly without distorting lifetime standard averages.
* Hard `Undo` capabilities to immediately revert state to the previous delivery.

### 4. Premium Sports-Dark Visual System
* **Background / Canvas:** Deep charcoal (`#121212`) paired with raised dark-slate structural cards (`#1E1E1E`).
* **Primary Accent & Action Color:** Neon/Electric Green (`#CCFF00`).
* **Non-Standard Highlight Font Colors:**
    * 🔴 **Wickets / Dismissals:** Crimson Red (`#FF4D4D`)
    * 🔵 **Boundaries (Fours & Sixes):** Electric Cyan (`#00E5FF`)
    * 🟡 **Match Extras (Wides & No-Balls):** Warning Amber Orange (`#FFB300`)
* **Zero-Asset Overhead:** No external image files are used. App icons and loading indicators are natively compiled using vector drawables, custom CSS transitions, inline SVGs, and Material Design icon paths.

---

## 🛠️ Installation & Setup

### Prerequisites
* Flutter SDK (v3.22.0+ or compatible stable channel)
* Android SDK / Java Development Kit (JDK)
* Firebase CLI (for web deployments)

### Local Configuration
1.  **Clone the Repository:**
    ```bash
    git clone [https://github.com/yuvraj-sd/stumptrac.git](https://github.com/yuvraj-sd/stumptrac.git)
    cd stumptrac
    ```
2.  **Get Packages:**
    ```bash
    flutter pub get
    ```
3.  **Add Firebase Configuration:**
    * Place your downloaded Android `google-services.json` inside the `android/app/` directory.
    * Configure web initialization scripts within `web/index.html`.

---

## 🚀 Build & Deployment Commands

### Android APK Build
To generate a highly optimized, clean release installation package for Android devices:
```bash
flutter clean
flutter build apk --release