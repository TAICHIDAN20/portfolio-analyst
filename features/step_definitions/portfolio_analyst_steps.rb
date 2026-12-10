After do
  ENV.delete("GEMINI_API_KEY") if @stubbed_gemini_key
end

Given("CoinGecko market prices are BTC at {float}, ETH at {float}, and SOL at {float}") do |btc, eth, sol|
  stub_request(:get, /api\.coingecko\.com/)
    .to_return(
      status: 200,
      body: {
        bitcoin: { usd: btc },
        ethereum: { usd: eth },
        solana: { usd: sol },
        "usd-coin": { usd: 1.0 }
      }.to_json,
      headers: { "Content-Type" => "application/json" }
    )
end

Given("Gemini AI API returns risk score {int}, diversification score {int}, and recommendation {string}") do |risk, div, rec|
  @stubbed_gemini_key = true
  ENV["GEMINI_API_KEY"] = "cucumber-test-gemini-key"
  payload = {
    candidates: [
      {
        content: {
          parts: [
            {
              text: {
                risk_score: risk,
                diversification_score: div,
                recommendation: rec
              }.to_json
            }
          ]
        }
      }
    ]
  }

  stub_request(:post, /generativelanguage\.googleapis\.com/)
    .to_return(status: 200, body: payload.to_json, headers: { "Content-Type" => "application/json" })
end

Given("Gemini AI Chat API replies {string}") do |reply_text|
  @stubbed_gemini_key = true
  ENV["GEMINI_API_KEY"] = "cucumber-test-gemini-key"
  payload = {
    candidates: [
      {
        content: {
          parts: [ { text: reply_text } ]
        }
      }
    ]
  }
  stub_request(:post, /generativelanguage\.googleapis\.com/)
    .to_return(status: 200, body: payload.to_json, headers: { "Content-Type" => "application/json" })
end

Given("{string} has an AI report with risk score {int} and diversification score {int}") do |portfolio_name, risk, div|
  portfolio = Portfolio.find_by!(name: portfolio_name)
  portfolio.ai_reports.create!(
    risk_score: risk,
    diversification_score: div,
    recommendation: "Seeded test risk evaluation."
  )
end

Given("the following organizations exist:") do |table|
  table.hashes.each do |row|
    Organization.find_or_create_by!(name: row["name"]) do |org|
      org.description = row["description"]
    end
  end
end

Given("the following users exist:") do |table|
  table.hashes.each do |row|
    org = Organization.find_by!(name: row["organization"])
    User.create!(
      email: row["email"],
      password: row["password"],
      password_confirmation: row["password"],
      role: row["role"],
      organization: org
    )
  end
end

Given("I am signed in as {string} with password {string}") do |email, password|
  visit root_path
  visit new_user_session_path
  fill_in "Email", with: email
  fill_in "Password", with: password
  click_button "Sign In"
end

Given("{string} has an empty portfolio {string}") do |email, portfolio_name|
  user = User.find_by!(email: email)
  user.portfolios.create!(name: portfolio_name)
end

Given("{string} has a portfolio {string} with {float} {string} bought at {float}") do |email, portfolio_name, qty, symbol, price|
  user = User.find_by!(email: email)
  portfolio = user.portfolios.find_or_create_by!(name: portfolio_name)
  portfolio.holdings.create!(coin_symbol: symbol, quantity: qty, purchase_price: price)
end

When("I visit the registration page") do
  visit new_user_registration_path
end

When("I visit the portfolios page") do
  visit portfolios_path
end

When("I visit the portfolio page for {string}") do |portfolio_name|
  portfolio = Portfolio.find_by!(name: portfolio_name)
  visit portfolio_path(portfolio)
end

When("I directly request the portfolio page for {string}") do |portfolio_name|
  portfolio = Portfolio.find_by!(name: portfolio_name)
  visit portfolio_path(portfolio)
end

When("I directly visit the Admin Dashboard") do
  visit admin_dashboard_path
end

When("I directly visit the Supervisor Portal") do
  visit supervisor_dashboard_path
end

When("I inspect club member {string}") do |email|
  member = User.find_by!(email: email)
  visit supervisor_member_path(member)
end

When("I attempt to create a portfolio as a supervisor") do
  page.driver.submit :post, portfolios_path, { portfolio: { name: "Forbidden Supervisor Portfolio" } }
  visit page.driver.response.location if page.driver.response.redirect?
end

When("I follow {string}") do |link_text|
  click_link link_text
end

When("I press {string}") do |button_text|
  click_button button_text
end

When("I fill in {string} with {string}") do |field, value|
  fill_in field, with: value
end

When("I select {string} from {string}") do |option, field|
  select option, from: field
end

When("I edit the {string} holding with quantity {string} and purchase price {string}") do |symbol, qty, price|
  holding = Holding.find_by!(coin_symbol: symbol.upcase)
  within("#holding-#{holding.id}") do
    click_link "Edit"
  end
  fill_in "Quantity", with: qty
  fill_in "Purchase Price (USD)", with: price
  click_button "Update Holding"
end

When("I delete the {string} holding") do |symbol|
  holding = Holding.find_by!(coin_symbol: symbol.upcase)
  within("#holding-#{holding.id}") do
    click_button "Delete"
  end
end

When("I attempt to tamper with or delete the latest AI report for {string}") do |portfolio_name|
  portfolio = Portfolio.find_by!(name: portfolio_name)
  report = portfolio.latest_ai_report
  @original_recommendation = report.recommendation

  page.driver.submit :patch, portfolio_ai_report_path(portfolio, report), { ai_report: { recommendation: "Tampered!" } }
  visit page.driver.response.location if page.driver.response.redirect?
end

Then("I should see {string}") do |text|
  expect(page).to have_content(text)
end

Then("I should not see {string}") do |text|
  expect(page).not_to have_content(text)
end

Then("the members table should not list {string}") do |email|
  within("#organization-members-table") do
    expect(page).not_to have_content(email)
  end
end

Then("{string} should have {int} AI reports") do |portfolio_name, expected_count|
  portfolio = Portfolio.find_by!(name: portfolio_name)
  expect(portfolio.ai_reports.count).to eq(expected_count)
end

Then("the latest AI report for {string} should remain unchanged") do |portfolio_name|
  portfolio = Portfolio.find_by!(name: portfolio_name)
  expect(portfolio.latest_ai_report.reload.recommendation).to eq(@original_recommendation)
end
