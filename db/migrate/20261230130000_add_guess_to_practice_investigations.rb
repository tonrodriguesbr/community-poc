# O diagnóstico dado na semana do incidente passa a ser um palpite, que pode mudar. cause_id é o atual.
class AddGuessToPracticeInvestigations < ActiveRecord::Migration[8.1]
  def up
    add_reference :practice_investigations, :first_cause, foreign_key: { to_table: :practice_causes }
    add_column :practice_investigations, :result_seen_at, :datetime

    execute "UPDATE practice_investigations SET first_cause_id = cause_id"
    # Até aqui, a resposta vinha com o diagnóstico: quem deu o seu em um incidente antigo já a viu. No desta
    # semana, ela volta a ficar escondida até a segunda-feira.
    execute <<~SQL
      UPDATE practice_investigations SET result_seen_at = diagnosed_at
      FROM practice_incidents
      WHERE practice_incidents.id = practice_investigations.incident_id
        AND practice_incidents.published_on + 7 <= '#{Date.current.iso8601}'
    SQL

    add_check_constraint :practice_investigations, "(first_cause_id IS NULL) = (cause_id IS NULL)",
      name: "practice_investigations_first_cause_kept"
  end

  def down
    remove_check_constraint :practice_investigations, name: "practice_investigations_first_cause_kept"
    remove_column :practice_investigations, :result_seen_at
    remove_reference :practice_investigations, :first_cause, foreign_key: { to_table: :practice_causes }
  end
end
