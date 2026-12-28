module Learning
  # O que nasce de um formulário que pode chegar mais de uma vez, por clique duplo ou reenvio. O servidor põe
  # um código no formulário ao abri-lo, e o índice único do banco garante uma linha só por código.
  module SubmittedOnce
    extend ActiveSupport::Concern

    class_methods do
      # Uma linha em branco para abrir um formulário, já com o código dele.
      def for_form = new(submission_token: SecureRandom.uuid)

      # Entrega ao bloco a linha que este formulário já criou, ou uma nova, para ele preencher, e salva. Assim
      # fica o que foi enviado por último. Devolve a linha, com os erros, se não deu para salvar.
      def submit_once(token)
        attempts ||= 0
        # O que não é um código vira nil, e a linha nasce sem ele.
        token = type_for_attribute(:submission_token).cast(token)
        record = (lock.find_by(submission_token: token) if token) || new(submission_token: token)
        yield record
        transaction(requires_new: true) { record.save }
        record
      rescue ActiveRecord::RecordNotUnique
        # O outro envio gravou depois da busca acima. Na segunda vez, ela o encontra.
        (attempts += 1) == 1 ? retry : raise
      end
    end
  end
end
