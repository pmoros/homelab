# Build the workhub ops docs with Hugo, serve them with nginx.
FROM hugomods/hugo:0.165.0 AS build
ARG TS_HOST LAN_IP NOTES_PORT FILES_PORT S3_PORT DOCS_PORT
# Hugo reads HUGO_PARAMS_* into site params (lowercased): the docs print the
# real URLs of this deployment.
ENV HUGO_PARAMS_TSHOST=$TS_HOST HUGO_PARAMS_LANIP=$LAN_IP \
    HUGO_PARAMS_NOTESPORT=$NOTES_PORT HUGO_PARAMS_FILESPORT=$FILES_PORT \
    HUGO_PARAMS_S3PORT=$S3_PORT HUGO_PARAMS_DOCSPORT=$DOCS_PORT
WORKDIR /src
COPY . .
RUN hugo --minify --destination /out

FROM nginx:1.30.6-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /out /usr/share/nginx/html
