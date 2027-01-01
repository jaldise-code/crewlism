# API and worker, already compiled for Python 3.13.
FROM python:3.13-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 PIP_NO_CACHE_DIR=1 PYTHONPATH=/srv MIGRATIONS_DIR=/srv/migrations
COPY requirements.txt /srv/
RUN pip install -r /srv/requirements.txt && useradd --system --uid 10001 crewlism
COPY app /srv
WORKDIR /tmp
USER crewlism
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s CMD ["python", "-c", "import urllib.request as r; r.urlopen('http://127.0.0.1:8000/healthz', timeout=4)"]
# The database is brought up to date first. The worker service overrides this command.
CMD ["sh", "-c", "python -m crewlism_api.migrate && exec uvicorn crewlism_api.main:app --host 0.0.0.0 --port 8000 --no-access-log"]
