# PortfolioAnalyst — Multi-Tenant Investment Club SaaS

> **Course Demonstration Notice:** PortfolioAnalyst is an educational multi-tenant SaaS demonstration built for CSCI 3100 (Option F: Open Topic). All holdings, prices, valuations, and AI portfolio reports operate exclusively on **simulated fictional data**. No real money, payments, or financial advice are processed.

## 1. Project Overview & Membership

- **Topic:** Option F — Open Topic (`PortfolioAnalyst`: Multi-Tenant Digital-Asset Investment Club SaaS)
- **Team Membership:** *(Update with Final Group Member Name(s) before submission; keep Student IDs in the submitted proposal/Blackboard per course policy)*
- **Deployed Render URL:** `https://portfolio-analyst.onrender.com` *(Replace with your live Render URL after deploying `render.yaml`)*
- **CI Workflow:** `.github/workflows/ci.yml` (GitHub Actions running RSpec, Cucumber, SimpleCov >= 80% gate, and Brakeman on PostgreSQL 16)

---

## 2. Architecture, Roles & Business Rules

### Multi-Tenant Architecture
- **Organizations (`Organization`)** represent isolated investment clubs.
- **Users (`User`)** authenticate with **Devise** and belong to **exactly one** organization (`organization_id` NOT NULL).
- **Roles:**
  1. `admin` — Views all members in their own organization and aggregate club-wide portfolio statistics on the Organization Admin Dashboard (`/admin`), plus manages their own personal portfolios.
  2. `supervisor` — **Strictly Read-Only Club Supervisor** (`/supervisor`). Inspects club members' portfolio performances, holdings, profit/loss, and AI risk/diversification scores within their own organization, but **cannot create, edit, or delete** any portfolios, holdings, or AI records.
  3. `investor` — Creates and manages personal portfolios, crypto holdings, CoinGecko market valuations, immutable AI Agent diagnostic reports, and talks interactively with the **AI Agent Portfolio Chat** (`/ai_chat`). Investors cannot inspect other members' accounts or portfolios.

### Enforced Business Rules
1. **Strict Portfolio Ownership:** Users (including organization admins) may only view, edit, delete, or analyze their **own** portfolios. Direct URL requests to another user's portfolio (`/portfolios/:id`) are rejected on the server.
2. **Multi-Tenant Organization Isolation:** Organizations are completely isolated. Admins of Organization A can only view members and aggregate statistics belonging to Organization A, never Organization B.
3. **Role-Protected Admin Dashboard:** Only users with the `admin` role can access `/admin` (`/admin/dashboard`). Users cannot self-assign `admin` during registration.
4. **Non-Empty Portfolio Prerequisite for AI Analysis:** A portfolio must contain **at least one holding** before an AI report can be generated (enforced in `AiReport` model validations, `GeminiAnalysisService`, and `AiReportsController`).
5. **Immutable AI Reports:** Once generated, `AiReport` records are permanently immutable (`readonly?` returns `true` when persisted, raising `ActiveRecord::ReadOnlyRecord` on `update` or `destroy`, and rejecting HTTP `PATCH`/`PUT`/`DELETE` requests).

---

## 3. Runtime Versions & Tech Stack

- **Ruby:** `4.0.10`
- **Ruby on Rails:** `8.1.4.1`
- **UI Framework:** Bootstrap `5.3.3` + Bootstrap Icons
- **Authentication:** Devise `5.0`
- **Database:**
  - **Production & CI:** PostgreSQL `16` (`pg ~> 1.1`)
  - **Local Development & Test (Zero-Config Default):** SQLite `3.54` (`sqlite3 >= 2.1`), automatically switching to PostgreSQL whenever `DATABASE_URL` is set
- **External Integrations:**
  - **Multi-Source Real-Time Price Feed** (`app/services/coin_gecko_service.rb`) — Primary CoinGecko API with automatic real-time Coinbase & Binance Vision spot failover, per-coin caching, and 24h last-known-good retention
  - **Multi-Provider AI Agent Gateway** (`app/services/ai_provider_client.rb`, `app/services/gemini_analysis_service.rb`, `app/services/gemini_chat_service.rb`) — Supports OpenRouter (`sk-or-...`), Groq (`gsk_...`), GitHub Models (`github_pat_...`), DeepSeek (`sk-...`), and deterministic quantitative HHI heuristic fallback when `AI_API_KEY` is unset locally
- **Testing & Quality:** RSpec (`rspec-rails 8.1`), Cucumber (`cucumber-rails 4.2`), FactoryBot, WebMock, SimpleCov, Brakeman

---

## 4. Local Setup, Seeding, Running & Testing

```bash
# 1. Install dependencies
bundle install

# 2. Run database migrations & seed demo organizations/accounts
bin/rails db:prepare
bin/rails db:seed

# 3. Start the local Rails web server (http://localhost:3000)
bin/rails server
```

### Optional Environment Variables
No API keys are required to run the app or test suite locally:
- `AI_API_KEY` *(optional)* — Connects the AI Agent (both report generation and interactive chat) to OpenRouter (`sk-or-...`), Groq (`gsk_...`), GitHub Models (`github_pat_...`), or DeepSeek (`sk-...`). When omitted locally, the service automatically computes deterministic quantitative risk/diversification scores and contextual responses.
- `COINGECKO_API_KEY` *(optional)* — Optional CoinGecko Demo API key header (`x-cg-demo-api-key`); the public CoinGecko endpoint + built-in fallback work without a key.
- `DATABASE_URL` *(optional)* — Point local dev/test to PostgreSQL (e.g., `postgres://localhost/portfolio_analyst_development`).

---

## 5. Seeded Demo Accounts (Two Organizations)

Running `bin/rails db:seed` idempotently populates two isolated investment clubs. All demo accounts use synthetic emails and default password `Password123!` (configurable via `DEMO_ACCOUNT_PASSWORD`):

| Organization | Role | Email | Default Demo Password | Seeded Data Highlights |
| :--- | :--- | :--- | :--- | :--- |
| **Alpha Quant Club** | **Admin** | `admin@alphaquant.club` | `Password123!` | Club Benchmark Index (`BTC`, `ETH`) + Admin Dashboard access |
| **Alpha Quant Club** | **Supervisor (Read-Only)** | `supervisor@alphaquant.club` | `Password123!` | Read-only Oversight Portal (`/supervisor`) inspecting Alpha Quant member performances & risk |
| **Alpha Quant Club** | **Investor** | `alice@alphaquant.club` | `Password123!` | 2 portfolios (`Core Layer-1 Growth`, `DeFi Infrastructure Basket`) + Immutable AI Report + AI Chat |
| **Alpha Quant Club** | **Investor** | `bob@alphaquant.club` | `Password123!` | `Conservative Reserve` + empty `New Research Watchlist` (demos empty-portfolio AI block) |
| **Harbour Peak Ventures** | **Admin** | `admin@harbourpeak.club` | `Password123!` | Harbour Macro Reference (`BTC`, `USDC`) + Isolated Harbour Admin Dashboard |
| **Harbour Peak Ventures** | **Supervisor (Read-Only)** | `supervisor@harbourpeak.club` | `Password123!` | Read-only Oversight Portal (`/supervisor`) inspecting Harbour Peak member performances & risk |
| **Harbour Peak Ventures** | **Investor** | `charlie@harbourpeak.club` | `Password123!` | `Altcoin Momentum` (`SOL`, `ADA`, `DOT`) + Immutable AI Report |
| **Harbour Peak Ventures** | **Investor** | `diana@harbourpeak.club` | `Password123!` | `Balanced Crypto Index` (`BTC`, `ETH`, `USDC`) |

---

## 6. Automated Tests & Coverage Measurement

SimpleCov is configured at the top of both `spec/rails_helper.rb` and `features/support/env.rb` with a hard `minimum_coverage line: 80` threshold and automatic RSpec + Cucumber suite merging across `app/models`, `app/controllers`, `app/services`, and `app/helpers`.

```bash
# Run RSpec unit, service, helper, and request tests (78 examples)
bundle exec rspec

# Run Cucumber BDD acceptance features (3 features, 8 scenarios, 126 steps)
bundle exec cucumber

# Run Brakeman static security scanner
bundle exec brakeman --no-pager -q
```

### Coverage Result
- **Combined Line Coverage:** **100.00%** (`417 / 417` lines)
- **Combined Branch Coverage:** **95.19%** (`99 / 104` branches)
- HTML report output: `coverage/index.html`

---

## 7. Example TDD / BDD Iteration

**User Story:** *As an investor in an investment club, I want to generate Gemini AI risk and diversification reports only for portfolios that contain holdings, and have each generated report locked immutably so my audit history cannot be altered.*

1. **BDD Acceptance Test (Red):** Wrote `features/ai_analysis.feature` covering two scenarios:
   - Pressing **Generate AI Analysis** on `"Empty Sandbox"` displays `"Portfolio requires at least one holding before analysis."` and creates `0` reports.
   - Pressing **Generate AI Analysis** on `"Alpha Core"` (with `1.0 BTC`) displays the risk score, diversification score, recommendation, and `"Immutable Record"` badge, and rejects subsequent `PATCH` modification attempts with `"AI reports are immutable after generation."`
2. **TDD Unit & Request Specs (Red):** Wrote `spec/models/ai_report_spec.rb`, `spec/services/gemini_analysis_service_spec.rb`, and `spec/requests/ai_reports_spec.rb` asserting `GeminiAnalysisService::EmptyPortfolioError`, WebMocked Gemini REST JSON parsing, and `ActiveRecord::ReadOnlyRecord` when calling `report.update!` or `report.destroy!`.
3. **Implementation (Green & Refactor):**
   - Added `validate :portfolio_must_have_holdings, on: :create`, `readonly?` (`persisted?`), and `before_destroy` guard to `AiReport`.
   - Implemented `GeminiAnalysisService` with WebMock-verified Gemini API requests and quantitative Herfindahl-Hirschman Index fallback.
   - Implemented `AiReportsController` rescuing `EmptyPortfolioError` and blocking `update`/`destroy` actions.

---

## 8. Deploying to Render.com (Web + PostgreSQL)

This repository includes a production-ready **Render Blueprint** (`render.yaml`) and build script (`bin/render-build.sh`).

### Option A: One-Click Render Blueprint Deploy (Recommended)
1. Push this repository to **GitHub**.
2. Log in to [Render.com](https://render.com) and click **New +** -> **Blueprint**.
3. Connect your GitHub repository. Render will automatically detect `render.yaml` and provision:
   - `portfolio-analyst-db` (Managed PostgreSQL database)
   - `portfolio-analyst` (Ruby Web Service running Puma)
4. When prompted for `sync: false` environment variables:
   - Enter your `AI_API_KEY` (e.g., from OpenRouter `sk-or-v1-...` or Groq `gsk_...`) — or leave blank to use built-in quantitative heuristic analysis.
   - Optionally enter `COINGECKO_API_KEY` (or leave blank to use the built-in public multi-feed price client).
5. Click **Apply**. Render will run `./bin/render-build.sh` (bundle install, asset precompilation, `db:migrate`, and idempotent `db:seed`) and publish your public HTTPS URL!

### Option B: Manual Render Web Service Setup
1. Create a **PostgreSQL** instance on Render and copy its **Internal Database URL**.
2. Create a **Web Service** connected to your GitHub repo:
   - **Runtime:** `Ruby`
   - **Build Command:** `./bin/render-build.sh`
   - **Start Command:** `bundle exec puma -C config/puma.rb`
3. Add Environment Variables:
   - `DATABASE_URL` = *(Internal Database URL)*
   - `SECRET_KEY_BASE` = *(Generate random 128-hex secret via `bin/rails secret`)*
   - `RAILS_ENV` = `production`
   - `RAILS_SERVE_STATIC_FILES` = `true`
   - `RUN_SEEDS_ON_DEPLOY` = `true`
   - `AI_API_KEY` = *(Your OpenRouter / Groq / AI provider API key)*

---

## 9. Known Limitations & Acknowledgements

### Known Limitations
- CoinGecko's public unauthenticated API enforces shared-IP rate limits; `CoinGeckoService` caches responses for 2 minutes and falls back to reference prices if rate-limited (`HTTP 429`).
- All portfolio holdings represent current aggregate positions rather than full multi-lot tax-accounting ledgers, keeping scope focused and simulated.

### Reused Libraries & AI Assistance Disclosure
- **Libraries & Frameworks:** Ruby on Rails 8, Devise, Bootstrap 5.3 (jsDelivr CDN), RSpec, Cucumber, Capybara, FactoryBot, Shoulda-Matchers, WebMock, SimpleCov, Brakeman.
- **AI Assistance:** Google Antigravity AI assistant was used to assist with scaffolding Rails models, service integrations (`CoinGeckoService`, `GeminiAnalysisService`), Bootstrap 5 views, and RSpec/Cucumber test suites. All business rules, permissions, multi-tenant isolation checks, and automated tests were verified locally.
