FROM tobyxdd/hysteria:latest

LABEL maintainer="proxy-stack"
LABEL description="Hysteria2 - Fallback proxy (UDP 8443)"

COPY config.yaml /etc/hysteria/config.yaml

EXPOSE 8443/udp

HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD sh -c "tr '\\0' ' ' < /proc/1/cmdline | grep -q 'hysteria server'" || exit 1

CMD ["server", "--config", "/etc/hysteria/config.yaml"]
