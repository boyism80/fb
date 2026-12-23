GIT_TOKEN_FILE=/etc/fb/git_token

if [ -e "$GIT_TOKEN_FILE" ]; then
    if [ ! -r "$GIT_TOKEN_FILE" ]; then
        echo "cannot read $GIT_TOKEN_FILE as $(id -un)"
        exit 1
    fi

    GIT_TOKEN=$(tr -d '[:space:]' < "$GIT_TOKEN_FILE")
    export GHCR_PULL_TOKEN="${GHCR_PULL_TOKEN:-$GIT_TOKEN}"
    export GIT_CONFIG_COUNT=1
    export GIT_CONFIG_KEY_0="http.https://github.com/boyism80/fb-assets.extraHeader"
    export GIT_CONFIG_VALUE_0="Authorization: Basic $(printf 'x-access-token:%s' "$GIT_TOKEN" | base64 -w0)"
fi
