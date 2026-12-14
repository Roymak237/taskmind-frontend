FROM ghcr.io/cirruslabs/flutter:stable AS build

ARG TASKMIND_API_URL=/
WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN flutter build web --release --dart-define=TASKMIND_API_URL=$TASKMIND_API_URL

FROM nginx:1.27-alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 80
