module Learning
  # Onde uma pessoa está em uma aula. updated_at é o momento da última posição salva ou da conclusão.
  class LessonProgress < ApplicationRecord
    POSITIONS = 0..24.hours.to_i

    # Uma página que partiu de mais longe do que isto, em segundos, está desatualizada.
    STALE_DISTANCE = 30

    belongs_to :lesson

    validates :user_id, presence: true

    scope :pending, -> { where(completed_at: nil) }
    scope :completed, -> { where.not(completed_at: nil) }

    # Salva em que segundo a pessoa está. from é a última posição que a página dela conhecia:
    # assim, uma aba esquecida não apaga o avanço feito em outro aparelho.
    #
    # video_id é o vídeo que a página toca: a posição de um vídeo não serve para outro.
    #
    # Devolve :saved, :forbidden (não é matriculada), :invalid (não é uma posição), :video_changed ou :stale.
    def self.record_position(user_id:, lesson:, seconds:, from:, video_id:)
      return :forbidden unless lesson.enrollment_of(user_id)

      seconds, from = parse_position(seconds), parse_position(from)
      return :invalid unless seconds && from

      result = transaction do
        lesson.lock_for_progress!
        next :video_changed if lesson.external_video_id != video_id

        progress = find_or_create_by!(user_id:, lesson:).lock!
        raise ActiveRecord::Rollback if progress.far_from?(from)

        progress.move_to(seconds)
        :saved
      end
      result || :stale
    end

    # Conta a aula como começada, do início. Quem já tinha progresso continua como estava.
    def self.start(user_id:, lesson:) = find_or_create_by!(user_id:, lesson:)

    # Conclui a aula e, se era a última pendente, o curso. Devolve false para quem não é matriculado.
    # A trava na matrícula põe em fila as duas últimas aulas concluídas ao mesmo tempo: sem ela,
    # cada uma veria a outra ainda pendente.
    def self.complete(user_id:, lesson:, ended: false)
      enrollment = lesson.enrollment_of(user_id) or return false

      enrollment.with_lock do
        lesson.lock_for_progress!
        find_or_create_by!(user_id:, lesson:).lock!.complete!(ended:)
        enrollment.complete_if_finished!
      end
      true
    end

    # A aula trocou de vídeo: todos recomeçam do início. updated_at fica, porque ninguém a assistiu agora, e é
    # ele que diz onde cada pessoa parou.
    def self.restart(lesson) = where(lesson:).update_all(position_seconds: 0)

    # Em que segundo o vídeo abre. Sem registro, do início.
    def self.position_of(user_id:, lesson:) = where(user_id:, lesson:).pick(:position_seconds) || 0

    # Um segundo do vídeo que chegou de fora como texto, ou nil se não é uma posição.
    def self.parse_position(value)
      seconds = value.to_s[/\A\d{1,9}\z/]&.to_i
      seconds if POSITIONS.cover?(seconds)
    end

    def completed? = completed_at.present?

    # Mantém a data original. Quem viu o vídeo até o fim recomeça do início na próxima vez.
    def complete!(ended: false)
      self.completed_at ||= Time.current
      self.position_seconds = 0 if ended
      save!
    end

    def far_from?(seconds) = (position_seconds - seconds).abs > STALE_DISTANCE

    # Toca updated_at mesmo sem mudar de segundo: é ele que diz qual aula é a mais recente.
    def move_to(seconds) = update!(position_seconds: seconds, updated_at: Time.current)
  end
end
