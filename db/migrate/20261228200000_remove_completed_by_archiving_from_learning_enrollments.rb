class RemoveCompletedByArchivingFromLearningEnrollments < ActiveRecord::Migration[8.1]
  # Restaurar uma aula reabre quem concluiu o curso sem ela, e para isso bastam as datas da aula e da conclusão.
  def change
    remove_check_constraint :learning_enrollments, "NOT completed_by_archiving OR completed_at IS NOT NULL",
      name: "learning_enrollments_archiving_completes"
    remove_column :learning_enrollments, :completed_by_archiving, :boolean, null: false, default: false
  end
end
