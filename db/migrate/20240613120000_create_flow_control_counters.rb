class CreateFlowControlCounters < ActiveRecord::Migration[7.1]
  def change
    create_table :flow_control_counters, id: false do |t|
      t.string :key_hash, null: false, primary_key: true
      t.datetime :window_beg, null: false
      t.integer :in_flight, null: false, default: 0
      t.integer :completed, null: false, default: 0
      t.timestamps
    end
    add_index :flow_control_counters, :window_beg
  end
end
