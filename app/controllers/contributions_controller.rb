# O que a pessoa fez em um dia do mapa da página inicial. Só mostra as da própria sessão: nenhum endereço
# diz de quem são.
class ContributionsController < ApplicationController
  include Identity::Authentication

  def show
    no_store

    date = requested_date
    asked = { user_id: current_user_id, day: date }
    lists = [
      isolated("Learning.activities") { Learning.activities(**asked) },
      isolated("Community.activities") { Community.activities(**asked) },
      isolated("Practice.activities") { Practice.activities(**asked) }
    ]
    @complete = lists.none?(&:nil?)
    @contributions = lists.compact.flatten.group_by(&:kind)
    @day = HeatMap::Day.new(date:, count: lists.compact.sum(&:size))

    render "weeks/day"
  end

  private
    # Um dia que não existe, ou que ainda não chegou, é uma página que não existe.
    def requested_date
      Date.iso8601(params[:date]).tap { raise ActiveRecord::RecordNotFound if it.future? }
    rescue Date::Error
      raise ActiveRecord::RecordNotFound
    end
end
