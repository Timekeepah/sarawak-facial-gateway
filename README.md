# Sarawak Facial Gateway (SFG)

**CSS3344 · Group 15**

SFG is a student payment demo that uses simulated money. Customers enrol their face, set a PIN and pay at a kiosk. The Android wallet shows the balance, nearby kiosks, payment alerts and saved receipts. Staff manage accounts and kiosks in a browser.

The face service, kiosk page and first database tables reuse the team's August 2026 prototype.

## Try the four parts

Start each section at the repository root. The samples run independently. Leave Supabase and face service settings unset and use invented details only.

### 1. Android wallet · `mobile/`

Use Flutter 3.50, JDK 17 and Android SDK 37. Start an emulator or connect an Android phone.

```sh
cd mobile
flutter pub get
flutter run
```

Choose **Log in**, enter twelve zeros and use a throwaway password. Enter 10 in **Other amount** on the top-up screen. The balance should rise from MYR 245.50 to MYR 255.50. Open **Receipts** to see the sample purchases. The preview uses a separate set of example receipts.

To build the demo APK, run `flutter build apk --release` from `mobile/` after `flutter pub get`. The file is `mobile/build/app/outputs/flutter-apk/app-release.apk`. It uses Android debug signing for local installation.

### 2. Staff dashboard · `admin/`

Use Node.js 22.12+ or 24.

```sh
cd admin
npm ci
npm run dev
```

Open the local URL printed by Vite and select **Sign in as demo admin**. Filter payments or edit a kiosk. Changes stay in that tab.

### 3. Face and payment service · `platform/sfg/api/` and `platform/sfg/biometric/`

Use Python 3.12 in a fresh virtual environment. The tests exercise registration, face capture and payments with sample accounts and simulated face results.

```sh
cd platform/sfg
python -m pip install -r api/requirements.txt -r api/requirements-biometric.txt
python -m pytest -q api/tests/test_flows.py api/tests/test_biometric_routes.py
python -m uvicorn api.main:app --host 127.0.0.1 --port 8000
```

Open the [API docs](http://127.0.0.1:8000/docs) and try `GET /health`. If port 8000 is busy, use `--port 18000` and open [the docs on port 18000](http://127.0.0.1:18000/docs). Stop the server with Ctrl+C.

### 4. Payment kiosk · `platform/sfg/kiosk/`

Use the same Python environment. The browser tests drive the kiosk through a head turn, identity confirmation and PIN entry using a simulated camera and payment replies.

```sh
cd platform/sfg
python -m pip install playwright
python -m playwright install chromium
python -m unittest discover kiosk-tests
python -m http.server 5501 --bind 127.0.0.1 --directory kiosk
```

If the Chromium download is blocked, set `CHROMIUM_PATH` to your installed Chromium executable before running the tests. On Linux, for example, run `CHROMIUM_PATH=/usr/bin/chromium python -m unittest discover kiosk-tests`.

Open the [kiosk setup page](http://127.0.0.1:5501/). A connected payment needs the [configured platform](platform/sfg/README.md), a kiosk key and a test account. The separate [presentation kiosk](kiosk/README.md) on port 5173 creates a local receipt without debiting the wallet.

See the [app contract](docs/mad/CONTRACT.md), [demo checklist](docs/mad/TRACEABILITY.md) and [database guide](docs/mad/DB_COMPARISON.md). Keep credentials outside Git. Leave migration 010 on hold while the August website is in use.
