module Identity
  # Um assunto que a pessoa quer aprender ou em que pode ajudar.
  class Interest < ApplicationRecord
    belongs_to :user

    enum :kind, %w[ learn help ].index_by(&:itself), validate: true

    validates :topic, inclusion: { in: Topic::ALL.map(&:key) }
  end
end
