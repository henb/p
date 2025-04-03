module Trackers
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
end