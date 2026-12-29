module Identity
  class User < ApplicationRecord
    has_secure_password

    has_many :sessions, dependent: :delete_all
    has_many :interests, dependent: :delete_all

    # Só muda pelo console. Nenhuma tela, rota ou seed grava este campo.
    enum :role, %w[ member admin ].index_by(&:itself), default: "member", validate: true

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

    # Quantas pessoas a busca mostra.
    SEARCH_LIMIT = 10

    # Compara sem maiúsculas nem acentos: cada letra acentuada vira a letra mais a marca, e as marcas saem.
    MATCHES = <<~'SQL'
      strpos(regexp_replace(lower(normalize(name, NFD)), '[\u0300-\u036f]', '', 'g'),
             regexp_replace(lower(normalize(:term, NFD)), '[\u0300-\u036f]', '', 'g')) > 0
      OR email = :email
    SQL

    # Por parte do nome ou pelo e-mail inteiro. Parte de um e-mail não acha ninguém: diria de quem ele é.
    scope :search, ->(term) {
      term = term.to_s.delete("\0").squish
      if term.size < Identity::SHORTEST_SEARCH
        none
      else
        where(MATCHES, term:, email: term.downcase)
          .order(Arel.sql(%(name COLLATE "pt-BR-x-icu")), :id).limit(SEARCH_LIMIT)
      end
    }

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

    # Troca os interesses por estes, com as chaves dos assuntos. Com uma chave fora da lista, ou com
    # algo que nem é uma lista, não grava nada. A trava faz dois envios ao mesmo tempo passarem um depois do outro.
    def choose_topics(learn: [], help: [])
      unless [ learn, help ].all? { it.is_a?(Array) && (it - Topic::ALL.map(&:key)).empty? }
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

    # A primeira etapa sem resposta, para a página inicial lembrar. nil depois que a pessoa concluiu a última
    # ou dispensou o aviso, mesmo que ela apague as respostas.
    def pending_step
      return if new_record? || onboarding_closed_at

      Onboarding::STEPS.keys.find { !answered?(it) }
    end

    # Grava a última etapa e encerra o aviso. Com erro, não faz nenhum dos dois.
    def finish_onboarding(answers)
      update(**answers, onboarding_closed_at: onboarding_closed_at || Time.current)
    end

    def close_onboarding
      touch(:onboarding_closed_at) unless onboarding_closed_at
    end

    def preferences = Preferences.new(learning_topics: topics("learn").map(&:key), helping_topics: topics("help").map(&:key), weekly_time:, pending_step:)

    def profile = Profile.new(id:, name:, headline:, current_work:)

    private
      # Uma resposta basta: a etapa com só um dos campos preenchido conta.
      def answered?(step)
        case step
        when "apresentacao" then headline.present? || current_work.present?
        when "assuntos" then interests.any?
        when "tempo" then weekly_time.present?
        end
      end
  end
end
