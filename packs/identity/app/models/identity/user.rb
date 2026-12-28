module Identity
  class User < ApplicationRecord
    has_secure_password

    has_many :sessions, dependent: :delete_all

    normalizes :name, with: ->(name) { name.strip }
    normalizes :email, with: ->(email) { email.strip.downcase }

    validates :name, presence: true
    validates :email, presence: true
    validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, allow_blank: true
    # O has_secure_password já recusa senha vazia e com mais de 72 bytes, o limite do bcrypt.
    validates :password, length: { minimum: 8 }, unless: -> { password.nil? || password.empty? }

    # Dois cadastros simultâneos passam juntos pela validação. O índice único recusa o segundo,
    # que recebe o mesmo erro no campo.
    def register
      save
    rescue ActiveRecord::RecordNotUnique
      errors.add(:email, :taken)
      false
    end

    def profile = Profile.new(id:, name:)
  end
end
