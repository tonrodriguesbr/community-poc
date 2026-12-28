module Identity
  class User < ApplicationRecord
    has_secure_password

    has_many :sessions, dependent: :delete_all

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

    def profile = Profile.new(id:, name:, headline:, current_work:)
  end
end
