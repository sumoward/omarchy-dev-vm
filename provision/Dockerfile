FROM alpine:3.21

RUN apk add --no-cache bash openssh-client rsync tar coreutils

WORKDIR /workspace
COPY config /workspace/config
COPY provision /workspace/provision
COPY projects /workspace/projects

RUN chmod +x /workspace/provision/entrypoint.sh \
    /workspace/provision/provision.sh \
    /workspace/provision/modules/*.sh

ENTRYPOINT ["/workspace/provision/entrypoint.sh"]
