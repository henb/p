require 'httparty'
require 'json'
require 'time'
require 'yaml'
require_relative '../config/constants'
require_relative '../messages/response_messages'
require_relative '../trackers/vacancy_worker'

module HHAPI
  class Client
    def initialize(code: HHConfig::CODE)
      @worker = Trackers::VacancyWorker.new
      @code = code
    end

    def get_access_token
      token_file = 'token.json'

      # Проверяем существующий токен
      if File.exist?(token_file)
        token_data = JSON.parse(File.read(token_file))
        expires_at = token_data['expires_at'].to_i
        current_time = Time.now.to_i

        # Если токен все еще действителен
        if current_time < expires_at
          puts "Используем существующий Access Token"
          return token_data['access_token']
        end

        # Пробуем обновить токен с помощью refresh_token
        if token_data['refresh_token']
          puts "Обновляем токен доступа..."
          response = HTTParty.post(HHConfig::BASE_URL, {
            body: {
              grant_type: 'refresh_token',
              client_id: HHConfig::CLIENT_ID,
              client_secret: HHConfig::CLIENT_SECRET,
              refresh_token: token_data['refresh_token']
            },
            headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
          })

          if response.success?
            new_token_data = JSON.parse(response.body)
            new_token_data['expires_at'] = Time.now.to_i + new_token_data['expires_in']
            File.write(token_file, new_token_data.to_json)
            puts "Access Token обновлен"
            return new_token_data['access_token']
          else
            puts "Ошибка при обновлении токена: #{response.code} - #{response.message}"
          end
        end
      end

      # Если мы дошли до этой точки, нам нужен новый код авторизации
      if @code.nil? || @code.empty?
        puts "Код авторизации невалидный. Пожалуйста, получите новый код по URL:"
        puts generate_auth_url
        return nil
      end

      response = HTTParty.post(HHConfig::BASE_URL, {
        body: {
          grant_type: 'authorization_code',
          client_id: HHConfig::CLIENT_ID,
          client_secret: HHConfig::CLIENT_SECRET,
          code: @code,
          redirect_uri: HHConfig::REDIRECT_URI
        },
        headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
      })

      if response.success?
        token_data = JSON.parse(response.body)
        token_data['expires_at'] = Time.now.to_i + token_data['expires_in']
        File.write(token_file, token_data.to_json)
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

    def generate_auth_url
      "https://hh.ru/oauth/authorize?response_type=code&client_id=#{HHConfig::CLIENT_ID}&redirect_uri=#{HHConfig::REDIRECT_URI}"
    end

    def accept_vacancy(vacancy_id, resume_id, access_token)
      if File.exist?('negotiations_lock.json')
        lock_data = JSON.parse(File.read('negotiations_lock.json'))
        lock_until = Time.at(lock_data['lock_until'])

        if Time.now < lock_until
          hours_left = ((lock_until - Time.now) / 3600).round(1)
          puts "Пропускаем отклик на вакансию #{vacancy_id}: достигнут дневной лимит откликов (осталось #{hours_left} ч.)"
          return false
        else
          File.delete('negotiations_lock.json')
        end
      end

      begin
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
          return true
        else
          case response.code
          when 403, 400
            error_body = JSON.parse(response.body) rescue {}
            error_type = error_body['errors']&.first&.dig('value') || error_body['type'] || 'unknown'

            case error_type
            when 'message'
              puts "Требуется сообщение, отправляем повторно с текстом..."
              response = HTTParty.post("https://api.hh.ru/negotiations", {
                headers: {
                  'Authorization' => "Bearer #{access_token}",
                  'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36'
                },
                body: {
                  vacancy_id: vacancy_id,
                  resume_id: resume_id,
                  message: Messages::ResponseMessages.random
                }
              })

              if response.success?
                puts "Вакансия #{vacancy_id} успешно откликнута с сообщением"
                return true
              end
            when 'already_applied'
              puts "Уже был отклик на вакансию #{vacancy_id}"
              return true
            end
          end
        end

        false
      rescue => e
        puts "Исключение при отклике: #{e.message}"
        puts e.backtrace.join("\n")
        false
      end
    end

    def read_and_process_negotiations(access_token)
      puts "Проверка откликов на hh.ru..."

      denied_count = 0
      processed_count = 0
      total_count = 0
      important_count = 0
      unknown_count = 0
      per_page = 20

      unread_ids = []

      api_headers = {
        'Authorization' => "Bearer #{access_token}",
        'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36'
      }

      begin
        loop do
          puts "Получение страницы откликов..."

          response = HTTParty.get("https://api.hh.ru/negotiations", {
            query: {
              has_updates: true,
              state: "discard",
              per_page: per_page,
              order_by: "updated_at",
              order: "desc"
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
          total_items = body["found"] || items.size

          puts "Найдено #{total_items} откликов всего, страница"

          total_count += items.size

          items.each do |item|
            negotiation_id = item["id"]
            has_read = item["viewed_by_me"] || false

            next if has_read

            unread_ids << negotiation_id
            denied_count += 1
          end

          break if 1 >= (body["pages"] || 0) || items.empty?
          sleep 3
        end

        if unread_ids.any?
          puts "\nОтмечаем #{unread_ids.size} отказов как прочитанные..."

          success_count = 0
          failure_count = 0

          unread_ids.each do |id|
            puts "Отмечаем отклик ID: #{id} как прочитанный..."
            view_response = HTTParty.get("https://api.hh.ru/negotiations/#{id}/messages", {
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

              File.open('negotiations_errors.log', 'a') do |file|
                file.puts "#{Time.now} - Ошибка при обработке отклика ID: #{id}"
                file.puts "Код: #{view_response.code}"
                file.puts "Ответ: #{view_response.body}"
                file.puts "-" * 50
              end
            end

            sleep 1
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

    def research_vacancies(token, keywords, resume_id, sleep_time = 10)
      return unless token

      # Сначала обрабатываем очередь откликов
      if process_vacancy_queue(token)
        puts "Все отклики из очереди обработаны"
      else
        puts "Достигнут лимит откликов, останавливаем обработку очереди и поиск новых вакансий"
        return
      end

      if File.exist?('negotiations_lock.json')
        lock_data = JSON.parse(File.read('negotiations_lock.json'))
        lock_until = Time.at(lock_data['lock_until'])

        if Time.now < lock_until
          hours_left = ((lock_until - Time.now) / 3600).round(1)
          puts "Достигнут дневной лимит откликов. Откликаться на вакансии можно будет через #{hours_left} часов."
          puts "Продолжаем только скрытие плохих вакансий без откликов."
          apply_blocked = true
        else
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

          new_vacancies = vacancies.select { |v| v[:status] == :new }
          applied_vacancies = vacancies.select { |v| v[:status] == :applied }

          puts "Найдено #{vacancies.size} вакансий:"
          puts "  - Новых: #{new_vacancies.size}"
          puts "  - Уже откликнулись: #{applied_vacancies.size}"

          filtered_vacancies = filter_vacancies(new_vacancies)
          bad_vacancies = new_vacancies - filtered_vacancies

          puts "Из новых вакансий - плохих: #{bad_vacancies.size}, хороших: #{filtered_vacancies.size}"

          filtered_vacancies.each do |vacancy|
            next puts "Пропускаю вакансию с тестом: #{vacancy[:name]}" if vacancy[:has_test]

            if apply_blocked
              puts "Добавляю вакансию #{vacancy[:name]} в очередь отложенных откликов."
              @worker.add_to_queue(vacancy[:id], resume_id)
              next
            end

            if File.exist?('negotiations_lock.json')
              lock_data = JSON.parse(File.read('negotiations_lock.json'))
              lock_until = Time.at(lock_data['lock_until'])

              if Time.now < lock_until
                apply_blocked = true
                hours_left = ((lock_until - Time.now) / 3600).round(1)
                puts "Достигнут дневной лимит откликов. Откликаться на вакансии можно будет через #{hours_left} часов."
                puts "Добавляем оставшиеся вакансии в очередь для следующего запуска."

                # Добавляем текущую вакансию в очередь
                @worker.add_to_queue(vacancy[:id], resume_id)
                next
              else
                File.delete('negotiations_lock.json')
                # Create lock file until tomorrow
                lock_until = (Time.now + 12 * 3600).to_i
                File.write('negotiations_lock.json', JSON.generate({ lock_until: lock_until }))
              end
            end

            puts "Откликаюсь: #{vacancy[:name]} #{vacancy[:salary]}"
            result = accept_vacancy(vacancy[:id], resume_id, token)

            unless result
              if File.exist?('negotiations_lock.json')
                apply_blocked = true
                lock_data = JSON.parse(File.read('negotiations_lock.json'))
                lock_until = Time.at(lock_data['lock_until'])
                hours_left = ((lock_until - Time.now) / 3600).round(1)
                puts "Превышен дневной лимит откликов. Возобновление через #{hours_left} часов."
                puts "Добавляем оставшиеся вакансии в очередь для следующего запуска."

                # Добавляем текущую вакансию в очередь
                @worker.add_to_queue(vacancy[:id], resume_id)
                break
              else
                # Create lock file until tomorrow
                lock_until = (Time.now + 12 * 3600).to_i
                File.write('negotiations_lock.json', JSON.generate({ lock_until: lock_until }))
              end
            end

            sleep sleep_time * 2
          end

          bad_vacancies.each do |vacancy|
            puts "Скрываю: #{keyword}: #{vacancy[:name]} #{vacancy[:salary]}"
            hide_vacancy(vacancy[:id], token)
            sleep sleep_time
          end

          sleep sleep_time * 2
        end
      end
    end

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

    private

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
              order_by: "publication_time",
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
          vacancies = body["items"].map do |item|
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

          if vacancies.find {|vacancy| vacancy[:status] == :new }.nil?
            puts "Не найдено вакансий для '#{keyword}'"
            return
          end

          yield vacancies if block_given?

          break if page >= body["pages"].to_i - 1
          page += 1
        rescue => e
          puts "Exception in search_vacancies: #{e.message}"
          puts e.backtrace.join("\n")
          return
        end
      end
    end

    def convert_to_usd(amount, currency)
      return nil unless amount && HHConfig::EXCHANGE_RATES[currency]
      (amount * HHConfig::EXCHANGE_RATES[currency]).round
    end

    def filter_vacancies(vacancies)
      vacancies.select do |vacancy|
        norm_salary = if vacancy[:salary]
          match = vacancy[:salary].match(/(\d+)(?:-(\d+))?.* (\w+)/)
          if match
            min_salary = match[1].to_i
            max_salary = match[2] ? match[2].to_i : nil
            currency = match[3]

            min_usd = convert_to_usd(min_salary, currency)
            max_usd = convert_to_usd(max_salary, currency)

            if max_usd
              (max_usd >= 4500)
            elsif min_usd
              (min_usd >= 3000)
            else
              true
            end
          else
            true
          end
        else
          true
        end

        norm_name = !HHConfig::BAD_TITLES.any? { |title| vacancy[:name].downcase.include?(title) }

        norm_salary && norm_name
      end
    end

    def hide_vacancy(vacancy_id, access_token)
      response = HTTParty.put("https://api.hh.ru/vacancies/blacklisted/#{vacancy_id}",
        headers: {
          "Authorization" => "Bearer #{access_token}",
          'User-Agent' => 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36'
        }
      )

      if response.success?
        puts "Вакансия #{vacancy_id} скрыта"
        return true
      else
        puts "Ошибка скрытия вакансии: #{response.code} - #{response.message}"
        puts "Тело ответа: #{response.body}"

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

    # Новый метод для обработки очереди вакансий
    def process_vacancy_queue(token)
      queue = @worker.get_queue
      return true if queue.empty?

      puts "Обработка очереди отложенных откликов (#{queue.size} вакансий)..."

      if File.exist?('negotiations_lock.json')
        lock_data = JSON.parse(File.read('negotiations_lock.json'))
        lock_until = Time.at(lock_data['lock_until'])

        if Time.now < lock_until
          hours_left = ((lock_until - Time.now) / 3600).round(1)
          puts "Достигнут дневной лимит откликов. Отклики по очереди будут доступны через #{hours_left} часов."
          return false
        else
          File.delete('negotiations_lock.json')
        end
      end

      success_count = 0

      queue.each do |item|
        vacancy_id = item['vacancy_id']
        resume_id = item['resume_id']

        puts "Отклик на вакансию из очереди: #{vacancy_id}"
        result = accept_vacancy(vacancy_id, resume_id, token)

        if result
          @worker.remove_from_queue(vacancy_id)
          success_count += 1
        else
          if File.exist?('negotiations_lock.json')
            lock_data = JSON.parse(File.read('negotiations_lock.json'))
            lock_until = Time.at(lock_data['lock_until'])
            hours_left = ((lock_until - Time.now) / 3600).round(1)
            puts "Превышен дневной лимит откликов. Возобновление через #{hours_left} часов."
            return false
          else
            lock_until = (Time.now + 12 * 3600).to_i
            File.write('negotiations_lock.json', JSON.generate({ lock_until: lock_until }))
          end
        end

        sleep 5 # Пауза между откликами
      end

      puts "Обработка очереди завершена. Успешных откликов: #{success_count} из #{queue.size}."
      @worker.queue_empty?
    end

    def create_lock_file(hours = 12)
      lock_until = (Time.now + hours * 3600).to_i
      File.write('negotiations_lock.json', JSON.generate({ lock_until: lock_until }))
      lock_until
    end

    def check_lock_file
      return false unless File.exist?('negotiations_lock.json')

      lock_data = JSON.parse(File.read('negotiations_lock.json'))
      lock_until = Time.at(lock_data['lock_until'])

      if Time.now < lock_until
        hours_left = ((lock_until - Time.now) / 3600).round(1)
        return { locked: true, hours_left: hours_left, lock_until: lock_until }
      else
        File.delete('negotiations_lock.json')
        return { locked: false }
      end
    end
  end
end