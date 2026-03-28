#!/bin/bash
# =============================================================================
# Local Setup Script for hermes-agent
# =============================================================================
#
# This script sets up the hermes-agent for local Docker development.
# For VPS deployment, see the GitHub Actions workflow instead.
#
# Usage: ./scripts/setup-local.sh
# =============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "🚀 Setting up hermes-agent for local development..."
echo ""

# Check Docker is installed
if ! command -v docker &> /dev/null; then
    echo -e "${RED}❌ Docker is not installed${NC}"
    echo "Please install Docker: https://docs.docker.com/get-docker/"
    exit 1
fi

# Check Docker Compose is available
if ! docker compose version &> /dev/null && ! docker-compose --version &> /dev/null; then
    echo -e "${RED}❌ Docker Compose is not installed${NC}"
    echo "Please install Docker Compose: https://docs.docker.com/compose/install/"
    exit 1
fi

# Determine docker compose command
if docker compose version &> /dev/null; then
    COMPOSE_CMD="docker compose"
else
    COMPOSE_CMD="docker-compose"
fi

echo -e "${GREEN}✓ Docker and Docker Compose are installed${NC}"

# Create data directory if it doesn't exist
if [ ! -d "data" ]; then
    echo "📁 Creating data directory..."
    mkdir -p data
fi

# Check if .env file exists
if [ ! -f ".env" ]; then
    echo -e "${YELLOW}⚠️  .env file not found${NC}"
    echo ""
    echo "Creating .env from .env.example..."
    echo ""

    if [ ! -f ".env.example" ]; then
        echo -e "${RED}❌ .env.example not found${NC}"
        echo "Please ensure you're running this from the repository root."
        exit 1
    fi

    cp .env.example .env
    echo -e "${YELLOW}⚠️  IMPORTANT: Please edit .env and add your API keys before starting the agent${NC}"
    echo ""
    echo "Required for local development:"
    echo "  - OPENROUTER_API_KEY (get at https://openrouter.ai/keys)"
    echo "  - ANTHROPIC_API_KEY (optional, get at https://console.anthropic.com/settings/keys)"
    echo ""
    echo -e "${YELLOW}Edit .env now, then run this script again.${NC}"
    exit 0
else
    echo -e "${GREEN}✓ .env file exists${NC}"

    # Check if API keys are set (basic check)
    if grep -q "your_server_ip_here\|sk-or-v1-...\|sk-ant-api03-..." .env 2>/dev/null; then
        echo -e "${YELLOW}⚠️  WARNING: .env appears to contain placeholder values${NC}"
        echo "Please edit .env and replace the placeholder API keys with your actual keys."
        exit 1
    fi
fi

echo ""
echo -e "${GREEN}✓ Setup complete!${NC}"
echo ""
echo "To start the agent locally:"
echo ""
echo "  $COMPOSE_CMD up -d"
echo ""
echo "Or with explicit local profile:"
echo ""
echo "  $COMPOSE_CMD --profile local up -d"
echo ""
echo "To view logs:"
echo ""
echo "  docker logs -f hermes-agent"
echo ""
echo "To run health check:"
echo ""
echo "  docker exec hermes-agent hermes doctor"
echo ""
echo "To stop the agent:"
echo ""
echo "  $COMPOSE_CMD down"
echo ""
