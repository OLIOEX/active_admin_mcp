class CreateVenues < ActiveRecord::Migration[7.2]
  def change
    create_table :venues do |t|
      t.string :name
      t.string :secret_note
      t.boolean :verified, default: false, null: false

      t.timestamps
    end
  end
end
