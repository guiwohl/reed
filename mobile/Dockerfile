FROM debian:bookworm

ARG UID=1000
ARG GID=1000

ENV DEBIAN_FRONTEND=noninteractive
ENV ANDROID_HOME=/opt/android-sdk
ENV FLUTTER_HOME=/opt/flutter
ENV PATH="$FLUTTER_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"

RUN apt-get update && apt-get install -y \
    curl git unzip xz-utils zip libglu1-mesa openjdk-17-jdk-headless \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd -g $GID reed && useradd -m -u $UID -g $GID reed

RUN git clone --depth 1 https://github.com/flutter/flutter.git -b stable $FLUTTER_HOME && \
    mkdir -p $ANDROID_HOME/cmdline-tools && \
    curl -fL https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip -o /tmp/cmdline.zip && \
    unzip -q /tmp/cmdline.zip -d /tmp/cmdline && \
    mv /tmp/cmdline/cmdline-tools $ANDROID_HOME/cmdline-tools/latest && \
    rm -rf /tmp/cmdline /tmp/cmdline.zip && \
    yes | sdkmanager --licenses >/dev/null && \
    sdkmanager "platform-tools" "platforms;android-35" "build-tools;35.0.0" && \
    chown -R reed:reed $FLUTTER_HOME $ANDROID_HOME

USER reed

RUN flutter config --no-analytics && \
    flutter precache --android && \
    flutter doctor

WORKDIR /workspace
