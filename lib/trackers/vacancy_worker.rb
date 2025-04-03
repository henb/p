require 'json'

module Trackers
  class VacancyWorker
    QUEUE_FILE = 'vacancy_queue.json'

    def initialize
      @queue = load_queue
    end

    def load_queue
      if File.exist?(QUEUE_FILE)
        JSON.parse(File.read(QUEUE_FILE)) rescue []
      else
        []
      end
    end

    def save_queue
      File.write(QUEUE_FILE, @queue.to_json)
    end

    def add_to_queue(vacancy_id, resume_id)
      # Проверяем, есть ли уже такая вакансия в очереди
      return if @queue.any? { |item| item['vacancy_id'] == vacancy_id.to_s }

      @queue << {
        'vacancy_id' => vacancy_id.to_s,
        'resume_id' => resume_id.to_s,
        'added_at' => Time.now.to_i
      }

      save_queue
    end

    def get_queue
      @queue
    end

    def remove_from_queue(vacancy_id)
      @queue.reject! { |item| item['vacancy_id'] == vacancy_id.to_s }
      save_queue
    end

    def queue_empty?
      @queue.empty?
    end
  end
end