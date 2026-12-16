#!/bin/sh
# Same image, two modes – selected by APP_MODE.
set -e
case "${APP_MODE:-server}" in
  server)
    # gthread workers: several concurrent /api/compute calls per pod (GIL-bound, so CPU ~1 core max)
    exec gunicorn --bind 0.0.0.0:5000 --workers "${GUNICORN_WORKERS:-2}" --threads "${GUNICORN_THREADS:-4}" \
         --timeout 60 --access-logfile - app:app ;;
  load-generator)
    exec python -u app.py ;;
  *)
    echo "unknown APP_MODE=$APP_MODE (server | load-generator)" >&2; exit 2 ;;
esac
