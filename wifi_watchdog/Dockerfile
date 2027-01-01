FROM alpine:3.23

RUN apk add --no-cache \
    bash \
    jq \
    iputils \
    iproute2 \
    dbus \
    tzdata

COPY run.sh /run.sh

RUN chmod +x /run.sh

CMD ["/run.sh"]
