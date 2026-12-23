# Expense Tracker — SMS → .NET API → Flutter dashboard

Sign in with your phone number. The app reads bank / UPI SMS on your Android phone, sends only the
transaction ones to your own .NET API, which stores them in SQL Server under your account, categorizes
them (DMart → Groceries, Swiggy → Food & Dining, …) and shows a monthly dashboard.

```
┌───────────── Android phone (Flutter) ─────────────┐        ┌──────────── .NET 10 API ─────────────┐
│ Phone number + OTP sign-in, fingerprint unlock    │        │ OTP → JWT + single-use refresh token  │
│ SMS inbox ─► native reader (MainActivity.kt)      │        │ Every row belongs to one user         │
│          ─► SmsFilter: bank sender + amount,      │  HTTPS │ Parser: amount, debit/credit, UPI ID, │
│             no OTPs, no personal chats            │ ─────► │   merchant, account, ref, balance     │
│          ─► batches of 200 → POST /sms/batch      │        │ Categorizer: your rules → keywords    │
│ Dashboard ◄─ GET /dashboard/monthly, /trend       │ ◄───── │ De-dup (hash + UPI ref) per user      │
└───────────────────────────────────────────────────┘        │ SQL Server (EF Core migrations)       │
                                                             └───────────────────────────────────────┘
```

## Folders

| Path | What |
|---|---|
| `backend/src/ExpenseTracker.Core` | Domain, SMS parser, categorizer, API contracts, interfaces (`ISmsSender`, `ICurrentUser`, …). No DB or web code. |
| `backend/src/ExpenseTracker.Infrastructure` | EF Core `AppDbContext`, migrations, and the services: `Auth/`, `Users/`, `Sms/`, `Services/`. |
| `backend/src/ExpenseTracker.Api` | Controllers, JWT, rate limits, startup (`Setup/`). |
| `backend/tests/ExpenseTracker.Tests` | Parser tests, and `Api/` tests that run the real API on a temporary LocalDB database. |
| `mobile/` | Flutter Android app. `lib/core/session` holds tokens and refresh, `lib/features/auth` sign-in. |

## 1. Run the API

Needs the .NET 10 SDK and SQL Server LocalDB (comes with Visual Studio / SSMS).

```powershell
cd backend
# Run so the phone can reach it over Wi-Fi (creates or updates the database by itself)
dotnet run --project src/ExpenseTracker.Api --launch-profile lan
```

In Development no SMS is sent: the code is written to the API log and filled in by the app.

Allow port **5092** through Windows Firewall the first time (private networks only):

```powershell
New-NetFirewallRule -DisplayName "ExpenseTracker API" -Direction Inbound -Protocol TCP -LocalPort 5092 -Profile Private -Action Allow
```

Find your PC's Wi-Fi IP with `ipconfig` (e.g. `192.168.1.10`).

### Endpoints (`Authorization: Bearer <access token>` unless marked open)

| Method | Path | Purpose |
|---|---|---|
| POST | `/api/v1/auth/send-otp` | Open. Text a code; creates the account the first time. |
| POST | `/api/v1/auth/verify-otp` | Open. Swap the code for tokens. |
| POST | `/api/v1/auth/refresh-token` | Open. Swap a refresh token for a new pair. 401 = sign in again. |
| POST | `/api/v1/auth/logout` | Open. End this device's session. |
| GET, PUT | `/api/v1/users/profile` | Name, email, country. |
| PUT | `/api/v1/users/profile/biometric` | Turn biometric unlock on or off. |
| GET, POST | `/api/v1/users/profile/photo` | Profile photo (form field `file`, max 5 MB). |
| POST | `/api/v1/sms/batch` | Upload up to 500 SMS. Idempotent. |
| GET | `/api/v1/dashboard/monthly?year=&month=` | Totals, category split, daily spend, top merchants, recent. |
| GET | `/api/v1/dashboard/trend?months=6` | Spent / received per month. |
| GET | `/api/v1/transactions` | Paged list; filters `from,to,type,category,search`. |
| PATCH | `/api/v1/transactions/{id}` | Change category / note; `applyToMerchant` remembers it. |
| GET | `/api/v1/categories` | Category list. |
| GET | `/health` | Open. Liveness. |

Samples: `backend/src/ExpenseTracker.Api/ExpenseTracker.Api.http`. OpenAPI JSON (dev only): `/openapi/v1.json`.

## 2. Install the app

```powershell
cd mobile
# The server address is set in lib/core/api_constants.dart (ApiConstants.current = dev or prod).
# dev: your PC on the same Wi-Fi. Run the API with: dotnet run --launch-profile lan
flutter build apk --release -P allowHttp=true
# prod: set prodBaseUrl, switch ApiConstants.current to Environment.prod, then (HTTPS only)
flutter build apk --release
# APK: mobile\build\app\outputs\flutter-apk\app-release.apk
```

Sign in → **Dashboard** → sync button → allow SMS permission.
If Gradle crashes with "insufficient memory", lower `-Xmx8G` in `mobile/android/gradle.properties`.

## 3. Go to production

The API refuses to start outside Development until these are safe. Set them as environment variables
on the server, not in `appsettings.json`:

| Variable | Value |
|---|---|
| `ASPNETCORE_ENVIRONMENT` | `Production` |
| `ConnectionStrings__Default` | Your SQL Server |
| `Jwt__SigningKey` | New random value: `openssl rand -base64 48`. Changing it later makes phones refresh their tokens. |
| `Otp__HashKey` | Another new random value |
| `Sms__Provider` | The SMS provider. **None is implemented yet**: add an `ISmsSender` and register it in `Setup/ServicesSetup.cs`. |
| `AllowedHosts` | Your API's domain |
| `PhotoStorage__Folder` | A folder that survives deployments |
| `ASPNETCORE_FORWARDEDHEADERS_ENABLED` | `true` if behind a reverse proxy (nginx, Azure). Without it all users share one sign-in rate limit. Only the proxy may be able to reach the API. |

* **Database**: migrations run by themselves only in Development. For production:
  `dotnet ef migrations script --idempotent -p src/ExpenseTracker.Infrastructure -s src/ExpenseTracker.Api -o migrate.sql`
* **Rate limits** are kept in memory, so they count per server instance.
* **App signing**: create a keystore, then `mobile/android/key.properties` (git-ignored) with `storeFile`,
  `storePassword`, `keyAlias`, `keyPassword`. Back the keystore up; updates need the same key.
* **Block a user**: set `IsActive = 0` in `Users`. They lose access when their access token expires (30 minutes at most).
* **Other countries**: add dial codes to `Otp:AllowedDialPrefixes`. Only `+91` can receive codes by default.

## How the data is handled

* **Sign-in**: codes last 5 minutes, allow 5 tries, and can be re-sent after 60 seconds, 5 times an hour.
  Codes and refresh tokens are stored only as hashes. Each refresh token works once; a reused one ends that device's session.
* **Fingerprint / face** is checked by the phone and never sent. It guards the session already saved on the phone.
* **Per user**: `AppDbContext` filters every expense query to the signed-in user and stamps new rows with their id,
  so new features are private by default (implement `IUserOwned`).
* **On the phone** only SMS from business sender IDs (`VM-HDFCBK`, `AD-SBIUPI-S`…) that contain an amount and a
  money verb are uploaded. Messages from phone numbers and OTP messages never leave the device.
* **On the server** the parser drops anything that is not a completed payment (OTP, "will be debited",
  bill due, collect request, failed payment, offers). Those are counted, not stored.
* **No double counting**: each SMS has a content hash (re-sync is safe), and a second SMS about the
  same payment (same UPI ref + amount + direction within 3 days) is linked to the first transaction.
  Credit-card bill payments are excluded from totals because the card spends are already counted.
* **Learning**: change a transaction's category in the app and, with "Always use this for this merchant",
  the rule is saved and applied to that merchant's past and future transactions.
* Months and days are computed in IST (`Reporting:TimeZone` in `appsettings.json`).

## Next steps (not built yet)

1. **SMS provider** for login codes (needed for production).
2. **Push notifications** with Firebase Cloud Messaging.
3. **AI categorization** for what stays *Other*: send merchant + UPI ID (never the full SMS) to an LLM,
   store the result with `CategorySource = Ai`. Plug in as another `ITransactionCategorizer`.
4. **Automatic background sync** (WorkManager) instead of the sync button.
5. **Budgets** per category with alerts.

> Google Play only allows `READ_SMS` for default SMS apps and a few approved uses, so check its SMS policy
> before planning a Play Store release. Side-loading the APK is not affected.
