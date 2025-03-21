require 'httparty'
require 'json'
require 'time' # Added to fix the NoMethodError
require 'yaml' # Added to handle YAML

EXCHANGE_RATES = {
  "RUB" => 0.011, # 1 RUB = 0.011 USD
  "RUR" => 0.011, # 1 RUB = 0.011 USD
  "EUR" => 1.1,
  "USD" => 1,
  "BYN" => 0.31,
  "KZT" => 0.0022,
  "UZS" => 0.000083,
  "KGS" => 0.011
}

BAD_TITLES = [
  "водитель",
  "грузчик",
  "официант",
  "укладчик",
  "упаковщик",
  "бариста",
  "косметологии",
  "Pre-Sales",
  "хозяйством",
  "строитель",
  "Junior",
  "Intern",
  "Стажер",
  "Финансовый",
  "Бухгалтер",
  "Маркетинг",
  "Sales",
  "наука",
  "эксплуатаци",
  "ремонт",
  "монтаж",
  "механик",
  "уборщик",
  "учитель",
  "консультант",
  "администратор",
  "климат",
  "машиностроение",
  "отделочные",
  "запчасти",
  "автосервис",
  "отгрузка",
  "пропаб",
  "завод",
  "металл",
  "летной",
  "пилот",
  "штурман",
  "электрик",
  "грущик",
  "продавец",
  "монтажник",
  "слесарь",
  "сварщик",
  "остекления",
  "насос",
  "энергетик",
  "наладчик",
  "юрист",
  "юридический",
  "охрана",
  "по закупкам",
  "по продажам",
  "по маркетингу",
  "по рекламе",
  "товаровед",
  "технолог",
  "на склад",
  "по сварке",
  "по ремонту",
  "сервис",
  "секретарь",
  "ресторан",
  "АГРО",
  "пищевое",
  "клининг",
  "гидравлик",
  "претензионного",
  "химик",
  "светотехник",
  "координатор",
  "вентиляция",
  "кондиционирование",
  "отопление",
  "промышленного оборудования",
  "грузоподъемному",
  "металлообработка",
  "биофармацевт",
  "на производство"
].map(&:downcase).sort


CLIENT_ID = 'GPUSRT7C6FL6CNJ4H2KTF5L5271QNBNP587I9JPNCPOIUR0MNVSP8585EKBK5SIE'
CLIENT_SECRET = 'NESEK1822V1G5QO8OBGA6N6H0T383SNPPO5KLGEDS89KSG259GIF14LBOA6ERF5B'
CODE = 'APPLT4M14H9U94ID79K2GS4JVMCPV8RPFQCRISTCUK3MJOLFKSFIRHL6G258JUVJ' # ouath
REDIRECT_URI = 'https://example.com/page'
BASE_URL = 'https://api.hh.ru/token'

def get_access_token
  response = HTTParty.post(BASE_URL, {
    body: {
      grant_type: 'authorization_code',
      client_id: CLIENT_ID,
      client_secret: CLIENT_SECRET,
      redirect_uri: REDIRECT_URI
    },
    headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
  })

  if response.success?
    token = JSON.parse(response.body)["access_token"]
    puts "Access Token: #{token}"
    token
  else
    puts "Error fetching access token: #{response.code} - #{response.message}"
    puts response.body
    nil
  end
end

def get_my_resumes(access_token)
  file_path = 'resumes.yaml'

  if File.exist?(file_path)
    resumes = YAML.safe_load(File.read(file_path), permitted_classes: [Symbol, Time], aliases: true) || []
    puts "Resumes loaded from #{file_path}"
  else
    response = HTTParty.get("https://api.hh.ru/resumes/mine", {
      headers: { 'Authorization' => "Bearer #{access_token}" }
    })

    if response.success?
      body = JSON.parse(response.body)
      resumes = body["items"].map do |item|
        {
          id: item["id"],
          name: item["title"],
          updated_at: Time.parse(item["updated"])
        }
      end
      File.write(file_path, resumes.to_yaml)
      puts "Resumes fetched from API and saved to #{file_path}"
    else
      puts "Error fetching resumes: #{response.code} - #{response.message}"
      puts response.body
      resumes = [] # Return empty array if fetching fails
    end
  end

  resumes # Return the resumes
end

def refresh_resume(access_token, resume_id)
  response = HTTParty.post("https://api.hh.ru/resumes/#{resume_id}/publish", {
    headers: { 'Authorization' => "Bearer #{access_token}" }
  })

  if response.success?
    puts "Резюме #{resume_id} успешно поднято!"
  else
    puts "Ошибка при поднятии резюме: #{response.code} - #{response.message}"
    puts response.body
  end
end

def search_vacancies(access_token, keyword)
  page = 0
  per_page = 20

  loop do
    response = HTTParty.get("https://api.hh.ru/vacancies", {
      query: {
        text: keyword,
        page: page,
        per_page: per_page,
        order_by: "relevance",
        only_with_vacancy_response: false,
        only_with_hidden_vacancies: false
      },
      headers: { 'Authorization' => "Bearer #{access_token}" }
    })

    raise "Error fetching vacancies: #{response.code} - #{response.message}" if !response.success?

    body = JSON.parse(response.body)
    data = body["items"].map do |item|
      {
        id: item["id"],
        name: item["name"],
        company: item.dig("employer", "name"),
        salary: item["salary"] ? "#{item["salary"]["from"]}-#{item["salary"]["to"]} #{item["salary"]["currency"]}" : "Не указана"
      }
    end

    yield data if block_given?

    break if page >= body["pages"].to_i - 1 # Выходим, если достигли последней страницы
    page += 1
  end
end


def convert_to_usd(amount, currency)
  return nil unless amount && EXCHANGE_RATES[currency]
  (amount * EXCHANGE_RATES[currency]).round
end

def filter_vacancies(vacancies)
  vacancies.select do |vacancy|
    next true unless vacancy[:salary]

    match = vacancy[:salary].match(/(\d+)(?:-(\d+))?.* (\w+)/)
    next true unless match

    min_salary = match[1].to_i
    max_salary = match[2] ? match[2].to_i : nil
    currency = match[3].sub("RUR", "RUB")

    min_usd = convert_to_usd(min_salary, currency)
    max_usd = convert_to_usd(max_salary, currency)

    norm_salary = if max_usd
      (max_usd >= 4500)
    elsif min_usd
      (min_usd >= 3000)
    else
      true
    end

    norm_name = !BAD_TITLES.any? { |title| vacancy[:name].downcase.include?(title) }

    # puts "tiles #{vacancy[:name]}: norm_name: #{norm_name} norm_salary: #{norm_salary}"
    norm_salary && norm_name
  end
end


def hide_vacancy(vacancy_id, access_token)
  response = HTTParty.put("https://api.hh.ru/vacancies/blacklisted/#{vacancy_id}", headers: { "Authorization" => "Bearer #{access_token}" })

  if response.success?
    puts "Вакансия #{vacancy_id} скрыта"
    true
  else
    puts "Ошибка скрытия вакансии: #{response.code} - #{response.message}"
    false
  end
end

def accept_vacancy(vacancy_id, resume_id, access_token)
  response = HTTParty.post("https://api.hh.ru/negotiations", {
    headers: { 'Authorization' => "Bearer #{access_token}" },
    body: {
      vacancy_id: vacancy_id,
      resume_id: resume_id,
      # message: "от 400 000 RUB"
    }
  })

  if response.success?
    puts "Вакансия #{vacancy_id} успешно откликнута"
    true
  else
    puts "Ошибка при отклике на вакансию #{vacancy_id}: #{response.code} - #{response.message}"
    false
  end
end

def research_vacancies(token, keywords, resume_id, sleep_time = 10)
  keywords.each do |keyword|
    search_vacancies(token, keyword) do |vacancies|
      filtered_vacancies = filter_vacancies(vacancies)
      bad_vacancies = vacancies - filtered_vacancies

      bad_vacancies.each do |vacancy|
        puts "#{keyword}: #{vacancy[:name]} #{vacancy[:salary]}"
        hide_vacancy(vacancy[:id], token)
        sleep sleep_time
      end

      filtered_vacancies.each do |vacancy|
        puts "#{vacancy[:name]} #{vacancy[:salary]}"
        accept_vacancy(vacancy[:id], resume_id, token)
        sleep sleep_time * 2
      end
    end
  end
end

# Добавьте функцию обновления токена через refresh_token
def refresh_access_token(refresh_token)
  response = HTTParty.post(BASE_URL, {
    body: {
      grant_type: 'refresh_token',
      refresh_token: refresh_token,
      client_id: CLIENT_ID,
      client_secret: CLIENT_SECRET
    },
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' }
  })

  if response.success?
    token_data = JSON.parse(response.body)
    puts "Token refreshed successfully"
    token_data
  else
    puts "Error refreshing token: #{response.code}"
    nil
  end
end

# Проверить сохраненный токен
def get_token
  if File.exist?('token.json')
    token_data = JSON.parse(File.read('token.json'))

    # Проверка истечения токена
    if Time.now.to_i > token_data['expires_at']
      new_token = refresh_access_token(token_data['refresh_token'])
      if new_token
        new_token['expires_at'] = Time.now.to_i + new_token['expires_in']
        File.write('token.json', new_token.to_json)
        return new_token['access_token']
      end
    else
      return token_data['access_token']
    end
  end

  # Получить новый токен, если обновление не удалось
  token = get_access_token
  if token
    File.write('token.json', {"access_token": token, "expires_at": Time.now.to_i + 86400}.to_json)
  end
  token
end

# Заменить вызов get_access_token на get_token
token = get_token
puts token
# resumes = get_my_resumes(token)

# resumes.each do |resume|
#   hours_limit = 3600 * 5
#   current_time = Time.now.utc

#   if resume[:updated_at] + hours_limit < current_time
#     refresh_resume(token, resume[:id])

#     puts "Резюме #{resume[:id]} успешно поднято!"
#   else
#     puts "Резюме #{resume[:id]} не нуждается в обновлении"
#   end
# end

resume_id = "41a77e40ff0b8137ed0039ed1f705156365076"
research_vacancies(token,
  ["CTO", "Ruby", "Elixir", "Product Owner", "Engineer Manager", "IT Manager", "NodeJS", "Rust"], \
  resume_id,
  2)

# resume_id = "bd94220bff0b5048480039ed1f6f7677613630"
# research_vacancies(token, ["CEO", "COO"], resume_id)

