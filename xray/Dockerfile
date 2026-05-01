FROM teddysun/xray:latest

LABEL maintainer="proxy-stack"
LABEL description="Xray Reality - Primary proxy (TCP 443)"

COPY config.json /etc/xray/config.json

EXPOSE 443/tcp

HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD xray run -test -config /etc/xray/config.json || exit 1

CMD ["xray", "run", "-config", "/etc/xray/config.json"]
