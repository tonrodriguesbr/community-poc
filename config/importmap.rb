# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# O nome do pack entra no identificador do Stimulus: learning--player.
pin_all_from "packs/identity/app/javascript", under: "controllers/identity", to: ""
pin_all_from "packs/learning/app/javascript", under: "controllers/learning", to: ""
pin_all_from "packs/practice/app/javascript", under: "controllers/practice", to: ""
pin_all_from "packs/community/app/javascript", under: "controllers/community", to: ""
