FROM python:3.12-slim

WORKDIR /app

# Install uv (package manager) and git
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    curl \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

# Install uv
RUN curl -LsSf https://astral.sh/uv/install.sh | sh
ENV PATH="/root/.local/bin:${PATH}"

# Copy dependency files first for better layer caching
COPY pyproject.toml uv.lock ./

# Install dependencies with uv
RUN uv pip install --system -e ".[all]" || \
    (echo "Warning: uv install failed, trying pip as fallback" && \
     pip install -e ".[all]")

# Create hermes user with home directory
RUN useradd --create-home --shell /bin/bash hermes

# Create .hermes directory structure
RUN mkdir -p /home/hermes/.hermes && chown -R hermes:hermes /home/hermes

# Switch to hermes user
USER hermes

# Set working directory to hermes home
WORKDIR /home/hermes

# Default command - gateway mode for 24/7 service
CMD ["hermes", "gateway", "start"]
