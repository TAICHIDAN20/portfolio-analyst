require "rails_helper"

RSpec.describe "Home and Authentication", type: :request do
  let!(:org) { create(:organization, name: "Alpha Club") }

  describe "GET /" do
    it "renders landing page for unauthenticated visitors" do
      get root_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("PortfolioAnalyst")
      expect(response.body).to include("Course Demonstration")
    end

    it "redirects signed-in users to their portfolios dashboard" do
      user = create(:user, organization: org)
      sign_in user
      get root_path
      expect(response).to redirect_to(portfolios_path)
    end
  end

  describe "Devise Sign-Up Organization Assignment & Role Security" do
    it "assigns new users to the selected organization and prevents self-assigning admin role" do
      expect {
        post user_registration_path, params: {
          user: {
            email: "newinvestor@alphaclub.org",
            password: "Password123!",
            password_confirmation: "Password123!",
            organization_id: org.id,
            role: "admin"
          }
        }
      }.to change(User, :count).by(1)

      created_user = User.find_by!(email: "newinvestor@alphaclub.org")
      expect(created_user.organization).to eq(org)
      expect(created_user.role).to eq("investor")
    end
  end
end
