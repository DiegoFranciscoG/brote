# Tres pasos: Julia arma los datos, Node arma la página y nginx las sirve.
FROM julia:1.13.5-trixie AS motor
RUN apt-get update -qq \
  && apt-get install -y -qq --no-install-recommends ca-certificates curl poppler-utils \
  && rm -rf /var/lib/apt/lists/*
ENV JULIA_DEPOT_PATH=/opt/depot JULIA_NUM_THREADS=auto
WORKDIR /brote
COPY engine engine
RUN julia --project=engine -e 'using Pkg; Pkg.instantiate(); Pkg.precompile()' && chmod -R a+rX /opt/depot
ENTRYPOINT ["julia", "--project=engine", "engine/bin/brote.jl"]
CMD ["ayuda"]

FROM motor AS datos
COPY data data
RUN julia --project=engine engine/bin/brote.jl publicar /publicado

FROM node:26.15.1-alpine3.25 AS pagina
WORKDIR /web
COPY web/package.json web/package-lock.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund
COPY web .
COPY --from=datos /publicado public/datos
RUN npm run build

FROM nginxinc/nginx-unprivileged:1.31.7-alpine3.24
USER root
RUN apk upgrade --no-cache
USER 101
COPY deploy/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=pagina /web/dist /usr/share/nginx/html
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=5 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/datos/brote.json"]
