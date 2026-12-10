class CreateAiReports < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_reports do |t|
      t.references :portfolio, null: false, foreign_key: true
      t.integer :risk_score, null: false
      t.integer :diversification_score, null: false
      t.text :recommendation, null: false

      t.timestamps
    end
  end
end
