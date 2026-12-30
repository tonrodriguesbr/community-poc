module Practice
  # Os incidentes em que uma pessoa trabalhou em alguns dias, no fuso do app: cada um conta uma vez por dia
  # em que ela abriu uma pista, publicou uma evidência ou respondeu: o primeiro palpite ou o diagnóstico. A contagem e a lista saem das mesmas entradas.
  class ActivityLog
    Entry = Data.define(:kind, :incident_id, :date)

    # days é um intervalo de datas.
    def initialize(user_id:, days:)
      @user_id = user_id
      @period = days.first.in_time_zone...days.last.next_day.in_time_zone
    end

    # { Date => Integer }, só com os dias em que há algo.
    def counts = entries.map(&:date).tally

    # Na ordem em que a pessoa trabalhou neles, primeiro os investigados.
    def to_a
      titles = Incident.where(id: entries.map(&:incident_id)).pluck(:id, :title).to_h
      entries.map { Activity.new(kind: it.kind, incident_id: it.incident_id, title: titles[it.incident_id]) }
    end

    private
      # No dia do primeiro palpite ou do diagnóstico, as pistas fazem parte dele. Trocar o palpite não conta.
      def entries
        @entries ||= begin
          diagnosed = entries_of(:diagnosed_incident, investigations.where(diagnosed_at: @period).order(:diagnosed_at).pluck(:incident_id, :diagnosed_at))
          investigated = entries_of(:investigated_incident, (rows_of(ClueOpening) + rows_of(Evidence)).sort_by(&:last))

          investigated.reject { it.with(kind: :diagnosed_incident).in?(diagnosed) } + diagnosed
        end
      end

      def entries_of(kind, rows) = rows.map { |id, at| Entry.new(kind:, incident_id: id, date: at.to_date) }.uniq

      # De pistas abertas ou de evidências: o incidente e quando.
      def rows_of(model)
        model.joins(:investigation).merge(investigations).where(created_at: @period)
          .order(:created_at, :id).pluck("practice_investigations.incident_id", :created_at)
      end

      def investigations = Investigation.where(user_id: @user_id, incident: Incident.published)
  end
end
