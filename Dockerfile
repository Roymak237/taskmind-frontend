FROM ghcr.io/cirruslabs/flutter:stable AS build

ARG TASKMIND_API_URL=/
WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN flutter build web --release --base-href=/app/ --dart-define=TASKMIND_API_URL=$TASKMIND_API_URL

FROM nginx:1.27-alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY site/ /usr/share/nginx/html/
COPY --from=build /app/build/web /usr/share/nginx/html/app/
COPY assets/taskmind.png /usr/share/nginx/html/taskmind.png

EXPOSE 80
