Feature: Gemini AI Portfolio Analysis and Immutability Rules
  As an investor in an investment club
  I want to generate Gemini AI risk and diversification reports for non-empty portfolios
  So that I receive actionable insights preserved as an immutable audit record

  Background:
    Given CoinGecko market prices are BTC at 92000.00, ETH at 3600.00, and SOL at 195.00
    And Gemini AI API returns risk score 62, diversification score 79, and recommendation "Balanced BTC and ETH exposure; maintain quarterly rebalancing discipline."
    And the following organizations exist:
      | name             | description                        |
      | Alpha Quant Club | Quantitative digital-asset club    |
    And the following users exist:
      | email                 | password     | role     | organization     |
      | alice@alphaquant.club | Password123! | investor | Alpha Quant Club |

  Scenario: Business rule blocks AI analysis when portfolio has zero holdings
    Given "alice@alphaquant.club" has an empty portfolio "Empty Sandbox"
    And I am signed in as "alice@alphaquant.club" with password "Password123!"
    When I visit the portfolio page for "Empty Sandbox"
    And I press "Generate AI Analysis"
    Then I should see "Portfolio requires at least one holding before analysis."
    And "Empty Sandbox" should have 0 AI reports

  Scenario: Generate Gemini AI analysis for a portfolio with holdings and verify immutability
    Given "alice@alphaquant.club" has a portfolio "Alpha Core" with 1.0 "BTC" bought at 65000.00
    And I am signed in as "alice@alphaquant.club" with password "Password123!"
    When I visit the portfolio page for "Alpha Core"
    And I press "Generate AI Analysis"
    Then I should see "AI portfolio analysis generated successfully."
    And I should see "Immutable Record"
    And I should see "62"
    And I should see "79"
    And I should see "Balanced BTC and ETH exposure; maintain quarterly rebalancing discipline."
    When I attempt to tamper with or delete the latest AI report for "Alpha Core"
    Then I should see "AI reports are immutable after generation."
    And the latest AI report for "Alpha Core" should remain unchanged

  Scenario: Signed-in investor talks to the Gemini AI Advisor in their webpage
    Given "alice@alphaquant.club" has a portfolio "Alpha Core" with 1.0 "BTC" bought at 65000.00
    And Gemini AI Chat API replies "Your 1.0 BTC position in Alpha Core is up +$27,000; consider adding ETH or USDC to reduce single-coin risk."
    And I am signed in as "alice@alphaquant.club" with password "Password123!"
    When I follow "AI Advisor Chat"
    And I fill in "Ask AI Advisor" with "How is my Alpha Core risk and profit?"
    And I press "Send"
    Then I should see "AI Advisor replied."
    And I should see "How is my Alpha Core risk and profit?"
    And I should see "Your 1.0 BTC position in Alpha Core is up +$27,000"
