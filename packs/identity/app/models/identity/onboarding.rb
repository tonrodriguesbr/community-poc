module Identity
  # As etapas do primeiro acesso, na ordem em que aparecem. As mesmas servem para editar depois.
  module Onboarding
    # O endereço de cada etapa e a parte da tela que a mostra.
    STEPS = { "apresentacao" => "introduction", "assuntos" => "topics", "tempo" => "time" }

    def self.first_step = STEPS.keys.first

    # nil depois da última.
    def self.step_after(step) = STEPS.keys[STEPS.keys.index(step) + 1]
  end
end
