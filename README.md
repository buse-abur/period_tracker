# 🌸 Bloom & Cycle

**Bloom & Cycle** is a botanical-themed, dark-mode menstrual and cycle tracking application built with Flutter. Designed with a serene "night garden" aesthetic, it mirrors each phase of the menstrual cycle through dynamic floral animations and glassmorphic UI elements.

---

## ✨ Key Features

- **Dynamic Botanical Cycle Stages:** The centerpiece flower visually evolves according to the current day of your cycle:
  - 🌱 **Menstrual Phase:** Closed bud and restful recovery stage
  - 🌷 **Follicular Phase:** Petals gently opening toward the light
  - 🌸 **Ovulation Phase:** Full bloom at peak vibrancy and brightness
  - 🍃 **Luteal Phase:** Soft drifting petal animation (`DriftingPetalsPainter`) preparing for a new cycle
- **Botanical Collection & Glassmorphism UI:** Features dark-studio floral imagery seamlessly blended into the background via multi-axis `ShaderMask` gradients, paired with translucent frosted-glass cards.
- **Smart Cycle & Ovulation Predictions:** Automatically calculates upcoming period start dates, estimated end dates, and fertile (ovulation) windows based on a rolling average of your last 6 cycles.
- **Daily Mood & Symptom Logging:** Track daily moods (*Happy, Energetic, Calm, Tired, Sensitive, Stressed*) and physical symptoms (*Cramps, Headache, Bloating, Cravings, Back Pain*) directly from the interactive calendar.
- **Personalized Profile & Offline Storage:** Local `SQLite` persistence for user profile settings, custom average cycle/period durations, and birthday celebrations.

---

## 🛠️ Tech Stack

- **Framework:** Flutter (Dart)
- **Calendar:** `table_calendar`
- **Local Database:** `sqflite` & `sqflite_common_ffi` (Cross-platform desktop & mobile support)
- **Graphics & Animations:** `CustomPainter`, `ShaderMask`, `BackdropFilter`, `AnimationController`

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) installed on your machine.

### Installation & Run

```bash
# 1. Clone the repository
git clone [https://github.com/buse-abur/period_tracker.git](https://github.com/buse-abur/period_tracker.git)
cd period_tracker

# 2. Install dependencies
flutter pub get

# 3. Run the application (Windows / Android / iOS)
flutter run -d windows

📁 Project Structure
lib/
├── main.dart             # Main UI, cycle prediction engine, and botanical shader layers
├── flower_themes.dart    # Floral theme definitions, color palettes, and asset mappings
└── database_helper.dart  # Local SQLite database operations (profile, period dates, daily logs)
assets/
└── images/               # High-resolution botanical flower assets