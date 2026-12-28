# Base dos controllers de todos os módulos. Não exige login: isso criaria o ciclo
# platform -> identity. Cada módulo inclui Identity::Authentication na sua própria base.
class ApplicationController < ActionController::Base
end
