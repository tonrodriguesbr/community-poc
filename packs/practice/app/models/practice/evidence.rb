module Practice
  # Uma pista ligada a uma causa, com o que ela diz sobre ela em uma frase. Quem escreveu é a pessoa da
  # investigação. As telas a leem por Investigation#board.
  class Evidence < ApplicationRecord
    MAX_LENGTH = 280

    # points_to: a pista aponta para a causa. rules_out: ela a descarta.
    enum :stance, %w[ points_to rules_out ].index_by(&:itself), scopes: false, instance_methods: false,
      validate: { message: "Escolha o que a pista diz sobre a causa" }

    belongs_to :investigation
    belongs_to :clue, optional: true
    belongs_to :cause, optional: true

    # Uma frase só: a quebra de linha vira espaço. O PostgreSQL não aceita o caractere nulo.
    normalizes :body, with: ->(body) { body.delete("\0").squish }

    validates :clue, presence: { message: "Escolha uma pista que você abriu" }
    validates :cause, presence: { message: "Escolha uma causa" }
    validates :body, presence: { message: "Escreva o que a pista mostra" },
      length: { maximum: MAX_LENGTH, message: "Use até #{MAX_LENGTH} letras" }

    # Só dentro da trava da investigação, por Investigation.publish_evidence. A mesma ligação, com o mesmo
    # conteúdo, é um reenvio: devolve a que existe. Com erro, devolve a evidência sem gravar.
    def self.publish(investigation, clue_id:, cause_id:, stance:, body:)
      evidence = new(investigation:, stance:, body:,
        clue: pick(investigation.opened_clues, clue_id), cause: pick(investigation.incident.causes, cause_id))
      return evidence if evidence.refuse_late

      twin = evidence.twin
      return twin if twin && [ twin.stance, twin.body ] == [ evidence.stance, evidence.body ]

      evidence.validate
      evidence.errors.add(:base, "Você já ligou esta pista a esta causa") if twin
      evidence.save if evidence.errors.none?
      evidence
    end

    def self.pick(records, id) = records.find { it.id.to_s == id.to_s }
    private_class_method :pick

    # Troca o que a pista diz e a frase, até domingo. A pista e a causa não mudam: para isso, a pessoa apaga e
    # publica outra. Com erro, devolve false, não grava e mantém o que foi preenchido.
    def edit(user_id:, stance:, body:)
      require_author(user_id)

      locked do
        assign_attributes(stance:, body:)
        !refuse_late && save
      end
    end

    # Apaga do banco, sem volta, também depois da semana.
    def remove(user_id:)
      require_author(user_id)
      locked { destroy! }
    end

    def require_author(user_id)
      raise NoAccess unless investigation.user_id == user_id
    end

    # Depois da semana, ninguém escreve nem edita. Devolve se recusou.
    def refuse_late
      return false unless investigation.week_over?

      errors.add(:base, "A semana deste incidente acabou")
      true
    end

    # A evidência que já liga esta pista a esta causa, ou nil.
    def twin
      return unless clue && cause

      investigation.evidences.where(clue:, cause:).where.not(id:).first
    end

    private
      # A mesma trava de quem publica. Se alguém apagou antes, a evidência não existe mais.
      def locked
        investigation.with_lock do
          reload
          yield
        end
      end
  end
end
