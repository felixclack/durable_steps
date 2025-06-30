class CreateEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :events do |t|
      t.string :event_id, null: false
      t.string :name, null: false
      t.jsonb :data, default: {}, null: false
      t.string :app_id
      t.datetime :received_at, null: false
      t.string :status, default: "pending", null: false
      t.text :error_message
      t.integer :retry_count, default: 0

      t.timestamps
    end

    add_index :events, :event_id, unique: true
    add_index :events, :name
    add_index :events, :received_at
    add_index :events, :status
    add_index :events, [:app_id, :name]
  end
end
