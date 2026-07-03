#!/bin/sh
set -e

OS=$(uname)
ARCH=$(uname -m)

# Add repos (RHEL only)
if [ "$OS" = "Linux" ]; then
  . /etc/os-release
  RHEL_MAJOR=${VERSION_ID%.*}
  sudo subscription-manager repos --enable "codeready-builder-for-rhel-${RHEL_MAJOR}-${ARCH}-rpms"
  sudo dnf install -y "https://dl.fedoraproject.org/pub/epel/epel-release-latest-${RHEL_MAJOR}.noarch.rpm"
fi

# Install terminal utilities
case $OS in
  Linux)  sudo dnf -y copr enable atim/starship
          sudo dnf -y install \
              starship \
              tree
          ;;
  Darwin) brew install \
              bash \
              bash-completion \
              coreutils \
              git \
              rsync \
              starship \
              tree
          ;;
esac

# Install networking tools
case $OS in
  Linux)  sudo dnf -y install \
              bind-utils \
              net-tools \
              usbutils \
              wget
          ;;
  Darwin) brew install \
              wget
          ;;
esac

# Install developer tools
case $OS in
  Linux)  sudo dnf -y install \
              awscli2 \
              bubblewrap \
              bzip2 \
              git \
              golang \
              jq \
              make \
              openssl \
              openssl-devel \
              podman-compose \
              protobuf-compiler \
              go-rpm-macros \
              rpmdevtools \
              rpmlint \
              shellcheck \
              uv \
              yamllint \
              zstd
          sudo dnf config-manager --add-repo https://cli.github.com/packages/rpm/gh-cli.repo
          sudo dnf -y install gh --repo gh-cli
          ;;
  Darwin) brew install \
              gh \
              shellcheck \
              uv
          ;;
esac

# Install gcloud CLI
case $OS in
  Linux)  case $ARCH in
          x86_64)  GCLOUD_ARCH="x86_64" ;;
          aarch64) GCLOUD_ARCH="aarch64" ;;
          esac
          GCLOUD_GPGCHECK=1
          GCLOUD_GPGKEY="gpgkey=https://packages.cloud.google.com/yum/doc/rpm-package-key.gpg"
          if [ -f /proc/sys/crypto/fips_enabled ] && [ "$(cat /proc/sys/crypto/fips_enabled)" = "1" ]; then
            GCLOUD_GPGCHECK=0
            GCLOUD_GPGKEY=""
            rpm -q gpg-pubkey-3e1ba8d5 >/dev/null 2>&1 && sudo rpm -e gpg-pubkey-3e1ba8d5
          fi
          sudo tee /etc/yum.repos.d/google-cloud-sdk.repo > /dev/null << EOM
[google-cloud-cli]
name=Google Cloud CLI
baseurl=https://packages.cloud.google.com/yum/repos/cloud-sdk-el9-${GCLOUD_ARCH}
enabled=1
gpgcheck=${GCLOUD_GPGCHECK}
repo_gpgcheck=0
${GCLOUD_GPGKEY}
EOM
          sudo dnf install -y google-cloud-cli
          ;;
  Darwin) GCLOUD_TAR="google-cloud-cli-darwin-arm.tar.gz"
          if [ ! -d "$HOME/.google-cloud-sdk" ]; then
            wget "https://dl.google.com/dl/cloudsdk/channels/rapid/downloads/${GCLOUD_TAR}"
            tar -xf "$GCLOUD_TAR"
            rm "$GCLOUD_TAR"
            mv google-cloud-sdk "$HOME/.google-cloud-sdk"
            "$HOME/.google-cloud-sdk/install.sh" --usage-reporting false --path-update false
          fi
          ;;
esac

# Install Node.js and Claude Code
case $OS in
  Linux)  case $RHEL_MAJOR in
          9)  sudo dnf module -y reset nodejs
              sudo dnf module -y enable nodejs:22
              sudo dnf module install -y nodejs:22/common npm
              ;;
          10) sudo dnf install -y nodejs-npm
              ;;
          esac
          ;;
  Darwin) brew install node
          ;;
esac
mkdir -p "$HOME/.npm-global"
npm config set prefix "$HOME/.npm-global"
npm install -g @anthropic-ai/claude-code

# Install nono sandbox (macOS only)
if [ "$OS" = "Darwin" ]; then
  brew install nono
  nono pull always-further/claude
fi

# Create symlinks for dotfiles
DOTFILES="$HOME/.config/dotfiles"
for f in .dircolors .tmux.conf .vimrc; do
  src="$DOTFILES/$f"
  dst="$HOME/$f"
  if [ -e "$src" ] && [ ! -e "$dst" ]; then
    ln -s ".config/dotfiles/$f" "$dst"
    echo "Linked $dst -> .config/dotfiles/$f"
  fi
done
if [ ! -e "$HOME/.bashrc.d" ]; then
  ln -s ".config/dotfiles/.bashrc.d" "$HOME/.bashrc.d"
  echo "Linked ~/.bashrc.d -> .config/dotfiles/.bashrc.d"
fi

echo "Setup complete."
