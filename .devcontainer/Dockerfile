FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       ca-certificates curl git unzip xz-utils zip libglu1-mesa \
       openjdk-17-jdk openjdk-21-jdk \
    && rm -rf /var/lib/apt/lists/*

ENV AIHC_SDK_ROOT=/opt/aihc-sdk \
    ANDROID_HOME=/opt/aihc-sdk/android-sdk \
    ANDROID_SDK_ROOT=/opt/aihc-sdk/android-sdk \
    JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64 \
    JAVA_HOME_17=/usr/lib/jvm/java-17-openjdk-amd64 \
    JAVA_HOME_21=/usr/lib/jvm/java-21-openjdk-amd64 \
    PUB_CACHE=/workspaces/.cache/aihc/pub \
    GRADLE_USER_HOME=/workspaces/.cache/aihc/gradle \
    NPM_CONFIG_CACHE=/workspaces/.cache/aihc/npm \
    PATH=/opt/aihc-sdk/flutter/bin:/opt/aihc-sdk/android-sdk/platform-tools:/opt/aihc-sdk/android-sdk/cmdline-tools/latest/bin:/opt/aihc-sdk/android-sdk/emulator:/workspaces/.cache/aihc/npm-global/bin:/usr/lib/jvm/java-17-openjdk-amd64/bin:${PATH}

RUN mkdir -p /opt/aihc-sdk /workspaces/.cache/aihc \
    && chown -R vscode:vscode /opt/aihc-sdk /workspaces/.cache
