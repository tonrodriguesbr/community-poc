# As verificações do projeto, com bin/ci. O GitHub Actions roda este mesmo arquivo.

CI.run do
  step "Setup", "bin/setup --skip-server"

  step "Style: Ruby", "bin/rubocop"

  step "Security: Gem audit", "bin/bundler-audit"
  step "Security: Importmap vulnerability audit", "bin/importmap audit"
  step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"

  step "Modules: Autoload", "bin/rails zeitwerk:check"
  step "Modules: Undeclared dependencies", "bin/packwerk check"
  step "Modules: Cycles", "bin/packwerk validate"

  step "Tests: Packs", "bin/test-packs"
end
