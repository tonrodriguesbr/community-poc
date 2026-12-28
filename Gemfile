source "https://rubygems.org"

gem "rails", "~> 8.1.4", ">= 8.1.4.1"
gem "propshaft"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"

# has_secure_password
gem "bcrypt", "~> 3.1.7"

# Transforma em HTML o Markdown das conversas e das aulas de texto. Usada só em packs/platform.
gem "commonmarker", "~> 3.1"

# Faz o Rails carregar o código de packs/
gem "packs-rails"

gem "tzinfo-data", platforms: %i[ windows jruby ]
gem "bootsnap", require: false

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "bundler-audit", require: false
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false

  # Confere as dependências entre os packs
  gem "packwerk", require: false

  # Confere o uso de código privado de outro pack
  gem "packwerk-extensions", "~> 0.4.0", require: false
end

group :development do
  gem "web-console"
end
