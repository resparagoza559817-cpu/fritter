# Fritter

A local-first expense tracker built with Flutter. Fritter keeps your expenses on your own device (SQLite), supports PHP and USD with the exchange rate fixed at the time of logging, and adds an optional online side using Cloud Firestore.

**Student:** Rio Fides Amor S. Esparagoza
**Program:** BSIT
**Course:** CCE106 – Application Development and Emerging Technologies

---

## Firestore CRUD feature (for the lab exam)

The Cloud Firestore feature is **Cloud records**: expense records stored online in Firestore, with all four CRUD operations.

**Where to find it in the app:** `About` tab → `Cloud records (Firestore)`.

| Operation | What you do | Where it happens |
| --- | --- | --- |
| Create | Tap `+`, fill in the form, tap `Save record` | `CloudExpenseRepository.create` |
| Read | Records appear in a live list, newest first | `CloudExpenseRepository.watchAll` (a Firestore stream) |
| Update | Tap a record, change it, tap `Save changes` | `CloudExpenseRepository.update` |
| Delete | Tap the trash icon and confirm | `CloudExpenseRepository.delete` |

**Input validation**
- Name is required (2 to 40 characters).
- Amount must be a number above 0 and not more than 10,000,000. Only digits and one decimal point can be typed.
- Category comes from the current profile's categories. Date is chosen with a date picker.

**Error handling**
- Firestore calls are wrapped so failures become readable messages: no connection, permission denied, record no longer exists.
- Writes time out after 8 seconds with a clear message instead of freezing when the device is offline.
- If Firebase is not configured, the screen says so and the rest of the app keeps working.

**Code organization** (`lib/cloud/`)
- `cloud_expense.dart` – the data model (`toMap` / `fromDoc`)
- `cloud_expense_repository.dart` – all Firestore calls (create, read, update, delete) and error messages
- `cloud_expenses_screen.dart` – the list screen (read, delete)
- `cloud_expense_form.dart` – the add / edit form with validation
- `firebase_config.dart`, `firebase_setup.dart` – Firebase options and start-up

Firestore collection: `expenses`. Fields: `name`, `category`, `note`, `amountCents`, `date`.

---

## Other features

- Profiles (no passwords), each with its own expenses, categories and budgets
- Record expenses in PHP or USD; the rate used is saved with each expense
- Dashboard with this month vs last month, category bars and recent expenses
- Daily, weekly and monthly budgets at the same time
- Logs grouped by category, with a 7-day Trash and Undo
- Subscriptions with Mark as paid, Skip, Pause and reminder notifications (Android)
- Small hint text on every screen that can be switched off in About

## Run it

Requirements: Flutter SDK, Chrome.

```
flutter pub get
flutter run -d chrome
```

If Chrome stays blank or the debugger times out:

```
flutter run -d web-server --web-port=8080
```

then open `http://localhost:8080` in Chrome.

The SQLite web file `web/sqlite3.wasm` must stay in the `web` folder.

## Firebase

The project uses the Firebase project `fritter-1fc74`. The web configuration is in `lib/cloud/firebase_config.dart`, so Cloud records works on Chrome. The Android block in that file needs the values from `google-services.json` to run on a phone. Firestore security rules are in open test mode for this school project, so do not store private data there.

## Documentation

Project documentation (Chapters 1 and 2) is submitted separately as one PDF.
