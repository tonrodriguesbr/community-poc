# O código do formulário que criou cada linha: um reenvio encontra a que já existe, em vez de criar outra.
class AddSubmissionTokenToLearningContent < ActiveRecord::Migration[8.1]
  def change
    %i[ learning_courses learning_sections learning_lessons ].each do |table|
      add_column table, :submission_token, :uuid
      add_index table, :submission_token, unique: true
    end
  end
end
