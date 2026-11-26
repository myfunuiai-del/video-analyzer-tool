#!/bin/bash
# install.sh - Setup dependencies, mandatory Rust Core, and models for Video Analyzer Tool

set -e

echo "=== Dependency Impact Matrix (What Breaks If Missing) ==="
echo "  * rust (rustc + cargo) [MANDATORY] : Required to build/run 'srt-clean' (Rust Core)."
echo "                                       Without it, fast subtitle cleaning will not work."
echo "  * ffmpeg               [MANDATORY] : Without ffmpeg, video/audio extraction fails."
echo "  * python + yt-dlp      [MANDATORY] : Without these, online video analysis fails."
echo "  * git + curl + jq                  : Required for model & Rust Core syncing."
echo "========================================================="

PKGS="rust python ffmpeg git jq curl"
echo ""
echo "Required system packages: $PKGS"
if [ "$1" != "-y" ] && [ "$1" != "--yes" ]; then
    read -r -p "Install/verify these packages now? (y/N): " resp
    case "$resp" in
        [yY][eE][sS]|[yY]) ;;
        *)
            if ! command -v rustc >/dev/null 2>&1; then
                echo "[ERROR] Rust is mandatory for this project. Aborting."
                exit 1
            fi
            ;;
    esac
fi

echo "=== [1/5] Installing Required Packages ==="
if command -v pkg &> /dev/null; then
    pkg update -y || true
    pkg install -y $PKGS
elif command -v apt-get &> /dev/null; then
    sudo apt-get update -y || true
    sudo apt-get install -y rustc cargo python3 python3-pip ffmpeg git jq curl
fi

echo "=== [2/5] Syncing AntiGem Rust Core (srt-clean) ==="
if ! command -v srt-clean >/dev/null 2>&1; then
    CORE_DIR="$HOME/antigem-skills"
    if [ ! -d "$CORE_DIR" ]; then
        git clone https://github.com/myfunuiai-del/antigem-skills.git "$CORE_DIR" --depth 1
    fi
    if [ -f "$CORE_DIR/tools/Cargo.toml" ]; then
        cargo build --release -p srt-clean --manifest-path "$CORE_DIR/tools/Cargo.toml"
        BIN_DIR="${PREFIX:-/data/user/0/ai.antigem/files/usr}/bin"
        mkdir -p "$BIN_DIR"
        cp "$CORE_DIR/tools/target/release/srt-clean" "$BIN_DIR/srt-clean"
        chmod +x "$BIN_DIR/srt-clean"
    fi
else
    echo "[✓] srt-clean Rust binary is ready."
fi

echo "=== [3/5] Installing Python Packages (yt-dlp) ==="
python3 -m pip install -U yt-dlp || pip install -U yt-dlp || true

echo "=== [4/5] Preparing whisper.cpp & models directory ==="
MODELS_DIR="$HOME/tools/whisper.cpp/models"
mkdir -p "$MODELS_DIR"

BASE_MODEL="$MODELS_DIR/ggml-base.bin"
if [ ! -f "$BASE_MODEL" ]; then
    echo "[*] Downloading Whisper Base Model (ggml-base.bin)..."
    curl -L -o "$BASE_MODEL" "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin" || true
else
    echo "[✓] Whisper Base model already exists."
fi

TURBO_MODEL="$MODELS_DIR/ggml-large-v3-turbo-q5_0.bin"
if [ ! -f "$TURBO_MODEL" ]; then
    echo "[*] Downloading Whisper Turbo Model (ggml-large-v3-turbo-q5_0.bin)..."
    curl -L -o "$TURBO_MODEL" "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin" || true
else
    echo "[✓] Whisper Turbo model already exists."
fi

BN_MODEL="$MODELS_DIR/ggml-bn-medium-q5_0.bin"
if [ ! -f "$BN_MODEL" ]; then
    if [ -f "/data/user/0/ai.antigem/files/home/tools/whisper.cpp/models/ggml-bn-medium-q5_0.bin" ]; then
        cp "/data/user/0/ai.antigem/files/home/tools/whisper.cpp/models/ggml-bn-medium-q5_0.bin" "$BN_MODEL"
        echo "[✓] Copied local Bengali model."
    fi
fi

echo "=== [5/5] Linking video-analyzer to PATH ==="
chmod +x "$(dirname "$0")/video_analyzer.py"

if [ -d "/data/user/0/ai.antigem/files/usr/bin" ]; then
    TARGET_BIN="/data/user/0/ai.antigem/files/usr/bin/video-analyzer"
elif [ -d "$PREFIX/bin" ]; then
    TARGET_BIN="$PREFIX/bin/video-analyzer"
elif [ -d "$HOME/.local/bin" ]; then
    mkdir -p "$HOME/.local/bin"
    TARGET_BIN="$HOME/.local/bin/video-analyzer"
else
    TARGET_BIN="/usr/local/bin/video-analyzer"
fi

cp "$(dirname "$0")/video_analyzer.py" "$TARGET_BIN"
chmod +x "$TARGET_BIN"

echo "=========================================="
echo " [✓] Installation complete!"
echo " You can now run: video-analyzer <URL_OR_FILE>"
echo "=========================================="
