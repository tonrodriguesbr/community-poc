module Community
  class Answer < ApplicationRecord
    include Written

    belongs_to :question
  end
end
