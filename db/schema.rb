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

ActiveRecord::Schema[8.1].define(version: 2026_12_28_130001) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "identity_sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_identity_sessions_on_user_id"
  end

  create_table "identity_users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_identity_users_on_email", unique: true
  end

  create_table "learning_course_instructors", force: :cascade do |t|
    t.bigint "course_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["course_id", "user_id"], name: "index_learning_course_instructors_on_course_id_and_user_id", unique: true
  end

  create_table "learning_courses", force: :cascade do |t|
    t.string "title", null: false
    t.text "description", default: "", null: false
    t.string "status", default: "draft", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "learning_enrollments", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "course_id", null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["course_id"], name: "index_learning_enrollments_on_course_id"
    t.index ["user_id", "course_id"], name: "index_learning_enrollments_on_user_id_and_course_id", unique: true
  end

  create_table "learning_lesson_progresses", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "lesson_id", null: false
    t.integer "position_seconds", default: 0, null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lesson_id"], name: "index_learning_lesson_progresses_on_lesson_id"
    t.index ["user_id", "lesson_id"], name: "index_learning_lesson_progresses_on_user_id_and_lesson_id", unique: true
  end

  create_table "learning_lessons", force: :cascade do |t|
    t.bigint "section_id", null: false
    t.string "title", null: false
    t.string "kind", null: false
    t.string "external_video_id"
    t.string "external_video_author"
    t.text "body"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["section_id"], name: "index_learning_lessons_on_section_id"
    t.check_constraint "kind::text = 'video'::text AND external_video_id IS NOT NULL AND external_video_author IS NOT NULL OR kind::text = 'text'::text AND body IS NOT NULL", name: "learning_lessons_content_matches_kind"
  end

  create_table "learning_sections", force: :cascade do |t|
    t.bigint "course_id", null: false
    t.string "title", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["course_id"], name: "index_learning_sections_on_course_id"
  end

  add_foreign_key "identity_sessions", "identity_users", column: "user_id"
  add_foreign_key "learning_course_instructors", "learning_courses", column: "course_id"
  add_foreign_key "learning_enrollments", "learning_courses", column: "course_id"
  add_foreign_key "learning_lesson_progresses", "learning_lessons", column: "lesson_id"
  add_foreign_key "learning_lessons", "learning_sections", column: "section_id"
  add_foreign_key "learning_sections", "learning_courses", column: "course_id"
end
