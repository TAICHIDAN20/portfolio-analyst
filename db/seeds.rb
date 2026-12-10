puts "Seeding PortfolioAnalyst demo data (simulated financial data only)..."

alpha_club = Organization.find_or_create_by!(name: "Alpha Quant Club") do |org|
  org.description = "Quantitative digital-asset research & systematic portfolio analytics club."
end

harbour_club = Organization.find_or_create_by!(name: "Harbour Peak Ventures") do |org|
  org.description = "Multi-strategy student investment club focused on macro digital reserves and Web3 infrastructure."
end

seed_password = ENV.fetch("DEMO_ACCOUNT_PASSWORD", "Password123!")

create_demo_user = lambda do |email:, role:, organization:|
  user = User.find_or_initialize_by(email: email)
  user.organization = organization
  user.role = role
  if user.new_record?
    user.password = seed_password
    user.password_confirmation = seed_password
  end
  user.save!
  user
end

# Organization 1: Alpha Quant Club
alpha_admin = create_demo_user.call(
  email: "admin@alphaquant.club",
  role: "admin",
  organization: alpha_club
)
create_demo_user.call(
  email: "supervisor@alphaquant.club",
  role: "supervisor",
  organization: alpha_club
)
alice = create_demo_user.call(
  email: "alice@alphaquant.club",
  role: "investor",
  organization: alpha_club
)
bob = create_demo_user.call(
  email: "bob@alphaquant.club",
  role: "investor",
  organization: alpha_club
)

# Organization 2: Harbour Peak Ventures
harbour_admin = create_demo_user.call(
  email: "admin@harbourpeak.club",
  role: "admin",
  organization: harbour_club
)
create_demo_user.call(
  email: "supervisor@harbourpeak.club",
  role: "supervisor",
  organization: harbour_club
)
charlie = create_demo_user.call(
  email: "charlie@harbourpeak.club",
  role: "investor",
  organization: harbour_club
)
diana = create_demo_user.call(
  email: "diana@harbourpeak.club",
  role: "investor",
  organization: harbour_club
)

seed_portfolio = lambda do |user:, name:, holdings:, report: nil|
  portfolio = user.portfolios.find_or_create_by!(name: name)

  holdings.each do |h_attrs|
    holding = portfolio.holdings.find_or_initialize_by(coin_symbol: h_attrs[:coin_symbol])
    holding.quantity = h_attrs[:quantity]
    holding.purchase_price = h_attrs[:purchase_price]
    holding.save!
  end

  if report.present? && portfolio.ai_reports.empty? && portfolio.holdings.any?
    portfolio.ai_reports.create!(
      risk_score: report[:risk_score],
      diversification_score: report[:diversification_score],
      recommendation: report[:recommendation]
    )
  end
end

seed_portfolio.call(
  user: alpha_admin,
  name: "Club Benchmark Index",
  holdings: [
    { coin_symbol: "BTC", quantity: "0.75", purchase_price: "68000.00" },
    { coin_symbol: "ETH", quantity: "12.0", purchase_price: "2900.00" }
  ]
)

seed_portfolio.call(
  user: alice,
  name: "Core Layer-1 Growth",
  holdings: [
    { coin_symbol: "BTC", quantity: "1.25", purchase_price: "64500.00" },
    { coin_symbol: "ETH", quantity: "15.5", purchase_price: "2750.00" },
    { coin_symbol: "SOL", quantity: "120.0", purchase_price: "135.00" }
  ],
  report: {
    risk_score: 61,
    diversification_score: 76,
    recommendation: "Strong multi-chain Layer-1 foundation across BTC, ETH, and SOL with healthy unrealized appreciation. Consider periodic profit-taking if single-asset dominance exceeds 55% of total portfolio value. (Simulated educational analysis — not financial advice.)"
  }
)

seed_portfolio.call(
  user: alice,
  name: "DeFi Infrastructure Basket",
  holdings: [
    { coin_symbol: "LINK", quantity: "450.0", purchase_price: "15.80" },
    { coin_symbol: "UNI", quantity: "600.0", purchase_price: "9.40" },
    { coin_symbol: "AVAX", quantity: "200.0", purchase_price: "29.50" }
  ]
)

seed_portfolio.call(
  user: bob,
  name: "Conservative Reserve",
  holdings: [
    { coin_symbol: "BTC", quantity: "0.40", purchase_price: "72000.00" },
    { coin_symbol: "USDC", quantity: "15000.0", purchase_price: "1.00" }
  ]
)

# Empty portfolio to demonstrate the >= 1 holding business rule before AI analysis
seed_portfolio.call(
  user: bob,
  name: "New Research Watchlist",
  holdings: []
)

seed_portfolio.call(
  user: harbour_admin,
  name: "Harbour Macro Reference",
  holdings: [
    { coin_symbol: "BTC", quantity: "1.0", purchase_price: "71000.00" },
    { coin_symbol: "USDC", quantity: "25000.0", purchase_price: "1.00" }
  ]
)

seed_portfolio.call(
  user: charlie,
  name: "Altcoin Momentum",
  holdings: [
    { coin_symbol: "SOL", quantity: "180.0", purchase_price: "148.00" },
    { coin_symbol: "ADA", quantity: "12000.0", purchase_price: "0.72" },
    { coin_symbol: "DOT", quantity: "1100.0", purchase_price: "6.40" }
  ],
  report: {
    risk_score: 78,
    diversification_score: 71,
    recommendation: "Portfolio exhibits high-beta altcoin cyclicality across SOL, ADA, and DOT. Introducing core BTC/ETH or stablecoin liquidity reserves can reduce peak-to-trough volatility during market pullbacks. (Simulated educational analysis — not financial advice.)"
  }
)

seed_portfolio.call(
  user: diana,
  name: "Balanced Crypto Index",
  holdings: [
    { coin_symbol: "BTC", quantity: "0.50", purchase_price: "69500.00" },
    { coin_symbol: "ETH", quantity: "8.0", purchase_price: "3100.00" },
    { coin_symbol: "USDC", quantity: "10000.0", purchase_price: "1.00" }
  ]
)

if alice.ai_messages.empty?
  alice_core = alice.portfolios.find_by(name: "Core Layer-1 Growth")
  alice.ai_messages.create!(
    portfolio: alice_core,
    sender_role: "user",
    content: "What is my biggest concentration risk in Core Layer-1 Growth?"
  )
  alice.ai_messages.create!(
    portfolio: alice_core,
    sender_role: "assistant",
    content: "In 'Core Layer-1 Growth', BTC is your largest single-asset position by market value, complemented by ETH and SOL. Maintaining periodic rebalancing if BTC drifts above 55-60% weight helps control concentration drawdown while keeping multi-chain upside. (Simulated educational advisor)"
  )
end

puts "Seeded #{Organization.count} organizations, #{User.count} users (including read-only Club Supervisors), #{Portfolio.count} portfolios, #{Holding.count} holdings, #{AiReport.count} immutable AI reports, and #{AiMessage.count} AI chat messages."
