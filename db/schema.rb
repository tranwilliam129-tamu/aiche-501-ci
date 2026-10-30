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

ActiveRecord::Schema[8.1].define(version: 2026_10_30_000000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "attendances", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "event_id", null: false
    t.bigint "member_id", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_attendances_on_event_id"
    t.index ["member_id", "event_id"], name: "index_attendances_on_member_id_and_event_id", unique: true
    t.index ["member_id"], name: "index_attendances_on_member_id"
  end

  create_table "event_types", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_event_types_on_lower_name", unique: true
    t.check_constraint "name::text = btrim(name::text) AND name::text <> ''::text", name: "event_types_name_present_and_trimmed"
  end

  create_table "events", force: :cascade do |t|
    t.string "check_in_code", limit: 32
    t.datetime "created_at", null: false
    t.date "date"
    t.text "description"
    t.bigint "event_type_id", null: false
    t.string "location"
    t.string "name"
    t.string "status", default: "open", null: false
    t.datetime "updated_at", null: false
    t.index ["check_in_code"], name: "index_events_on_check_in_code", unique: true
    t.index ["event_type_id"], name: "index_events_on_event_type_id"
    t.check_constraint "check_in_code IS NULL OR check_in_code::text ~ '^[A-Z0-9-]{4,32}$'::text", name: "events_check_in_code_format"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying, 'rescheduled'::character varying, 'canceled'::character varying, 'finished'::character varying]::text[])", name: "events_status_allowed"
  end

  create_table "members", force: :cascade do |t|
    t.string "classification"
    t.datetime "created_at", null: false
    t.string "email"
    t.string "first_name"
    t.string "google_name"
    t.string "google_uid"
    t.string "last_name"
    t.string "major"
    t.boolean "profile_completion_required", default: false, null: false
    t.bigint "role_id", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_members_on_email", unique: true
    t.index ["google_uid"], name: "index_members_on_google_uid", unique: true
    t.index ["role_id"], name: "index_members_on_role_id"
    t.check_constraint "email::text = lower(btrim(email::text, ' \t\n\r\f'::text || chr(11)))", name: "members_email_normalized"
    t.check_constraint "google_uid IS NULL OR google_uid::text <> ''::text AND google_uid::text = btrim(google_uid::text)", name: "members_google_uid_present"
  end

  create_table "roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_roles_on_lower_name", unique: true
    t.check_constraint "name::text = btrim(name::text) AND name::text <> ''::text", name: "roles_name_present_and_trimmed"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", null: false
    t.datetime "created_at", null: false
    t.binary "key", null: false
    t.bigint "key_hash", null: false
    t.binary "value", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  add_foreign_key "attendances", "events"
  add_foreign_key "attendances", "members"
  add_foreign_key "events", "event_types"
  add_foreign_key "members", "roles"
end
