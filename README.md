# Grafana Docker

Run the latest Grafana locally using the official Docker image. This repo uses a minimal Dockerfile that pulls `grafana/grafana:latest` and copies the local `grafana.ini` into the container.

- Docs: [Configure a Grafana Docker image](https://grafana.com/docs/grafana/next/setup-grafana/configure-docker/#default-paths)
- Source: [Grafana GitHub](https://github.com/grafana)

## Table of Contents
- Quick Start
- How To Run
- AWS Credentials Options
- Running via Script
- Access Grafana
- Useful Docker Commands
- Timestream Guide
- TimescaleDB Guide

## Quick Start

Create a persistent volume for data in `/var/lib/grafana` (database and plugins):
```
docker volume create grafana-storage
```

Build the image from this repo (uses `grafana/grafana:latest`):
```
docker build -t local-grafana:latest .
```

Run Grafana locally (maps port 3000 and persists data to the volume):
```
docker run -d \
  -p 3000:3000 \
  --name=grafana \
  -v grafana-storage:/var/lib/grafana \
  local-grafana:latest
```

Optional: set admin user/password via env vars on first run:
```
docker run -d \
  -p 3000:3000 \
  --name=grafana \
  -e GF_SECURITY_ADMIN_USER=admin \
  -e GF_SECURITY_ADMIN_PASSWORD=admin \
  -v grafana-storage:/var/lib/grafana \
  local-grafana:latest
```

## AWS Credentials Options

You can reuse the credentials already stored in your `~/.aws/credentials` in two ways.

Approach 1: Mount your AWS folder into the container
- Lets Grafana read `~/.aws/credentials` (and `~/.aws/config`) via the AWS SDK’s default chain.
- No need to copy secrets or echo them to the terminal.
```
docker run -d \
  -p 3000:3000 \
  --name=grafana \
  -v grafana-storage:/var/lib/grafana \
  -v ~/.aws:/usr/share/grafana/.aws:ro \
  -e AWS_SDK_LOAD_CONFIG=1 \
  -e AWS_PROFILE=default \
  local-grafana:latest
```

Approach 2: Extract values and pass them as environment variables
- Uses the AWS CLI to read from `~/.aws/credentials` and sets env vars for the container.
- Good when you want explicit control per container run.
```
PROFILE=default
AWS_ACCESS_KEY_ID="$(aws configure get aws_access_key_id --profile "$PROFILE")"
AWS_SECRET_ACCESS_KEY="$(aws configure get aws_secret_access_key --profile "$PROFILE")"
AWS_SESSION_TOKEN="$(aws configure get aws_session_token --profile "$PROFILE" || true)"
AWS_REGION="$(aws configure get region --profile "$PROFILE" || true)"

docker run -d \
  -p 3000:3000 \
  --name=grafana \
  -v grafana-storage:/var/lib/grafana \
  -e AWS_ACCESS_KEY_ID="$AWS_ACCESS_KEY_ID" \
  -e AWS_SECRET_ACCESS_KEY="$AWS_SECRET_ACCESS_KEY" \
  ${AWS_SESSION_TOKEN:+-e AWS_SESSION_TOKEN="$AWS_SESSION_TOKEN"} \
  ${AWS_REGION:+-e AWS_REGION="$AWS_REGION"} \
  -e GF_AWS_PROFILES="$PROFILE" \
  -e "GF_AWS_${PROFILE}_ACCESS_KEY_ID=$AWS_ACCESS_KEY_ID" \
  -e "GF_AWS_${PROFILE}_SECRET_ACCESS_KEY=$AWS_SECRET_ACCESS_KEY" \
  ${AWS_SESSION_TOKEN:+-e "GF_AWS_${PROFILE}_SESSION_TOKEN=$AWS_SESSION_TOKEN"} \
  ${AWS_REGION:+-e "GF_AWS_${PROFILE}_REGION=$AWS_REGION"} \
  local-grafana:latest
```

Note:
- Verify env vars in a running container (replace with your container id):
```
docker inspect -f '{{range $index, $value := .Config.Env}}{{$value}} {{end}}' 01d56c9434d8
```

## How To Run

Access Grafana:
- Open: `http://localhost:3000/login`
- Default credentials: `admin` / `admin`
- Change the password after first login.
- Credentials can also be set in `[security]` within `/etc/grafana/grafana.ini`.

Container access:
```
docker exec -it <container_id_or_name> bash
```

View active configuration:
```
cat /etc/grafana/grafana.ini
```

## Running via Script

Prerequisites:
- Docker installed and running.
- AWS CLI v2 installed (`aws --version`).
- Valid credentials in `~/.aws/credentials`; if using SSO, run `aws sso login --profile <profile>`.

Steps:
- Make the script executable: `chmod +x run-grafana.sh`
- Run with your desired AWS profile (default is `default`):
  - `./run-grafana.sh default`
  - or simply `./run-grafana.sh` to use the default profile.

What the script does:
- Stops and removes all Docker containers.
- Deletes all Docker images locally.
- Ensures the `grafana-storage` Docker volume exists.
- Builds the image (`docker build -t local-grafana:latest .`).
- Runs Grafana on `http://localhost:3000` with AWS credentials from `~/.aws` using Approach 2.

Access Grafana:
- Open `http://localhost:3000/login` in your browser.
- Default credentials: `admin` / `admin` (changeable via `grafana.ini` or env vars).

## Timestream Guide

[Visualizing Data in Amazon Timestream using Grafana](https://www.youtube.com/watch?v=pilkz645cs4)

1. Go to `Configuration`
2. Select `Plugins`
3. At the plugin list type `Amazon Timestream`
4. Click `Sign` and `Install`
5. After install, choose `Create an Amazon Timestream Data Source`
6. Choose a name to this connection - Note: It can have many connections 
7. Choose `default region`, `database`, `table`, `Measure`
8. Click `Save & Test`
   1. If all is good should get the message `Connection success`
9. From now the Grafana environment is connected to AWS Timestream
10. Create a new Dashboard

[Amazon Timestream Plugin](https://grafana.com/grafana/plugins/grafana-timestream-datasource/)

[Using Amazon Managed Grafana to query and visualize data from Amazon Timestream](https://www.youtube.com/watch?v=4oMbsLY28vc)


## Useful Docker Commands

```

docker ps -a
docker stop $(docker ps -a -q)
docker rm $(docker ps -a -q)

docker images
docker rmi $(docker images -a -q)

docker volume ls
docker volume rm grafana-storage
docker volume create grafana-storage
docker volume inspect grafana-storage
```
- [Docker Volume](https://docs.docker.com/engine/reference/commandline/volume)


## TimescaleDB Guide
[Getting Started with Grafana and TimescaleDB](https://docs.timescale.com/timescaledb/latest/tutorials/grafana/#before-you-begin)