# Maria, Joseph and the program that holds their model, built from their sources and run under Alpine.
# compose.yaml picks one target of this file for each container; see README.md.

# --- the tools: a C compiler, OpenSSL, and Hesychia built from its sources
FROM alpine:3.25 AS hesychia
RUN apk add --no-cache gcc musl-dev openssl-dev
ARG HESYCHIA_REF=main
ADD https://github.com/The-Hesychia-language/Hesychia.git#${HESYCHIA_REF} /hesychia
RUN sh /hesychia/bootstrap/build.sh && mv /hesychia/bootstrap/hsy /usr/local/bin/hsy

# --- the programs; Maria's and Joseph's repositories are private: GitHub's token reaches the
# --- download as a build secret, GIT_AUTH_TOKEN, and is never written in an image
FROM hesychia AS maria-build
ARG MARIA_REF=main
ADD https://github.com/My-sidequests/Maria.git#${MARIA_REF} /maria
RUN cd /maria && hsy build

FROM hesychia AS joseph-build
ARG JOSEPH_REF=main
ADD https://github.com/My-sidequests/Joseph.git#${JOSEPH_REF} /joseph
RUN cd /joseph && hsy build

FROM hesychia AS ai-build
COPY ai /ai
RUN cd /ai && hsy build

# --- what runs: Alpine, one program, and a user without rights
FROM alpine:3.25 AS base
RUN adduser -D -u 1000 keeper && install -d -o keeper -m 700 /data

FROM base AS maria
COPY --from=maria-build /maria/target/release/maria /usr/local/bin/
USER keeper
ENV MARIA_HOME=/data MARIA_LISTEN=0.0.0.0
ENTRYPOINT ["maria", "--no-browser"]

FROM base AS joseph
RUN apk add --no-cache libssl3 ca-certificates
COPY --from=joseph-build /joseph/target/release/joseph /usr/local/bin/
USER keeper
ENV JOSEPH_HOME=/data JOSEPH_LISTEN=0.0.0.0
ENTRYPOINT ["joseph", "--no-browser"]

FROM base AS ai
RUN apk add --no-cache curl
COPY --from=ai-build /ai/target/release/ai /usr/local/bin/
COPY start-ai.sh /usr/local/bin/start-ai
USER keeper
ENTRYPOINT ["sh", "/usr/local/bin/start-ai"]
HEALTHCHECK --interval=5s --timeout=3s --start-period=10s CMD curl -fs http://127.0.0.1:4949/health

# --- the datasets: no program, only the folders, with their owner
FROM base AS data
RUN install -d -o keeper -m 700 /datasets/maria /datasets/joseph
USER keeper
CMD ["sleep", "infinity"]

FROM nginx:1-alpine AS nginx
COPY nginx.conf.template /etc/nginx/templates/default.conf.template
COPY opening.html /usr/share/nginx/html/
