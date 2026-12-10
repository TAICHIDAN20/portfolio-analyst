Feature: Multi-Tenant Access Control and Organization Isolation
  As an investment club platform operator
  I want strict server-side role permissions and organization isolation
  So that private portfolios and club statistics never leak across users or organizations

  Background:
    Given CoinGecko market prices are BTC at 90000.00, ETH at 3500.00, and SOL at 200.00
    And the following organizations exist:
      | name                  | description                              |
      | Alpha Quant Club      | Quantitative digital-asset research club |
      | Harbour Peak Ventures | Multi-strategy student investment club   |
    And the following users exist:
      | email                   | password     | role     | organization          |
      | admin@alphaquant.club   | Password123! | admin    | Alpha Quant Club      |
      | alice@alphaquant.club   | Password123! | investor | Alpha Quant Club      |
      | bob@alphaquant.club     | Password123! | investor | Alpha Quant Club      |
      | admin@harbourpeak.club  | Password123! | admin    | Harbour Peak Ventures |
      | charlie@harbourpeak.club| Password123! | investor | Harbour Peak Ventures |
    And "alice@alphaquant.club" has a portfolio "Alice Private Vault" with 2.0 "BTC" bought at 60000.00
    And "charlie@harbourpeak.club" has a portfolio "Charlie Harbour Fund" with 40.0 "ETH" bought at 2500.00

  Scenario: Investor cannot access another member's portfolio even via direct URL
    Given I am signed in as "bob@alphaquant.club" with password "Password123!"
    When I directly request the portfolio page for "Alice Private Vault"
    Then I should see "Access denied. You may only access your own portfolios."
    And I should not see "Alice Private Vault"
    When I directly request the portfolio page for "Charlie Harbour Fund"
    Then I should see "Access denied. You may only access your own portfolios."
    And I should not see "Charlie Harbour Fund"

  Scenario: Investor is denied access to the Admin Dashboard
    Given I am signed in as "alice@alphaquant.club" with password "Password123!"
    When I directly visit the Admin Dashboard
    Then I should see "Access denied. Only organization admins can access the admin dashboard."

  Scenario: Organization Admin views all members and aggregate stats in own organization only
    Given I am signed in as "admin@alphaquant.club" with password "Password123!"
    When I follow "Admin Dashboard"
    Then I should see "Organization Admin Dashboard"
    And I should see "Alpha Quant Club"
    And I should see "admin@alphaquant.club"
    And I should see "alice@alphaquant.club"
    And I should see "bob@alphaquant.club"
    And I should see "$180,000.00"
    And I should not see "Harbour Peak Ventures"
    And I should not see "admin@harbourpeak.club"
    And I should not see "charlie@harbourpeak.club"
    And I should not see "$140,000.00"
    When I fill in "query" with "alice"
    And I select "Investor" from "role"
    And I press "Search"
    Then I should see "alice@alphaquant.club"
    And the members table should not list "bob@alphaquant.club"
