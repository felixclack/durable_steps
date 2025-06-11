class CreateFlowControlCounters < ActiveRecord::Migration[7.1]
  def change
    create_table :flow_control_counters, id: :bigint, primary_key: :key_hash do |t|
      t.datetime :window_beg, null: false
      t.integer  :in_flight,  null: false, default: 0
      t.integer  :completed,  null: false, default: 0
      t.timestamps
    end

    add_index :flow_control_counters, :window_beg
  end
end