# Dados de demonstração, com bin/rails db:seed. Cada módulo tem os seus, na ordem das
# dependências, e rodar de novo não duplica nada.
%w[ identity learning practice community ].each { |pack| load Rails.root.join("packs/#{pack}/db/seeds.rb") }
