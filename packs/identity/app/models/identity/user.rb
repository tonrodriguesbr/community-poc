module Identity
  class User < ApplicationRecord
    has_secure_password

    has_many :sessions, dependent: :delete_all
    has_many :interests, dependent: :delete_all

    # Vazio é "Prefiro não dizer", e vira nil. Só a própria pessoa vê.
    enum :weekly_time, %w[ under_1h from_1h_to_3h over_3h ].index_by(&:itself), validate: { allow_nil: true }

    normalizes :name, with: ->(name) { name.strip }
    normalizes :email, with: ->(email) { email.strip.downcase }
    normalizes :headline, :current_work, with: ->(text) { text.strip.presence }

    validates :name, presence: true
    validates :email, presence: true
    validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, allow_blank: true
    # O has_secure_password já recusa senha vazia e com mais de 72 bytes, o limite do bcrypt.
    validates :password, length: { minimum: 8 }, unless: -> { password.nil? || password.empty? }
    validates :headline, length: { maximum: 60 }
    validates :current_work, length: { maximum: 140 }

    # Dois cadastros simultâneos passam juntos pela validação. O índice único recusa o segundo,
    # que recebe o mesmo erro no campo.
    def register
      save
    rescue ActiveRecord::RecordNotUnique
      errors.add(:email, :taken)
      false
    end

    # Troca a senha por uma provisória, que é devolvida, e encerra as sessões da conta.
    # Sem conta com esse e-mail, devolve nil.
    def self.reset_password(email)
      find_by(email:)&.reset_password
    end

    def reset_password
      SecureRandom.base58(16).tap do |temporary|
        transaction do
          update!(password: temporary)
          sessions.delete_all
        end
      end
    end

    # Os assuntos que a pessoa quer aprender ("learn") ou em que pode ajudar ("help"), na ordem da lista.
    def topics(kind)
      chosen = interests.select { it.kind == kind }.map(&:topic)
      Topic::ALL.select { it.key.in?(chosen) }
    end

    # Troca os interesses por estes, com as chaves dos assuntos. Com uma chave fora da lista, não grava
    # nada. A trava faz dois envios ao mesmo tempo passarem um depois do outro.
    def choose_topics(learn: [], help: [])
      if (learn + help - Topic::ALL.map(&:key)).any?
        errors.add(:interests, :inclusion)
        return false
      end

      chosen = learn.uniq.map { [ "learn", it ] } + help.uniq.map { [ "help", it ] }
      with_lock do
        kept, dropped = interests.partition { [ it.kind, it.topic ].in?(chosen) }
        interests.delete(dropped)
        (chosen - kept.map { [ it.kind, it.topic ] }).each { |kind, topic| interests.create!(kind:, topic:) }
      end
      true
    end

    def preferences = Preferences.new(learning_topics: topics("learn").map(&:key), weekly_time:)

    def profile = Profile.new(id:, name:, headline:, current_work:)
  end
end
