# Use the official Grafana OSS image at the latest version.
# This ensures we always build from the most recent stable release,
# avoiding the complexity of compiling Grafana from source.
FROM grafana/grafana:latest

# Copy our local Grafana configuration file into the container.
# The destination path is Grafana's default config location used by the image.
COPY grafana.ini /etc/grafana/grafana.ini

# Expose Grafana's default HTTP port so it can be reached locally.
# When running the container, map host port 3000 to this container port.
EXPOSE 3000

# Declare a volume for persistent storage of Grafana data (database, plugins).
# Using a Docker volume keeps data across container rebuilds/restarts.
VOLUME ["/var/lib/grafana"]

# Note: The official image already provides the correct entrypoint and command
# to run grafana-server, so we don't override them here.
