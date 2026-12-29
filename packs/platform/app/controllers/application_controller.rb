# Base dos controllers de todos os módulos. Não exige login: isso criaria o ciclo
# platform -> identity. Cada módulo inclui Identity::Authentication na sua própria base.
class ApplicationController < ActionController::Base
  private
    # Para o que uma tela pede a outro módulo e pode faltar: uma falha tira só essa parte, com nil no lugar
    # dela. O log é a única pista: Rails.error.handle não escreve nada sem um assinante, e o app não tem nenhum.
    def isolated(call)
      yield
    rescue => error
      logger.error "#{call} failed: #{error.class}: #{error.message}"
      nil
    end
end
