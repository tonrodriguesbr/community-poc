namespace :identity do
  desc "Troca a senha de uma conta por uma provisória e encerra as sessões dela (EMAIL=...)"
  task reset_password: :environment do
    temporary = Identity::User.reset_password(ENV["EMAIL"])
    abort "Nenhuma conta com o e-mail #{ENV["EMAIL"].inspect}. Nada mudou." unless temporary

    puts "Senha provisória, mostrada só agora: #{temporary}"
  end
end
