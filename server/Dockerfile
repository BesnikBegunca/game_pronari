# Ndërtohet nga rrënja e repo-s: docker build -f server/Dockerfile .
FROM dart:stable AS build
WORKDIR /app
COPY engine ./engine
COPY server ./server
WORKDIR /app/server
RUN dart pub get
RUN dart compile exe bin/server.dart -o bin/server

FROM scratch
COPY --from=build /runtime/ /
COPY --from=build /app/server/bin/server /app/bin/server
EXPOSE 8080
CMD ["/app/bin/server"]
