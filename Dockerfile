FROM python:3.12-slim

# Install dependencies
RUN apt-get update && apt-get install -y \
    python3-dev gcc libncurses5-dev libncursesw5-dev pciutils \
 && pip install --no-cache-dir psutil \
 && apt-get clean

# Copy your script
COPY procmon.sh /usr/local/bin/procmon
RUN chmod +x /usr/local/bin/procmon

# Run the script when the container starts
ENTRYPOINT ["/usr/local/bin/procmon"]
