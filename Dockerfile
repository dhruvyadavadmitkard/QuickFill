# The QuickFill backend. The website (frontend/) is deployed separately.
FROM python:3.13-slim-bookworm

ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 PLAYWRIGHT_BROWSERS_PATH=/opt/browsers
# OpenCV, used by the OCR, needs these two libraries.
RUN apt-get update && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 && rm -rf /var/lib/apt/lists/*

WORKDIR /srv/backend
COPY backend/requirements.txt .
# The last step fetches the OCR models now rather than on the first scan.
RUN pip install --no-cache-dir -r requirements.txt \
 && playwright install --with-deps --only-shell chromium \
 && python -c "from rapidocr import RapidOCR; RapidOCR()"

COPY backend/ .
COPY sample_data/ /srv/sample_data/
RUN useradd --system --create-home app

ENV STORAGE_DIR=/data/storage
EXPOSE 8000
# Starts as root only to hand the mounted disk to the unprivileged user.
# One process on port 8000: background jobs, the login limit and the sample form live inside it.
# Never add --forwarded-allow-ips: the sample form trusts 127.0.0.1, and that option lets visitors fake their address.
CMD ["sh", "-c", "mkdir -p /data/storage && chown -R app:app /data && export HOME=/home/app && exec setpriv --reuid=app --regid=app --init-groups sh -c 'python -m app.seed && exec uvicorn app.main:app --host 0.0.0.0 --port 8000'"]
