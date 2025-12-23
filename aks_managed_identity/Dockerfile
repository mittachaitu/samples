FROM alpine:latest

RUN apk --no-cache add python3 py3-pip
RUN pip3 install azure-identity azure-storage-blob --break-system-packages
COPY python /python

CMD ["python3", "/python"]