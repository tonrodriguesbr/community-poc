class AddArchivingToLearning < ActiveRecord::Migration[8.1]
  def change
    # Nulo é uma aula ativa. A data diz desde quando ela está fora do curso.
    add_column :learning_lessons, :archived_at, :datetime

    # O curso só terminou para esta pessoa porque uma aula que faltava a ela foi arquivada. Restaurar essa
    # aula o reabre.
    add_column :learning_enrollments, :completed_by_archiving, :boolean, null: false, default: false
    add_check_constraint :learning_enrollments, "NOT completed_by_archiving OR completed_at IS NOT NULL",
      name: "learning_enrollments_archiving_completes"
  end
end
