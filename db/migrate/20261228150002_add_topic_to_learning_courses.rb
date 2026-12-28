class AddTopicToLearningCourses < ActiveRecord::Migration[8.1]
  def change
    add_column :learning_courses, :topic, :string
  end
end
