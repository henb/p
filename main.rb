require_relative 'lib/hh_api/client'

# Создаем клиент API
client = HHAPI::Client.new(code: ENV['APP_CODE'] || "THI23BGI55N2K9CVDB39ED87JG1IB4BCB4OHU11J9AADAMTUJ5A44SOL5J9FBVCC")

loop do
  begin
    token = client.get_access_token

    if token
      # client.update_resumes_if_needed(token)
      client.read_and_process_negotiations(token)

      # client.research_vacancies(token,
      #   ["CTO", "Ruby", "Elixir", "Product Owner"],
      #   "41a77e40ff0b8137ed0039ed1f705156365076",
      #   3)

      # client.research_vacancies(token,
      #   ["Engineer Manager", "IT Manager", "NodeJS", "Rust"],
      #   "41a77e40ff0b8137ed0039ed1f705156365076",
      #   3)

      # client.research_vacancies(token,
      #   ["CEO", "COO"],
      #   "37b000adff0e71455b0039ed1f554b7a353539",
      #   3)
    else
      puts "Error: Failed to get access token"
      exit(1)
    end
  rescue StandardError => e
    puts "Fatal error: #{e.message}"
    puts e.backtrace.join("\n")
    exit(1)
  end

  puts "Sleeping for 1 hour..."
  sleep 3600
end
