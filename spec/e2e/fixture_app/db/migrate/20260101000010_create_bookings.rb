class CreateBookings < ActiveRecord::Migration[7.2]
  def change
    create_table :bookings do |t|
      t.string :name
      t.string :code
      t.string :secret_note

      t.timestamps
    end
  end
end
