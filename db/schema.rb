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

ActiveRecord::Schema[8.1].define(version: 2026_12_30_140000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "community_answers", force: :cascade do |t|
    t.bigint "question_id", null: false
    t.bigint "user_id", null: false
    t.text "body", null: false
    t.datetime "edited_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "question_id, user_id, md5(body)", name: "index_community_answers_on_question_author_and_body", unique: true
  end

  create_table "community_questions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "topic"
    t.text "body", null: false
    t.datetime "edited_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "accepted_answer_id"
    t.bigint "lesson_id"
    t.bigint "course_id"
    t.integer "video_second"
    t.string "external_video_id"
    t.index "user_id, lesson_id, external_video_id, video_second, md5(body)", name: "index_community_questions_on_author_place_and_body", unique: true, where: "(lesson_id IS NOT NULL)", nulls_not_distinct: true
    t.index "user_id, topic, md5(body)", name: "index_community_questions_on_author_topic_and_body", unique: true
    t.index ["accepted_answer_id"], name: "index_community_questions_on_accepted_answer_id"
    t.index ["course_id"], name: "index_community_questions_on_course_id"
    t.index ["lesson_id"], name: "index_community_questions_on_lesson_id"
    t.check_constraint "external_video_id IS NULL OR video_second IS NOT NULL", name: "community_questions_video_of_minute"
    t.check_constraint "topic IS NOT NULL AND lesson_id IS NULL AND course_id IS NULL AND video_second IS NULL OR topic IS NULL AND lesson_id IS NOT NULL AND course_id IS NOT NULL AND (video_second IS NULL OR video_second >= 0 AND video_second <= 86400)", name: "community_questions_place"
  end

  create_table "identity_interests", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "topic", null: false
    t.string "kind", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "topic", "kind"], name: "index_identity_interests_on_user_id_and_topic_and_kind", unique: true
    t.check_constraint "kind::text = ANY (ARRAY['learn'::character varying::text, 'help'::character varying::text])", name: "identity_interests_kind_known"
  end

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
    t.string "headline", limit: 60
    t.string "current_work", limit: 140
    t.string "weekly_time"
    t.datetime "onboarding_closed_at"
    t.string "role", default: "member", null: false
    t.index ["email"], name: "index_identity_users_on_email", unique: true
    t.check_constraint "role::text = ANY (ARRAY['member'::character varying::text, 'admin'::character varying::text])", name: "identity_users_role_known"
    t.check_constraint "weekly_time::text = ANY (ARRAY['under_1h'::character varying::text, 'from_1h_to_3h'::character varying::text, 'over_3h'::character varying::text])", name: "identity_users_weekly_time_known"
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
    t.string "topic"
    t.uuid "submission_token"
    t.index ["submission_token"], name: "index_learning_courses_on_submission_token", unique: true
  end

  create_table "learning_decision_answers", force: :cascade do |t|
    t.bigint "decision_point_id", null: false
    t.bigint "decision_option_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["decision_option_id"], name: "index_learning_decision_answers_on_decision_option_id"
    t.index ["decision_point_id", "user_id"], name: "idx_on_decision_point_id_user_id_d672b77012", unique: true
  end

  create_table "learning_decision_options", force: :cascade do |t|
    t.bigint "decision_point_id", null: false
    t.string "body", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["decision_point_id"], name: "index_learning_decision_options_on_decision_point_id"
  end

  create_table "learning_decision_points", force: :cascade do |t|
    t.bigint "lesson_id", null: false
    t.string "external_video_id", null: false
    t.integer "video_second", null: false
    t.text "question", null: false
    t.datetime "archived_at"
    t.uuid "submission_token"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lesson_id", "external_video_id", "video_second"], name: "index_learning_decision_points_on_place", unique: true, where: "(archived_at IS NULL)"
    t.index ["lesson_id"], name: "index_learning_decision_points_on_lesson_id"
    t.index ["submission_token"], name: "index_learning_decision_points_on_submission_token", unique: true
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
    t.uuid "submission_token"
    t.datetime "archived_at"
    t.index ["section_id"], name: "index_learning_lessons_on_section_id"
    t.index ["submission_token"], name: "index_learning_lessons_on_submission_token", unique: true
    t.check_constraint "kind::text = 'video'::text AND external_video_id IS NOT NULL AND external_video_author IS NOT NULL OR kind::text = 'text'::text AND body IS NOT NULL", name: "learning_lessons_content_matches_kind"
  end

  create_table "learning_sections", force: :cascade do |t|
    t.bigint "course_id", null: false
    t.string "title", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "submission_token"
    t.index ["course_id"], name: "index_learning_sections_on_course_id"
    t.index ["submission_token"], name: "index_learning_sections_on_submission_token", unique: true
  end

  create_table "practice_causes", force: :cascade do |t|
    t.bigint "incident_id", null: false
    t.string "description", null: false
    t.boolean "actual", default: false, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["incident_id"], name: "index_practice_causes_on_actual", unique: true, where: "actual"
    t.index ["incident_id"], name: "index_practice_causes_on_incident_id"
  end

  create_table "practice_clue_openings", force: :cascade do |t|
    t.bigint "investigation_id", null: false
    t.bigint "clue_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["clue_id"], name: "index_practice_clue_openings_on_clue_id"
    t.index ["investigation_id", "clue_id"], name: "index_practice_clue_openings_on_investigation_id_and_clue_id", unique: true
  end

  create_table "practice_clues", force: :cascade do |t|
    t.bigint "incident_id", null: false
    t.string "kind", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["incident_id", "position"], name: "index_practice_clues_on_incident_id_and_position", unique: true
    t.check_constraint "\"position\" >= 1 AND \"position\" <= 5", name: "practice_clues_position_is_a_weekday"
  end

  create_table "practice_evidences", force: :cascade do |t|
    t.bigint "investigation_id", null: false
    t.bigint "clue_id", null: false
    t.bigint "cause_id", null: false
    t.string "stance", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cause_id"], name: "index_practice_evidences_on_cause_id"
    t.index ["clue_id"], name: "index_practice_evidences_on_clue_id"
    t.index ["investigation_id", "clue_id", "cause_id"], name: "idx_on_investigation_id_clue_id_cause_id_a583248146", unique: true
    t.check_constraint "stance::text = ANY (ARRAY['points_to'::character varying, 'rules_out'::character varying]::text[])", name: "practice_evidences_known_stance"
  end

  create_table "practice_incidents", force: :cascade do |t|
    t.string "title", null: false
    t.text "situation", null: false
    t.text "explanation", null: false
    t.date "published_on", null: false
    t.bigint "course_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["published_on"], name: "index_practice_incidents_on_published_on", unique: true
    t.check_constraint "EXTRACT(isodow FROM published_on) = 1::numeric", name: "practice_incidents_published_on_monday"
  end

  create_table "practice_investigations", force: :cascade do |t|
    t.bigint "incident_id", null: false
    t.bigint "user_id", null: false
    t.bigint "cause_id"
    t.datetime "diagnosed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "first_cause_id"
    t.datetime "result_seen_at"
    t.index ["cause_id"], name: "index_practice_investigations_on_cause_id"
    t.index ["first_cause_id"], name: "index_practice_investigations_on_first_cause_id"
    t.index ["incident_id", "user_id"], name: "index_practice_investigations_on_incident_id_and_user_id", unique: true
    t.check_constraint "(cause_id IS NULL) = (diagnosed_at IS NULL)", name: "practice_investigations_diagnosis_complete"
    t.check_constraint "(first_cause_id IS NULL) = (cause_id IS NULL)", name: "practice_investigations_first_cause_kept"
  end

  add_foreign_key "community_answers", "community_questions", column: "question_id", on_delete: :cascade
  add_foreign_key "community_questions", "community_answers", column: "accepted_answer_id", on_delete: :nullify
  add_foreign_key "identity_interests", "identity_users", column: "user_id"
  add_foreign_key "identity_sessions", "identity_users", column: "user_id"
  add_foreign_key "learning_course_instructors", "learning_courses", column: "course_id"
  add_foreign_key "learning_decision_answers", "learning_decision_options", column: "decision_option_id"
  add_foreign_key "learning_decision_answers", "learning_decision_points", column: "decision_point_id"
  add_foreign_key "learning_decision_options", "learning_decision_points", column: "decision_point_id"
  add_foreign_key "learning_decision_points", "learning_lessons", column: "lesson_id"
  add_foreign_key "learning_enrollments", "learning_courses", column: "course_id"
  add_foreign_key "learning_lesson_progresses", "learning_lessons", column: "lesson_id"
  add_foreign_key "learning_lessons", "learning_sections", column: "section_id"
  add_foreign_key "learning_sections", "learning_courses", column: "course_id"
  add_foreign_key "practice_causes", "practice_incidents", column: "incident_id"
  add_foreign_key "practice_clue_openings", "practice_clues", column: "clue_id"
  add_foreign_key "practice_clue_openings", "practice_investigations", column: "investigation_id"
  add_foreign_key "practice_clues", "practice_incidents", column: "incident_id"
  add_foreign_key "practice_evidences", "practice_causes", column: "cause_id"
  add_foreign_key "practice_evidences", "practice_clues", column: "clue_id"
  add_foreign_key "practice_evidences", "practice_investigations", column: "investigation_id"
  add_foreign_key "practice_investigations", "practice_causes", column: "cause_id"
  add_foreign_key "practice_investigations", "practice_causes", column: "first_cause_id"
  add_foreign_key "practice_investigations", "practice_incidents", column: "incident_id"
end
