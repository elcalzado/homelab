WEBUI="http://127.0.0.1:$WEBUI_PORT"
IFACE="wg0"
LAST_PORT=""
TUNNEL_WAS_DOWN=true
API_KEY=$(cat "$CREDENTIALS_DIRECTORY/apikey")

set_qbt_port() {
  curl -fsS -H @<(printf 'Authorization: Bearer %s\n' "$API_KEY") \
    "$WEBUI/api/v2/app/setPreferences" \
    --data-urlencode "json={\"listen_port\":$1,\"current_network_interface\":\"$2\",\"random_port\":false,\"upnp\":false}" \
    >/dev/null
}

allow_forwarded_port() {
  nft -f - <<EOF
flush set $FORWARDED_SET
add element $FORWARDED_SET { $1 }
EOF
}

close_forwarded_port() {
  nft -f - <<EOF
flush set $FORWARDED_SET
EOF
}

while true; do
  if ! natpmpc -a 1 0 udp 60 -g "$GATEWAY" >/dev/null 2>&1 \
     || ! TCP_OUT=$(natpmpc -a 1 0 tcp 60 -g "$GATEWAY" 2>&1); then
    if [ "$TUNNEL_WAS_DOWN" = false ]; then
      echo "natpmpc request failed (is wg0 up?); resetting qBittorrent to lo/0"
      close_forwarded_port || true
      set_qbt_port 0 lo || true
      TUNNEL_WAS_DOWN=true
      LAST_PORT=""
    fi
    sleep 5; continue
  fi

  PORT=$(printf '%s\n' "$TCP_OUT" \
    | sed -n 's/.*Mapped public port \([0-9]\{1,\}\).*/\1/p' | head -n1)
  if [ -z "$PORT" ]; then
    echo "could not parse forwarded port from natpmpc output; retrying"
    sleep 5; continue
  fi

  allow_forwarded_port "$PORT"

  if [ "$PORT" = "$LAST_PORT" ] && [ "$TUNNEL_WAS_DOWN" = false ]; then
    sleep 45; continue
  fi

  echo "forwarded port: $PORT (was ${LAST_PORT:-none}); updating qBittorrent"
  if set_qbt_port "$PORT" "$IFACE"; then
    LAST_PORT="$PORT"
    TUNNEL_WAS_DOWN=false
    sleep 45
  else
    echo "failed to push port to qBittorrent WebUI (not up yet?); retrying soon"
    sleep 5
  fi
done
