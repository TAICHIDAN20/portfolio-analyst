Feature: Portfolio and Holding Management with CoinGecko Valuation
  As an investor belonging to an investment club organization
  I want to manage my simulated crypto portfolios and holdings and view live CoinGecko valuations
  So that I can track market value and unrealized profit/loss accurately

  Background:
    Given CoinGecko market prices are BTC at 90000.00, ETH at 3500.00, and SOL at 200.00
    And the following organizations exist:
      | name                  | description                                  |
      | Alpha Quant Club      | Quantitative digital-asset investment club   |
      | Harbour Peak Ventures | Multi-strategy macro investment club         |
    And the following users exist:
      | email                  | password     | role     | organization     |
      | alice@alphaquant.club  | Password123! | investor | Alpha Quant Club |

  Scenario: New user registers into an investment club as an investor
    When I visit the registration page
    And I select "Alpha Quant Club" from "Investment Club (Organization)"
    And I fill in "Email" with "newmember@alphaquant.club"
    And I fill in "Password" with "Password123!"
    And I fill in "Confirm Password" with "Password123!"
    And I press "Create Investor Account"
    Then I should see "My Portfolios"
    And I should see "Alpha Quant Club"

  Scenario: Create portfolio, add holding, view CoinGecko profit/loss, edit holding, and delete holding
    Given I am signed in as "alice@alphaquant.club" with password "Password123!"
    When I follow "New Portfolio"
    And I fill in "Portfolio Name" with "Core Layer-1 Fund"
    And I press "Create Portfolio"
    Then I should see "Portfolio 'Core Layer-1 Fund' was successfully created."
    When I follow "Add Holding"
    And I fill in "Coin Symbol" with "btc"
    And I fill in "Quantity" with "2.0"
    And I fill in "Purchase Price (USD)" with "60000"
    And I press "Save Holding"
    Then I should see "Added BTC holding to Core Layer-1 Fund."
    And I should see "$180,000.00"
    And I should see "+$60,000.00"
    And I should see "+50.00%"
    When I edit the "BTC" holding with quantity "3.0" and purchase price "60000"
    Then I should see "Updated BTC holding."
    And I should see "$270,000.00"
    When I delete the "BTC" holding
    Then I should see "Removed BTC holding."
    And I should see "This portfolio has no holdings yet."

  Scenario: Search, filter, rename, and delete portfolios
    Given I am signed in as "alice@alphaquant.club" with password "Password123!"
    And "alice@alphaquant.club" has a portfolio "Bitcoin Treasury" with 1.0 "BTC" bought at 70000.00
    And "alice@alphaquant.club" has a portfolio "Solana Ecosystem" with 50.0 "SOL" bought at 140.00
    When I visit the portfolios page
    And I fill in "Search Portfolios or Coins" with "Solana"
    And I press "Filter"
    Then I should see "Solana Ecosystem"
    And I should not see "Bitcoin Treasury"
    When I follow "Reset"
    And I select "BTC" from "Filter by Asset"
    And I press "Filter"
    Then I should see "Bitcoin Treasury"
    And I should not see "Solana Ecosystem"
    When I follow "Bitcoin Treasury"
    And I follow "Edit Portfolio"
    And I fill in "Portfolio Name" with "Primary BTC Vault"
    And I press "Update Portfolio"
    Then I should see "Portfolio was successfully updated."
    And I should see "Primary BTC Vault"
    When I press "Delete Portfolio"
    Then I should see "Portfolio 'Primary BTC Vault' was deleted."
