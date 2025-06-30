# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2025_06_30_095758) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "events", force: :cascade do |t|
    t.string "event_id", null: false
    t.string "name", null: false
    t.jsonb "data", default: {}, null: false
    t.string "app_id"
    t.datetime "received_at", null: false
    t.string "status", default: "pending", null: false
    t.text "error_message"
    t.integer "retry_count", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "name"], name: "index_events_on_app_id_and_name"
    t.index ["event_id"], name: "index_events_on_event_id", unique: true
    t.index ["name"], name: "index_events_on_name"
    t.index ["received_at"], name: "index_events_on_received_at"
    t.index ["status"], name: "index_events_on_status"
  end

  create_table "flow_control_counters", primary_key: "key_hash", id: :string, force: :cascade do |t|
    t.datetime "window_beg", null: false
    t.integer "in_flight", default: 0, null: false
    t.integer "completed", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["window_beg"], name: "index_flow_control_counters_on_window_beg"
  end
end
