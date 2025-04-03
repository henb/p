require_relative 'lib/hh_api/client'

# Создаем клиент API
client = HHAPI::Client.new(code: "R4OKO6BP4ALR6GG1N1DKS5LBKHA6VS36H51ABHS5ECJIN79B91DBBAGESRH1STF0")
token = client.get_access_token

if token
  # client.update_resumes_if_needed(token)
  # # Проверяем и обрабатываем отклики
  client.read_and_process_negotiations(token)

  # Ищем и откликаемся на вакансии
  # client.research_vacancies(token,
  #   ["CTO", "Ruby", "Elixir", "Product Owner"],
  #   "41a77e40ff0b8137ed0039ed1f705156365076",
  #   3)

  # client.research_vacancies(token,
  #   ["CEO", "COO"],
  #   "37b000adff0e71455b0039ed1f554b7a353539",
  #   3)

  # client.research_vacancies(token,
  #   ["Engineer Manager", "IT Manager", "NodeJS", "Rust"],
  #   "41a77e40ff0b8137ed0039ed1f705156365076",
  #   3)
end
