FROM python:3.15-slim@sha256:b70a7fb3e60ceaf202ec9643be7d05cfddd334840ec58c54cda64242d743e41d

# Pinned, so every build installs with the same uv.
COPY --from=ghcr.io/astral-sh/uv:0.12.21@sha256:a7aed3216253ee804de3e2d8afa5073baa1a177335345d43845cd4165e43b711 /uv /uvx /bin/

WORKDIR /app

# Install the locked dependencies into /app/.venv.
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev

COPY main.py chat.html ./

# AgentCore Runtime calls the container on port 8080.
EXPOSE 8080

# Run the agent as a user without root privileges.
RUN useradd --uid 1000 --no-create-home app
USER app

CMD ["/app/.venv/bin/python", "main.py"]
