# PortfolioAnalyst — Multi-Tenant Investment Club SaaS

> **Course demonstration for CSCI 3100 (not an official CUHK service).** All holdings, prices and AI reports use simulated, fictional data. No real money, payments or financial advice.

- **Topic:** Option F (Open Topic) — multi-tenant digital-asset investment club
- **Membership:** FAN XIAOLONG (solo)
- **Deployment:** https://portfolio-analyst-9peg.onrender.com/
- **CI run for submitted version:** <LINK_TO_GITHUB_ACTIONS_RUN> (`.github/workflows/ci.yml`: RSpec, Cucumber, SimpleCov ≥ 80%, Brakeman on PostgreSQL 16)

## Features & Roles

Each **Organization** (investment club) is fully isolated; every user belongs to exactly one (Devise auth).

| Role | Can do |
| :--- | :--- |
| `investor` | Manage own portfolios and crypto holdings, live CoinGecko valuations (Coinbase/Binance fallback), generate AI risk/diversification reports, AI portfolio chat (`/ai_chat`) |
| `supervisor` | Read-only view of members' portfolios, P/L and AI scores in own club (`/supervisor`) |
| `admin` | Member list and club-wide statistics for own club (`/admin`), plus own portfolios |

Search/filter is available on the main portfolio and holding lists.

## Business Rules

1. **Portfolio ownership:** users (admins included) can only view/edit/delete/analyze their own portfolios; direct URLs to others' portfolios are rejected server-side.
2. **Organization isolation:** no data or admin access crosses clubs.
3. **Protected roles:** only admins reach `/admin`; `admin` cannot be self-assigned at sign-up. Supervisors cannot write anything.
4. **Non-empty prerequisite:** AI reports require at least one holding (model, service and controller).
5. **Immutable AI reports:** persisted reports are `readonly?`; update/destroy and `PATCH`/`PUT`/`DELETE` are rejected.

## Runtime Versions

Ruby 4.0.10 · Rails 8.1.4.1 · PostgreSQL 16 (production/CI) · SQLite 3.54 (local default; PostgreSQL when `DATABASE_URL` is set) · Bootstrap 5.3.3 · Devise 5.0 · rspec-rails 8.1 · cucumber-rails 4.2

## Setup, Seed, Run, Test

```bash
bundle install
bin/rails db:prepare && bin/rails db:seed   # two demo clubs
bin/rails server                            # http://localhost:3000

bundle exec rspec                           # 78 examples
bundle exec cucumber                        # 3 features, 8 scenarios
bundle exec brakeman --no-pager -q
```

No keys are needed. Optional env vars: `AI_API_KEY` (OpenRouter/Groq/GitHub Models/DeepSeek; without it a deterministic HHI-based fallback is used), `COINGECKO_API_KEY`, `DATABASE_URL`.

## Demo Accounts

Password for all: `Password123!` (synthetic; override with `DEMO_ACCOUNT_PASSWORD`).

| Organization | Admin | Supervisor | Investors |
| :--- | :--- | :--- | :--- |
| Alpha Quant Club | `admin@alphaquant.club` | `supervisor@alphaquant.club` | `alice@alphaquant.club`, `bob@alphaquant.club` (has an empty portfolio for the AI-block demo) |
| Harbour Peak Ventures | `admin@harbourpeak.club` | `supervisor@harbourpeak.club` | `charlie@harbourpeak.club`, `diana@harbourpeak.club` |

## Coverage

SimpleCov (started in `spec/rails_helper.rb` and `features/support/env.rb`, merged RSpec + Cucumber, fails below 80%) over `app/models`, `controllers`, `services`, `helpers`. Reproduce by running both suites above, then open `coverage/index.html`.

**Result:** 100.00% line (417/417), 95.19% branch (99/104).

## TDD/BDD Iteration

*Story:* As an investor, I want AI reports only for non-empty portfolios, locked once generated, so my audit history can't be altered.

1. **Red (BDD):** `features/ai_analysis.feature` — analysing an empty portfolio shows "Portfolio requires at least one holding before analysis." and creates no report; analysing a portfolio with 1.0 BTC shows scores and an "Immutable Record" badge, and a later `PATCH` is rejected.
2. **Red (TDD):** `spec/models/ai_report_spec.rb`, `spec/services/gemini_analysis_service_spec.rb`, `spec/requests/ai_reports_spec.rb` expect `EmptyPortfolioError`, WebMock-stubbed AI responses, and `ActiveRecord::ReadOnlyRecord` on update/destroy.
3. **Green/Refactor:** added the `AiReport` validation, `readonly?` and destroy guard; the analysis service with HHI fallback; controller rescue and blocked update/destroy.

## Known Limitations

- Public CoinGecko API is rate-limited; prices are cached 2 minutes and fall back to other sources or reference prices on HTTP 429.
- Holdings are aggregate positions, not multi-lot ledgers.

## Acknowledgements

- **Libraries:** Rails, Devise, Bootstrap/Bootstrap Icons, RSpec, Cucumber, FactoryBot, WebMock, SimpleCov, Brakeman; price data from CoinGecko, Coinbase and Binance public APIs.
- **AI assistance:** <TOOLS_USED> was used for <MAIN_FORMS_OF_ASSISTANCE, e.g. code suggestions, debugging, README drafting>. All output was reviewed and tested by the author, who is responsible for its correctness.
- **Shared baseline:** none (solo project throughout).
