ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

# Para os módulos que perguntam a Identity o que a pessoa contou, e não conhecem a conta dela.
module PreferencesTestHelper
  private
    # Dentro do bloco, a pessoa tem estas respostas, e as outras não responderam nada.
    def with_preferences(user_id, **answers)
      original = Identity.method(:preferences)
      nothing = Identity.preferences(nil)
      Identity.define_singleton_method(:preferences) { |id| id == user_id ? nothing.with(**answers) : nothing }
      yield
    ensure
      Identity.define_singleton_method(:preferences, original)
    end
end
