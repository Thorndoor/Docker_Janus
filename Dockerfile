FROM docker:cli

RUN apk add --no-cache bash curl

COPY update.sh /usr/local/bin/janus
RUN chmod +x /usr/local/bin/janus

LABEL org.opencontainers.image.title="Janus" \
      org.opencontainers.image.description="A simple, reliable Docker container auto-updater for Windows and Linux" \
      org.opencontainers.image.licenses="MIT"

CMD ["/usr/local/bin/janus"]
