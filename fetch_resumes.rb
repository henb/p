require 'httparty'
require 'json'
require 'time'
require 'yaml'
require 'set'

EXCHANGE_RATES = {
  "RUB" => 0.011, # 1 RUB = 0.011 USD
  "RUR" => 0.011, # 1 RUB = 0.011 USD
  "EUR" => 1.1,
  "USD" => 1,
  "BYN" => 0.31,
  "BYR" => 0.31,
  "KZT" => 0.0022,
  "UZS" => 0.000083,
  "KGS" => 0.011
}

BAD_TITLES = [
  "middle",
  "продаж",
  "технического контроля",
  "фабрики",
  "Государственный",
  "врач",
  "Оптометрист",
  "Стилист",
  "Офис-менеджер",
  "Переводчик",
  "Секретарь",
  "бухгалтер",
  "бутик",
  "call центра",
  "Архивариус",
  "дизайнер",
  "тестировщик",
  "тестир",
  "кадровый резерв",
  "по снабжению",
  "Marketing",
  "производств",
  "делопроизводитель",
  "запорно-регулирующая",
  "электронщик",
  "водитель",
  "грузчик",
  "официант",
  "укладчик",
  "упаковщик",
  "бариста",
  "косметологии",
  "pre-sales",
  "presales",
  "хозяйством",
  "строитель",
  "тендерный отдел",
  "Рекрутер",
  "по гарантии",
  "по изготовлению",
  "по эксплуатации",
  "Дежурный",
  "по СМК",
  "Content Manager",
  "Lead Generation",
  "Менеджер чатов",
  "Recruiter",
  "алюминиевых",
  "светопрозрачных",
  "на звонки",
  "Junior",
  "Младший",
  "Intern",
  "Стажер",
  "Финансовый",
  "Маркетинг",
  "sales",
  "наука",
  "эксплуатаци",
  "ремонт",
  "монтаж",
  "механосборочных",
  "запасным частям",
  "лаборант",
  "уборщик",
  "по выкупу",
  "арбитраж",
  "суд",
  "учитель",
  "консультант",
  "администратор",
  "климат",
  "машиностроение",
  "отделочные",
  "запчасти",
  "экономист",
  "автосервис",
  "начинающий",
  "Support Service",
  "телемаркетолог",
  "отгрузка",
  "пропаб",
  "завод",
  "SMM",
  "металл",
  "летной",
  "пилот",
  "штурман",
  "электрик",
  "грущик",
  "продавец",
  "монтажник",
  "по ремонту",
  "школ",
  "бармен",
  "Сервис",
  "слесарь",
  "сварщик",
  "остекления",
  "насос",
  "энергетик",
  "склад",
  "наладчик",
  "документооборот",
  "сопровождения",
  "SEO-специалист",
  "юрист",
  "founder",
  "partner",
  "партнер",
  "co-founder",
  "денег",
  "юридический",
  "Фельдшер",
  "Оператор",
  "оптика",
  "охрана",
  "на производств",
  "лаборотор",
  "установщик",
  "пищевой продукции",
  "по качеству",
  "Сметчик",
  "по приёмке",
  "call-центра",
  "по маркировке",
  "по упаковке",
  "по экспертизе",
  "по экологии",
  "услуг 1С",
  "по охране труда",
  "выездной мастер",
  "приемщик",
  "Риэлтор",
  "Логист",
  "отдела продаж",
  "Техник-заправщик",
  "кассир",
  "по закупкам",
  "цех",
  "материаловед",
  "гальванического",
  "Шоу-техник",
  "по продажам",
  "по маркетингу",
  "по рекламе",
  "товаровед",
  "совещания",
  "технолог",
  "на склад",
  "по сварке",
  "ремонт",
  "сервис",
  "секретарь",
  "ресторан",
  "АГРО",
  "пищево",
  "клининг",
  "стратегическим продажам",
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
  "биофармацевт",
  "на производство"
].map(&:downcase).sort

CLIENT_ID = 'GPUSRT7C6FL6CNJ4H2KTF5L5271QNBNP587I9JPNCPOIUR0MNVSP8585EKBK5SIE'
CLIENT_SECRET = 'NESEK1822V1G5QO8OBGA6N6H0T383SNPPO5KLGEDS89KSG259GIF14LBOA6ERF5B'
CODE = 'JBJ62I8BGQ00I6D09ROVAULC2BF78BHGLUFL0DM45UV8D13613056BDK6AS0C32N' # ouath
REDIRECT_URI = 'https://example.com/page'
BASE_URL = 'https://api.hh.ru/token'

def generate_auth_url
  "https://hh.ru/oauth/authorize?response_type=code&client_id=#{CLIENT_ID}&redirect_uri=#{REDIRECT_URI}"
end

def get_access_token
  # Проверяем наличие кода
  if CODE.nil? || CODE.empty? || CODE == 'APPLT4M14H9U94ID79K2GS4JVMCPV8RPFQCRISTCUK3MJOLFKSFIRHL6G258JUVJ'
    puts "Код авторизации невалидный. Пожалуйста, получите новый код по URL:"
    puts generate_auth_url
    return nil
  end

  response = HTTParty.post(BASE_URL, {
    body: {
      grant_type: 'authorization_code',
      client_id: CLIENT_ID,
      client_secret: CLIENT_SECRET,
      code: CODE,
      redirect_uri: REDIRECT_URI
    },
    headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
  })

  if response.success?
    token_data = JSON.parse(response.body)
    token_data['expires_at'] = Time.now.to_i + token_data['expires_in']
    File.write('token.json', token_data.to_json)
    puts "Access Token: #{token_data['access_token']}"
    token_data['access_token']
  else
    puts "Error fetching access token: #{response.code} - #{response.message}"
    puts response.body
    puts "Пожалуйста, получите новый код по URL:"
    puts generate_auth_url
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
  return [] unless access_token

  page = 0
  per_page = 20

  loop do
    begin
      response = HTTParty.get("https://api.hh.ru/vacancies", {
        query: {
          text: keyword,
          page: page,
          per_page: per_page,
          order_by: "relevance",
          only_with_vacancy_response: false,
          only_with_hidden_vacancies: false
        },
        headers: {
          'Authorization' => "Bearer #{access_token}",
          'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36'
        }
      })

      if !response.success?
        puts "Error fetching vacancies: #{response.code} - #{response.message}"
        puts "Response body: #{response.body}"
        return []
      end

      body = JSON.parse(response.body)
      data = body["items"].map do |item|
        status = if item["relations"]&.any?
          :applied
        else
          :new
        end

        {
          id: item["id"],
          name: item["name"],
          company: item.dig("employer", "name"),
          salary: item["salary"] ? "#{item["salary"]["from"]}-#{item["salary"]["to"]} #{item["salary"]["currency"]}" : "Не указана",
          status: status,
          has_test: item["has_test"] || false
        }
      end

      yield data if block_given?

      break if page >= body["pages"].to_i - 1 # Выходим, если достигли последней страницы
      page += 1
    rescue => e
      puts "Exception in search_vacancies: #{e.message}"
      puts e.backtrace.join("\n")
      return []
    end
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
    currency = match[3]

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

class VacancyTracker
  TRACKER_FILE = 'processed_vacancies.json'

  def initialize
    @processed = load_data
  end

  def load_data
    if File.exist?(TRACKER_FILE)
      JSON.parse(File.read(TRACKER_FILE)) rescue {"applied" => [], "hidden" => []}
    else
      {"applied" => [], "hidden" => []}
    end
  end

  def save_data
    File.write(TRACKER_FILE, @processed.to_json)
  end

  def applied?(vacancy_id)
    @processed["applied"].include?(vacancy_id.to_s)
  end

  def hidden?(vacancy_id)
    @processed["hidden"].include?(vacancy_id.to_s)
  end

  def processed?(vacancy_id)
    applied?(vacancy_id) || hidden?(vacancy_id)
  end

  def mark_applied(vacancy_id)
    @processed["applied"] << vacancy_id.to_s unless applied?(vacancy_id)
    save_data
  end

  def mark_hidden(vacancy_id)
    @processed["hidden"] << vacancy_id.to_s unless hidden?(vacancy_id)
    save_data
  end
end

# Создаем глобальный трекер
VACANCY_TRACKER = VacancyTracker.new

def hide_vacancy(vacancy_id, access_token)
  # Проверяем, не скрывали ли мы уже эту вакансию
  if VACANCY_TRACKER.hidden?(vacancy_id)
    puts "Вакансия #{vacancy_id} уже была скрыта ранее. Пропускаем."
    return true
  end

  # Если на вакансию уже был отклик, не будем её скрывать
  if VACANCY_TRACKER.applied?(vacancy_id)
    puts "На вакансию #{vacancy_id} уже был отклик. Пропускаем скрытие."
    return true
  end

  begin
    response = HTTParty.put("https://api.hh.ru/vacancies/blacklisted/#{vacancy_id}",
      headers: {
        "Authorization" => "Bearer #{access_token}",
        'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36'
      }
    )

    if response.success?
      puts "Вакансия #{vacancy_id} скрыта"
      VACANCY_TRACKER.mark_hidden(vacancy_id)
      return true
    else
      puts "Ошибка скрытия вакансии: #{response.code} - #{response.message}"
      puts "Тело ответа: #{response.body}"

      # Запись в лог-файл
      File.open('vacancy_errors.log', 'a') do |file|
        file.puts "#{Time.now} - Hide Vacancy: #{vacancy_id}, Code: #{response.code}"
        file.puts "Response: #{response.body}"
        file.puts "-" * 50
      end

      return false
    end
  rescue => e
    puts "Исключение при скрытии вакансии: #{e.message}"
    return false
  end
end

class ResponseMessages
  MESSAGES = [
    "Здравствуйте! Ваша компания интересна. Хотел бы присоединиться к команде. Ожидания по зарплате от 450 000 RUB.",
    "Добрый день! Интересуюсь вакансией в вашей компании. Рассматриваю зарплату от 450 000 RUB.",
    "Здравствуйте! Ваша компания - лидер в своей области. Готов обсудить сотрудничество. Ожидания по зарплате от 450 000 RUB.",
    "Добрый день! Хотел бы присоединиться к вашей команде профессионалов. Рассматриваю зарплату от 450 000 RUB.",
    "Здравствуйте! Интересуюсь вакансией. Ожидания по зарплате от 450 000 RUB.",
    "Добрый день! Готов обсудить взаимодействие с вашей компанией. Рассматриваю зарплату от 450 000 RUB.",
    "Здравствуйте! Ваша компания - отличное место для развития. Заинтересован в вакансии. Ожидания по зарплате от 450 000 RUB.",
    "Добрый день! Хотел бы присоединиться к вашей команде. Рассматриваю зарплату от 450 000 RUB.",
    "Здравствуйте! Ваша компания хорошо. Интересуюсь вакансией. Ожидания по зарплате от 450 000 RUB.",
    "Добрый день! Готов обсудить сотрудничество с вашей компанией. Рассматриваю зарплату от 450 000 RUB."
  ]

  def self.random
    MESSAGES.sample
  end
end

def accept_vacancy(vacancy_id, resume_id, access_token)
  if VACANCY_TRACKER.applied?(vacancy_id)
    puts "На вакансию #{vacancy_id} уже был отклик. Пропускаем."
    return true
  end

  if VACANCY_TRACKER.hidden?(vacancy_id)
    puts "Вакансия #{vacancy_id} была скрыта ранее. Пропускаем отклик."
    return true
  end

  if File.exist?('negotiations_lock.json')
    lock_data = JSON.parse(File.read('negotiations_lock.json'))
    lock_until = Time.at(lock_data['lock_until'])

    if Time.now < lock_until
      hours_left = ((lock_until - Time.now) / 3600).round(1)
      puts "Пропускаем отклик на вакансию #{vacancy_id}: достигнут дневной лимит откликов (осталось #{hours_left} ч.)"
      return false
    else
      # Срок блокировки истек, удаляем файл
      File.delete('negotiations_lock.json')
    end
  end

  begin
    # Сначала проверим детальную информацию о вакансии
    vacancy_info_response = HTTParty.get("https://api.hh.ru/vacancies/#{vacancy_id}", {
      headers: {
        'Authorization' => "Bearer #{access_token}",
        'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36'
      }
    })

    if vacancy_info_response.success?
      vacancy_info = JSON.parse(vacancy_info_response.body)
      has_test = vacancy_info['has_test'] || false

      if has_test
        puts "Вакансия #{vacancy_id} требует прохождения теста. Пропускаем..."

        # Запись в лог
        File.open('vacancy_tests.log', 'a') do |file|
          file.puts "#{Time.now} - Test required for vacancy: #{vacancy_id}, #{vacancy_info['name']}"
          file.puts "URL: #{vacancy_info['alternate_url']}"
          file.puts "-" * 50
        end

        return false
      end
    end

    # Если тест не требуется или не удалось проверить
    response = HTTParty.post("https://api.hh.ru/negotiations", {
      headers: {
        'Authorization' => "Bearer #{access_token}",
        'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36'
      },
      body: {
        vacancy_id: vacancy_id,
        resume_id: resume_id
      }
    })

    if response.success?
      puts "Вакансия #{vacancy_id} успешно откликнута"
      VACANCY_TRACKER.mark_applied(vacancy_id)
      return true
    else
      # Проверяем тип ошибки
      if response.body.include?('Daily negotiations limit')
        puts "Получена ошибка о превышении дневного лимита откликов!"

        # Создаем блокировку на 12 часов
        lock_until = Time.now + 12 * 3600 # 12 часов
        lock_data = {
          'lock_until' => lock_until.to_i,
          'reason' => 'Daily negotiations limit exceeded',
          'created_at' => Time.now.to_i
        }
        File.write('negotiations_lock.json', lock_data.to_json)

        puts "Установлена блокировка откликов до #{lock_until.strftime('%d.%m.%Y %H:%M')}"
        puts "Дальнейшие отклики на вакансии не будут выполняться в течение 12 часов."

        return false
      end

      # Проверяем статус ошибки
      case response.code
      when 403, 400
        error_body = JSON.parse(response.body) rescue {}
        error_type = error_body['errors']&.first&.dig('value') || error_body['type'] || 'unknown'

        case error_type
        when 'message'
          puts "Требуется сообщение, отправляем повторно с текстом..."
          # Повторная отправка с сообщением
          response = HTTParty.post("https://api.hh.ru/negotiations", {
            headers: {
              'Authorization' => "Bearer #{access_token}",
              'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36'
            },
            body: {
              vacancy_id: vacancy_id,
              resume_id: resume_id,
              message: ResponseMessages.random
            }
          })

          if response.success?
            puts "Вакансия #{vacancy_id} успешно откликнута с сообщением"
            VACANCY_TRACKER.mark_applied(vacancy_id)
            return true
          end
        when 'already_applied'
          puts "Уже был отклик на вакансию #{vacancy_id}"
          VACANCY_TRACKER.mark_applied(vacancy_id)
          return true
        when 'resume_not_found'
          puts "Резюме #{resume_id} не найдено"
        when 'limit_exceeded'
          puts "Превышен лимит откликов"

          # Создаем блокировку на 12 часов
          lock_until = Time.now + 12 * 3600 # 12 часов
          lock_data = {
            'lock_until' => lock_until.to_i,
            'reason' => 'Daily negotiations limit exceeded',
            'created_at' => Time.now.to_i
          }
          File.write('negotiations_lock.json', lock_data.to_json)

          puts "Установлена блокировка откликов до #{lock_until.strftime('%d.%m.%Y %H:%M')}"

        when 'test_required'
          puts "Требуется пройти тест для вакансии #{vacancy_id}"

          # Запись в лог тестовых вакансий для ручной обработки
          File.open('vacancy_tests.log', 'a') do |file|
            file.puts "#{Time.now} - Test required for vacancy: #{vacancy_id}"
            file.puts "Response: #{error_body}"
            file.puts "-" * 50
          end
        else
          puts "Доступ запрещен (403): #{error_body}"
        end
      else
        puts "Ошибка при отклике на вакансию #{vacancy_id}: #{response.code} - #{response.message}"
        puts "Тело ответа: #{response.body}"
      end

      # Запись в лог-файл для дальнейшего анализа
      File.open('vacancy_errors.log', 'a') do |file|
        file.puts "#{Time.now} - Vacancy: #{vacancy_id}, Resume: #{resume_id}, Code: #{response.code}"
        file.puts "Response: #{response.body}"
        file.puts "-" * 50
      end

      return false
    end
  rescue => e
    puts "Исключение при отклике: #{e.message}"
    puts e.backtrace.join("\n")
    return false
  end
end

def research_vacancies(token, keywords, resume_id, sleep_time = 10)
  return unless token

  # Проверяем блокировку откликов
  if File.exist?('negotiations_lock.json')
    lock_data = JSON.parse(File.read('negotiations_lock.json'))
    lock_until = Time.at(lock_data['lock_until'])

    if Time.now < lock_until
      # Блокировка активна, выводим время до разблокировки
      hours_left = ((lock_until - Time.now) / 3600).round(1)
      puts "Достигнут дневной лимит откликов. Откликаться на вакансии можно будет через #{hours_left} часов."
      puts "Продолжаем только скрытие плохих вакансий без откликов."

      # Устанавливаем флаг блокировки откликов
      apply_blocked = true
    else
      # Срок блокировки истек, удаляем файл
      File.delete('negotiations_lock.json')
      apply_blocked = false
    end
  else
    apply_blocked = false
  end

  keywords.each do |keyword|
    puts "Поиск вакансий по ключевому слову: #{keyword}"
    search_vacancies(token, keyword) do |vacancies|
      if vacancies.empty?
        puts "Не найдено вакансий для '#{keyword}'"
        next
      end

      # Обрабатываем вакансии в соответствии с их статусом из API
      new_vacancies = vacancies.select { |v| v[:status] == :new }
      applied_vacancies = vacancies.select { |v| v[:status] == :applied }
      hidden_vacancies = vacancies.select { |v| v[:status] == :hidden }

      # Логируем найденные вакансии
      puts "Найдено #{vacancies.size} вакансий:"
      puts "  - Новых: #{new_vacancies.size}"
      puts "  - Уже откликнулись: #{applied_vacancies.size}"
      puts "  - Скрытых: #{hidden_vacancies.size}"

      # Сохраняем информацию о вакансиях, на которые уже откликнулись
      applied_vacancies.each do |vacancy|
        VACANCY_TRACKER.mark_applied(vacancy[:id])
        puts "Обновлен статус вакансии #{vacancy[:id]}: уже откликнулись"
      end

      # Сохраняем информацию о скрытых вакансиях
      hidden_vacancies.each do |vacancy|
        VACANCY_TRACKER.mark_hidden(vacancy[:id])
        puts "Обновлен статус вакансии #{vacancy[:id]}: скрыта"
      end

      # Фильтруем только новые вакансии
      filtered_vacancies = filter_vacancies(new_vacancies)
      bad_vacancies = new_vacancies - filtered_vacancies

      puts "Из новых вакансий - плохих: #{bad_vacancies.size}, хороших: #{filtered_vacancies.size}"

      bad_vacancies.each do |vacancy|
        puts "Скрываю: #{keyword}: #{vacancy[:name]} #{vacancy[:salary]}"
        hide_vacancy(vacancy[:id], token)
        sleep sleep_time
      end

      filtered_vacancies.each do |vacancy|
        # Пропускаем вакансии с тестами
        if vacancy[:has_test]
          puts "Пропускаю вакансию с тестом: #{vacancy[:name]}"
          File.open('vacancy_tests.log', 'a') do |file|
            file.puts "#{Time.now} - Test required for vacancy: #{vacancy[:id]}, #{vacancy[:name]}"
            file.puts "-" * 50
          end
          next
        end

        # Если действует блокировка откликов, пропускаем
        if apply_blocked
          puts "Откликнуться на вакансию #{vacancy[:name]} невозможно: достигнут дневной лимит откликов."
          next
        end

        # Проверяем блокировку откликов еще раз (на случай, если она была установлена в процессе)
        if File.exist?('negotiations_lock.json')
          lock_data = JSON.parse(File.read('negotiations_lock.json'))
          lock_until = Time.at(lock_data['lock_until'])

          if Time.now < lock_until
            apply_blocked = true
            hours_left = ((lock_until - Time.now) / 3600).round(1)
            puts "Достигнут дневной лимит откликов. Откликаться на вакансии можно будет через #{hours_left} часов."
            puts "Прекращаем отклики, но продолжаем скрытие плохих вакансий."
            break # Выходим из цикла обработки вакансий
          else
            File.delete('negotiations_lock.json')
          end
        end

        puts "Откликаюсь: #{vacancy[:name]} #{vacancy[:salary]}"
        result = accept_vacancy(vacancy[:id], resume_id, token)

        # Проверяем, не получили ли мы ошибку о превышении лимита
        unless result
          # Проверяем появление файла блокировки
          if File.exist?('negotiations_lock.json')
            apply_blocked = true
            lock_data = JSON.parse(File.read('negotiations_lock.json'))
            lock_until = Time.at(lock_data['lock_until'])
            hours_left = ((lock_until - Time.now) / 3600).round(1)
            puts "Превышен дневной лимит откликов. Возобновление через #{hours_left} часов."
            puts "Прекращаем отклики, но продолжаем скрытие плохих вакансий."
            break # Выходим из цикла обработки хороших вакансий
          end
        end

        sleep sleep_time * 2
      end

      sleep sleep_time * 2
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
  begin
    if File.exist?('token.json')
      token_data = JSON.parse(File.read('token.json'))

      # Проверка истечения токена
      if token_data['expires_at'] && Time.now.to_i > token_data['expires_at']
        puts "Токен истек, пробуем обновить"
        if token_data['refresh_token']
          new_token = refresh_access_token(token_data['refresh_token'])
          if new_token
            new_token['expires_at'] = Time.now.to_i + new_token['expires_in']
            File.write('token.json', new_token.to_json)
            return new_token['access_token']
          end
        else
          puts "Отсутствует refresh_token"
        end
      else
        puts "Используем существующий токен"
        return token_data['access_token']
      end
    end

    # Получить новый токен, если обновление не удалось
    token = get_access_token
    return token
  rescue => e
    puts "Error in get_token: #{e.message}"
    puts e.backtrace.join("\n")
    nil
  end
end

# Функция чтения и обработки откликов
def read_and_process_negotiations(access_token)
  puts "Проверка откликов на hh.ru..."

  denied_count = 0
  processed_count = 0
  total_count = 0
  important_count = 0
  unknown_count = 0
  per_page = 20

  unread_ids = []

  # Корректные заголовки для API
  api_headers = {
    'Authorization' => "Bearer #{access_token}",
    'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36'
  }

  begin
    loop do
      # Выводим информацию о текущей странице
      puts "Получение страницы откликов..."

      response = HTTParty.get("https://api.hh.ru/negotiations", {
        query: {
          has_updates: true,
          state: "discard",
          per_page: per_page,
          order_by: "updated_at", # Сортировка по дате обновления
          order: "desc" # Сначала новые
        },
        headers: api_headers
      })

      if !response.success?
        puts "Ошибка при получении откликов: #{response.code} - #{response.message}"
        puts "Тело ответа: #{response.body}"
        return false
      end

      body = JSON.parse(response.body)
      items = body["items"] || []
      pages_total = body["pages"] || 1
      total_items = body["found"] || items.size

      puts "Найдено #{total_items} откликов всего, страница"

      total_count += items.size

      items.each do |item|
        negotiation_id = item["id"]
        vacancy_name = item.dig("vacancy", "name") || "Неизвестная вакансия"
        vacancy_id = item.dig("vacancy", "id")
        company_name = item.dig("vacancy", "employer", "name") || "Неизвестная компания"
        state = item["state"]["id"]
        has_read = item["viewed_by_me"] || false

        next if has_read

        # Получаем сообщения для анализа причины отказа
        messages = []
        employer_messages = []

        puts "\nПолучение сообщений для отклика #{negotiation_id}..."
        messages_response = HTTParty.get("https://api.hh.ru/negotiations/#{negotiation_id}/messages", {
          headers: api_headers
        })

        if messages_response.success?
          messages_data = JSON.parse(messages_response.body)
          messages = messages_data["items"] || []
          puts "Получено #{messages.size} сообщений"

          employer_messages = messages.select { |msg| msg["author"]["participant_type"] == "employer" }
          puts "Из них от работодателя: #{employer_messages.size}"
        else
          puts "Ошибка при получении сообщений: #{messages_response.code}"
          puts "Тело ответа: #{messages_response.body}"
        end

        unread_ids << negotiation_id
        denied_count += 1
      end


      break if 1 >= (body["pages"] || 0) || items.empty?
      sleep 3  # Пауза между запросами, чтобы не перегружать API
    end

    if unread_ids.any?
      puts "\nОтмечаем #{unread_ids.size} отказов как прочитанные..."

      success_count = 0
      failure_count = 0

      unread_ids.each do |id|
        puts "Отмечаем отклик ID: #{id} как прочитанный..."

        view_response = HTTParty.post("https://api.hh.ru/negotiations/#{id}/view", {
          headers: api_headers
        })

        if view_response.success? || view_response.code == 204
          success_count += 1
          processed_count += 1
          puts "  ✓ Отмечен отклик ID: #{id}"
        else
          failure_count += 1
          puts "  ✕ Ошибка для ID #{id}: #{view_response.code}"
          puts "  Тело ответа: #{view_response.body}"

          # Записываем ошибки в лог
          File.open('negotiations_errors.log', 'a') do |file|
            file.puts "#{Time.now} - Ошибка при обработке отклика ID: #{id}"
            file.puts "Код: #{view_response.code}"
            file.puts "Ответ: #{view_response.body}"
            file.puts "-" * 50
          end
        end

        sleep 1 # Пауза между запросами чтобы не перегружать API
      end

      puts "Маркировка откликов завершена: успешно #{success_count} из #{unread_ids.size}, ошибок #{failure_count}"
    end

    puts "\nОбработка всех откликов завершена:"
    puts "  Всего просмотрено откликов: #{total_count}"
    puts "  Найдено непрочитанных отказов: #{denied_count}"
    puts "  Успешно помечено прочитанными: #{processed_count}"
    puts "  Важных откликов требующих внимания: #{important_count}"
    puts "  Откликов с неизвестным статусом: #{unknown_count}"
    return true

  rescue => e
    puts "Исключение при обработке откликов: #{e.message}"
    puts e.backtrace.join("\n")

    return false
  end
end

# Функция обновления резюме при необходимости
def update_resumes_if_needed(token)
  resumes = get_my_resumes(token)
  hours_limit = 3600 * 5  # 5 часов
  current_time = Time.now.utc

  puts "Проверка необходимости обновления резюме..."

  resumes.each do |resume|
    if resume[:updated_at] + hours_limit < current_time
      puts "Поднимаю резюме #{resume[:name]} (#{resume[:id]})"
      refresh_resume(token, resume[:id])
      puts "Резюме #{resume[:id]} успешно поднято!"
      sleep 10
    else
      time_left = (resume[:updated_at] + hours_limit - current_time) / 3600.0
      puts "Резюме #{resume[:name]} (#{resume[:id]}) не нуждается в обновлении (осталось #{time_left.round(1)} ч.)"
    end
  end
end

def process_all(token)
  # update_resumes_if_needed(token); sleep 10

  # # Затем проверяем и обрабатываем отклики
  # read_and_process_negotiations(token); sleep 10

  # Затем ищем и откликаемся на вакансии
  research_vacancies(token,
    ["CTO", "Ruby", "Elixir", "Product Owner"],
    "41a77e40ff0b8137ed0039ed1f705156365076",
    3); sleep 30

  research_vacancies(token,
    ["CEO", "COO"],
    "37b000adff0e71455b0039ed1f554b7a353539",
    3); sleep 30

  research_vacancies(token,
    ["Engineer Manager", "IT Manager", "NodeJS", "Rust"],
    "41a77e40ff0b8137ed0039ed1f705156365076",
    3); sleep 30
end

# Заменить вызов get_access_token на get_token
token = get_token

unless token
  puts "Не удалось получить токен. Пожалуйста, получите новый код авторизации по URL:"
  puts generate_auth_url
  exit 1
end

puts "Токен получен: #{token[0..10]}..."

# Запускаем полный процесс обработки
process_all(token)
