#!/usr/bin/env bash

# Exit immediately if a command exits with a non-zero status,
# treat unset variables as an error, and ensure pipelines fail if any command fails.
set -euo pipefail

# ----------------------------------------------------------------------------
# run-grafana.sh
# Cleans Docker containers/images, (re)creates volume, builds the image from
# this repo, and runs Grafana using AWS credentials extracted from ~/.aws.
#
# Usage:
#   ./run-grafana.sh [PROFILE]
# Example:
#   ./run-grafana.sh default
# If PROFILE is omitted, "default" is used.
# ----------------------------------------------------------------------------

# Read the first CLI argument as the AWS profile; default to "default" if not provided.
PROFILE="${1:-default}"

# Inform the user which profile is being used.
echo "Using AWS profile: ${PROFILE}"

# Ensure that the AWS CLI is installed since we use it to read credentials.
if ! command -v aws >/dev/null 2>&1; then
  echo "Error: AWS CLI not found. Install AWS CLI v2 and configure ~/.aws/credentials." >&2
  exit 1
fi

# Extract AWS credentials and optional region from the local ~/.aws files for the selected profile.
# These values are consumed by Grafana via environment variables.
AWS_ACCESS_KEY_ID="$(aws configure get aws_access_key_id --profile "${PROFILE}")"
AWS_SECRET_ACCESS_KEY="$(aws configure get aws_secret_access_key --profile "${PROFILE}")"
AWS_SESSION_TOKEN="$(aws configure get aws_session_token --profile "${PROFILE}" || true)"
AWS_REGION="$(aws configure get region --profile "${PROFILE}" || true)"

# Validate that we have at least access key and secret; otherwise abort with a helpful message.
if [[ -z "${AWS_ACCESS_KEY_ID}" || -z "${AWS_SECRET_ACCESS_KEY}" ]]; then
  echo "Error: Missing credentials for profile '${PROFILE}'." >&2
  echo "Run 'aws configure --profile ${PROFILE}' or 'aws sso login --profile ${PROFILE}' as appropriate." >&2
  exit 1
fi

# Do not print secrets; just indicate that credentials were loaded.
echo "AWS credentials loaded from ~/.aws for profile '${PROFILE}'."

# Clear Most comprehensive (includes volumes and networks):
docker rm -f $(docker ps -aq) 2>/dev/null; docker rmi -f $(docker images -q) 2>/dev/null; docker volume prune -f; docker network prune -f; docker ps -a; docker image ls; docker volume ls


# Stop and remove ALL running/stopped containers to start fresh.
# Some environments (e.g., Docker Desktop Kubernetes) may auto-recreate system
# containers; we force-stop and remove to minimize conflicts.
RUNNING_CONTAINERS="$(docker ps -q || true)"
if [[ -n "${RUNNING_CONTAINERS}" ]]; then
  # Force stop (kill) any running containers.
  docker kill ${RUNNING_CONTAINERS} || true
fi

ALL_CONTAINERS="$(docker ps -aq || true)"
if [[ -n "${ALL_CONTAINERS}" ]]; then
  # Force remove containers (removes stopped and running if any still linger).
  docker rm -f ${ALL_CONTAINERS} || true
else
  # Inform the user when there are no containers to clean.
  echo "No containers to stop/remove."
fi

# Small delay to avoid race conditions where orchestrators re-create containers immediately.
sleep 2

# Remove ALL local Docker images. Use -f to force removal (handles dangling images).
# If conflicts occur (image in use by a running container), it's likely due to
# an orchestrator auto-starting system containers. We ignore errors and proceed.
IMAGES="$(docker images -aq || true)"
if [[ -n "${IMAGES}" ]]; then
  docker rmi -f ${IMAGES} || true
  # Additionally prune any dangling/unused images to ensure a clean slate.
  docker image prune -af || true
else
  echo "No images to remove."
fi

# Create (or ensure) a persistent Docker volume for Grafana's data.
# This stores database and plugins across container restarts.
if ! docker volume inspect grafana-storage >/dev/null 2>&1; then
  docker volume create grafana-storage
else
  echo "Docker volume 'grafana-storage' already exists."
fi

# Build the local Grafana image using the Dockerfile in this repository.
# Tags the image as 'local-grafana:latest'.
docker build -t local-grafana:latest .

# If a previous container named 'grafana' exists, remove it to avoid conflicts.
if docker inspect grafana >/dev/null 2>&1; then
  docker rm -f grafana || true
fi

# Run Grafana in detached mode, mapping host port 3000 to container port 3000,
# persisting data to the 'grafana-storage' volume, and passing AWS credentials
# via environment variables (Approach 2: explicit env vars).
docker run -d \
  -p 3000:3000 \
  --name=grafana \
  -v grafana-storage:/var/lib/grafana \
  -e AWS_ACCESS_KEY_ID="${AWS_ACCESS_KEY_ID}" \
  -e AWS_SECRET_ACCESS_KEY="${AWS_SECRET_ACCESS_KEY}" \
  ${AWS_SESSION_TOKEN:+-e AWS_SESSION_TOKEN="${AWS_SESSION_TOKEN}"} \
  ${AWS_REGION:+-e AWS_REGION="${AWS_REGION}"} \
  -e GF_AWS_PROFILES="${PROFILE}" \
  -e "GF_AWS_${PROFILE}_ACCESS_KEY_ID=${AWS_ACCESS_KEY_ID}" \
  -e "GF_AWS_${PROFILE}_SECRET_ACCESS_KEY=${AWS_SECRET_ACCESS_KEY}" \
  ${AWS_SESSION_TOKEN:+-e "GF_AWS_${PROFILE}_SESSION_TOKEN=${AWS_SESSION_TOKEN}"} \
  ${AWS_REGION:+-e "GF_AWS_${PROFILE}_REGION=${AWS_REGION}"} \
  local-grafana:latest

# Print helpful next steps for accessing Grafana.
echo "Grafana container started as 'grafana'."
echo "Open http://localhost:3000/login in your browser."
echo "Default credentials are 'admin' / 'admin' unless overridden in grafana.ini or env vars."