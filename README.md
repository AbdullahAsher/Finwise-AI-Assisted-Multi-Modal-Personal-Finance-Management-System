# FinWise

AI-assisted personal finance app for Pakistani users. Log expenses by scanning a receipt, speaking in English or Roman Urdu, or typing them in.

Final Year Project, BS Computer Science, Forman Christian College (A Chartered University), Lahore, 2026.

## Screenshots

| Dashboard | Add Expense | Analysis |
|---|---|---|
| ![Dashboard](screenshots/dashboard.png) | ![Add Expense](screenshots/add-expense.png) | ![Analysis](screenshots/analysis.png) |

## Features

- Receipt scanning (Gemini 2.5 Flash, with Google ML Kit as fallback)
- Voice entry (on-device speech recognition, with Whisper as optional fallback)
- Automatic categorisation into 14 categories
- Budgets, savings goals, spending charts and PDF reports
- Inflation calculator, live market data and an AI finance assistant

## Tech stack

Flutter, Firebase (Authentication, Firestore), Python, scikit-learn, Heroku

## How it works

```mermaid
flowchart LR
    A[Flutter app] --> B[Firebase Auth and Firestore]
    A --> C[Python API]
    C --> D[Gemini receipt OCR]
    C --> E[LinearSVC categoriser]
```

## Model results

Calibrated LinearSVC on TF-IDF word and character features plus the transaction amount. Figures are from the project report; the dataset and training code are not included in this repository.

| Test | Accuracy |
|---|---|
| Merchants not seen in training | 99.85% |
| Merchant names removed | 95% |
| Unseen item keywords (95 keywords) | 85% |

The first figure is likely optimistic, because the same item descriptions can appear in both training and test data.

## Setup

Requires Flutter (Dart 3.9.2 or later), Python 3.14 and your own Firebase project and Gemini API key.

**Backend**

```bash
cd backend
python -m venv .venv
source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt
export GEMINI_API_KEY=your_key # PowerShell: $env:GEMINI_API_KEY="your_key"
python serve_finwise_categorizer.py --port 8000
```

**App**

1. Enable Authentication and Firestore in Firebase, then put your `google-services.json` in `android/app/`.
2. Run the app (`10.0.2.2` reaches your computer from the Android emulator):

```bash
flutter pub get
flutter run \
  --dart-define=GEMINI_API_KEY=your_key \
  --dart-define=TRANSACTION_CATEGORIZER_URL=http://10.0.2.2:8000/api/ai/categorize/
```

## Team

| Name | 
|---|
| Muhammad Abdullah 
| Maryam Rasheed 
| Soha Khan 

Advisors: Ma'am Rabranea Bqa, Mr Faizad Ullah
