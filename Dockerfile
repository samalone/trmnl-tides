# ================================
# Build image
# ================================
# Pinned to a patch release: 6.4.0 can't link --static-swift-stdlib with
# Foundation, and a local swift:6.4-noble can be a stale 6.4.0 pull.
FROM swift:6.4.2-noble AS build

# Install OS updates and, if needed, sqlite3
RUN export DEBIAN_FRONTEND=noninteractive DEBCONF_NONINTERACTIVE_SEEN=true \
    && apt-get -q update \
    && apt-get -q dist-upgrade -y\
    && rm -rf /var/lib/apt/lists/*

# Set up a build area
WORKDIR /build

# First just resolve dependencies.
# This creates a cached layer that can be reused
# as long as your Package.swift/Package.resolved
# files do not change.
COPY ./Package.* ./
RUN swift package resolve

# Copy entire repo into container
COPY . .

# Build everything, with optimizations
RUN swift build -c release --static-swift-stdlib

# Switch to the staging area
WORKDIR /staging

# Copy main executable to staging area
RUN cp "$(swift build --package-path /build -c release --static-swift-stdlib --show-bin-path)/Server" ./

# Copy resources bundled by SPM to staging area. Swift 6.4's swift-build names
# them *.bundle (≤ 6.3: *.resources); match both, or the image silently ships
# without them. Ask for the bin path with the same flags as the build.
RUN find -L "$(swift build --package-path /build -c release --static-swift-stdlib --show-bin-path)/" \
      -maxdepth 1 \( -name '*.resources' -o -name '*.bundle' \) -exec cp -Ra {} ./ \;
# Fail the build if the App target's bundle didn't make it.
RUN ls -d ./trmnl-tides_App.resources ./trmnl-tides_App.bundle 2>/dev/null | grep -q .

# Copy any resources from the public directory and views directory if the directories exist
# Ensure that by default, neither the directory nor any of its contents are writable.
RUN [ -d /build/Public ] && { mv /build/Public ./Public && chmod -R a-w ./Public; } || true
RUN [ -d /build/Resources ] && { mv /build/Resources ./Resources && chmod -R a-w ./Resources; } || true

# ================================
# Run image
# ================================
FROM ubuntu:noble AS run

# I found instructions for labeling the image at
# https://blog.scottlowe.org/2017/11/08/how-tag-docker-images-git-commit-information/

ARG REVISION=unspecified
ARG VERSION=0.0
LABEL org.opencontainers.image.revision=$REVISION
LABEL org.opencontainers.image.version=$VERSION
LABEL org.opencontainers.image.vendor="Llamagraphics, Inc."

# Make sure all system packages are up to date, and install only essential packages.
RUN export DEBIAN_FRONTEND=noninteractive DEBCONF_NONINTERACTIVE_SEEN=true \
    && apt-get -q update \
    && apt-get -q dist-upgrade -y \
    && apt-get -q install -y \
      ca-certificates \
      tzdata \
# If your app or its dependencies import FoundationNetworking, also install `libcurl4`.
      libcurl4 \
# If your app or its dependencies import FoundationXML, also install `libxml2`.
      # libxml2 \
    && rm -r /var/lib/apt/lists/*

# Create a vapor user and group with /app as its home directory
RUN useradd --user-group --create-home --system --skel /dev/null --home-dir /app vapor

# Switch to the new home directory
WORKDIR /app

# Copy built executable and any staged resources from builder
COPY --from=build --chown=vapor:vapor /staging /app

# Ensure all further commands run as the vapor user
USER vapor:vapor

# Let Docker bind to port 8080
EXPOSE 8080

# Start the Vapor service when the image is run, default to listening on 8080 in production environment
ENTRYPOINT ["./Server"]
CMD ["--hostname", "0.0.0.0", "--port", "8080"]
