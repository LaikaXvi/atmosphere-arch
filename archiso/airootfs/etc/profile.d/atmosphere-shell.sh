# Auto-start Atmosphere agent chat prompt on tty1 interactive login only.
if [[ -z "${ATMOSPHERE_SHELL_ACTIVE:-}" && -t 0 && "$(tty 2>/dev/null || true)" == "/dev/tty1" ]]; then
  if command -v atmosphere-shell >/dev/null 2>&1; then
    export ATMOSPHERE_SHELL_ACTIVE=1
    exec /usr/local/bin/atmosphere-shell
  fi
fi
