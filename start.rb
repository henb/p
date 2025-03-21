require 'thread'

# Create queues for even and odd numbers
bad_vacancies = Queue.new
normal_vacancies = Queue.new

# Create workers
bad_vacancies_worker = Thread.new do
  loop do
    vacancy = bad_vacancies.pop
    puts "BAD worker: #{vacancy}"
  end
end

normal_vacancies_worker = Thread.new do
  loop do
    vacancy = normal_vacancies.pop
    puts "Odd worker processing: #{vacancy}"
  end
end

# Main loop
loop do
  number = rand(1..100)

  if number.even?
    bad_vacancies << number
  else
    normal_vacancies << number
  end

  sleep 1
end
