# FinWise – AI-Powered Expense Tracker

FinWise is an AI-assisted personal finance application designed for Pakistani users. It helps users manage their expenses, track spending habits, and gain financial insights through receipt scanning, voice input, and manual expense entry.

Developed as a Final Year Project for the BS Computer Science program at Forman Christian College (A Chartered University), Lahore, 2026.


## Features

- **Receipt Scanning:** Extract transaction details using Gemini 2.5 Flash, with Google ML Kit as a fallback.
- **Voice Expense Entry:** Record expenses using on-device speech recognition, with Whisper as an optional fallback.
- **Automatic Categorization:** Classify transactions into 14 expense categories using a machine learning model.
- **Budget Management:** Set budgets and monitor spending.
- **Savings Goals:** Create and track personal savings goals.
- **Financial Analytics:** Visualize spending patterns through interactive charts.
- **PDF Reports:** Generate financial reports.
- **Inflation Calculator:** Explore the impact of inflation on purchasing power.
- **Market Data:** Access live financial market information.
- **AI Finance Assistant:** Get AI-assisted financial insights and guidance.

## Tech Stack

| Technology | Purpose |
|---|---|
| Flutter & Dart | Cross-platform mobile application |
| Firebase Authentication | User authentication |
| Cloud Firestore | Cloud database |
| Python | Backend API and ML processing |
| scikit-learn | Transaction categorization |
| LinearSVC | Classification algorithm |
| TF-IDF | Text feature extraction |
| Google Gemini API | Receipt OCR and AI features |
| Heroku | Backend deployment |

## System Architecture

```mermaid
flowchart TD
    A[Flutter Mobile Application]
    B[Firebase Authentication]
    C[Cloud Firestore]
    D[Python Backend API]
    E[Gemini API - Receipt OCR]
    F[ML Categorization Model]
    
    A --> B
    A --> C
    A --> D
    D --> E
    D --> F
```

## Machine Learning Model

FinWise uses a calibrated Linear Support Vector Classifier (LinearSVC) to automatically categorize user transactions.

The model uses:
- TF-IDF word-level features.
- TF-IDF character-level features.
- Transaction amount as an additional feature.

### Model Evaluation

The following results are reported in the project's model evaluation:

| Evaluation Scenario | Accuracy |
|---|---:|
| Merchants not seen during training | 99.85% |
| Merchant names removed | 95% |
| Unseen item keywords (95 keywords) | 85% |

**Evaluation Note:** These figures are taken from the project report. The 99.85% result may be optimistic because identical item descriptions can occur in both training and testing datasets. The training dataset and model training code are not included in this repository.

## Project Structure

```text
finwise-expense-tracker/
├── lib/                  # Flutter application source
├── android/              # Android configuration
├── ios/                  # iOS configuration
├── assets/               # Application assets
├── test/                 # Application tests
├── backend/              # Python backend and ML model
├── screenshots/          # Application screenshots
├── pubspec.yaml
├── pubspec.lock
├── analysis_options.yaml
├── .metadata
├── .gitignore
└── README.md
```

## Getting Started

### Prerequisites

- Flutter SDK compatible with Dart 3.9.2 or later.
- Python version compatible with the backend dependencies.
- A Firebase project.
- A Google Gemini API key.

### 1. Clone the Repository

```bash
git clone https://github.com/YOUR_USERNAME/finwise-expense-tracker.git
cd finwise-expense-tracker
```

### 2. Backend Setup

Navigate to the backend directory:

```bash
cd backend
```

Create and activate a virtual environment:

```bash
python -m venv .venv
```

Windows:

```powershell
.venv\Scripts\activate
```

macOS/Linux:

```bash
source .venv/bin/activate
```

Install dependencies:

```bash
pip install -r requirements.txt
```

Configure your Gemini API key:

Windows PowerShell:

```powershell
$env:GEMINI_API_KEY="your_gemini_api_key"
```

macOS/Linux:

```bash
export GEMINI_API_KEY=your_gemini_api_key
```

Start the backend:

```bash
python serve_finwise_categorizer.py --host 0.0.0.0 --port 8000
```

### 3. Firebase Configuration

1. Create a Firebase project.
2. Enable Firebase Authentication and Cloud Firestore.
3. Register your Android application in Firebase.
4. Download your `google-services.json` file.
5. Place it inside:

```text
android/app/google-services.json
```

Firebase configuration files are not included in this repository. Use your own Firebase project credentials.

### 4. Run the Flutter Application

From the project root:

```bash
flutter pub get
```

Run the application:

```bash
flutter run \
  --dart-define=GEMINI_API_KEY=your_gemini_api_key \
  --dart-define=TRANSACTION_CATEGORIZER_URL=http://10.0.2.2:8000/api/ai/categorize/
```

**Note:** `10.0.2.2` is used to access your computer's localhost from the Android emulator. For a physical device, use your computer's local network IP address instead.

## Security

- Never commit API keys or Firebase service credentials.
- Configure API keys through environment variables or build-time configuration.
- Use your own Firebase project when running the application.
- Keep sensitive configuration files out of version control.

## Project Team

| Name | Role |
|---|---|
| Muhammad Abdullah | Team Member |
| Maryam Rasheed | Team Member |
| Soha Khan | Team Member |

**Project Advisors:**
- Ma'am Rabranea Bqa
- Mr. Faizad Ullah

## Academic Information

**Degree:** Bachelor of Science in Computer Science (BS CS)  
**University:** Forman Christian College (A Chartered University)  
**Location:** Lahore, Pakistan  
**Year:** 2026

---

Developed as a Final Year Project to explore the application of Artificial Intelligence, Machine Learning, and mobile technologies in personal finance management.
