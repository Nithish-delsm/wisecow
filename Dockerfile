# Base operating system
FROM ubuntu:24.04
# Install quotes, cow and network tool, then clean up
RUN apt-get update && apt-get install -y --no-install-recommends fortune-mod fortunes-min cowsay netcat-openbsd && rm -rf /var/lib/apt/lists/*
# Where fortune and cowsay are installed
ENV PATH="${PATH}:/usr/games"
# Create a normal (non-admin) user and app folder
RUN useradd -u 10001 wisecow && mkdir /app && chown wisecow /app
WORKDIR /app
COPY wisecow.sh .
USER wisecow
EXPOSE 4499
CMD ["bash", "wisecow.sh"]
