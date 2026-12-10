class CreateHoldings < ActiveRecord::Migration[8.1]
  def change
    create_table :holdings do |t|
      t.references :portfolio, null: false, foreign_key: true
      t.string :coin_symbol, null: false
      t.decimal :quantity, precision: 18, scale: 8, null: false
      t.decimal :purchase_price, precision: 18, scale: 2, null: false

      t.timestamps
    end

    add_index :holdings, :coin_symbol
  end
end
