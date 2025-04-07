FROM --platform=linux/amd64 ruby:3.2-alpine as builder

WORKDIR /app

RUN apk add --no-cache build-base

COPY Gemfile* ./
RUN bundle install --without development test

FROM --platform=linux/amd64 ruby:3.2-alpine

WORKDIR /app

COPY --from=builder /usr/local/bundle /usr/local/bundle

RUN apk add --no-cache tzdata && \
    rm -rf /var/cache/apk/*

COPY . .

CMD ["ruby", "main.rb"]