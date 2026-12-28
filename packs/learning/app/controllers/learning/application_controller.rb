module Learning
  class ApplicationController < ::ApplicationController
    include Identity::Authentication
  end
end
