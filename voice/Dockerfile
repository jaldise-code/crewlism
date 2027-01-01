# Kokoro 82M (Apache 2.0) through kokoro-onnx (MIT). About 1 GB of memory, no graphics card.
FROM python:3.13-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
COPY fetch.py /tmp/
RUN python /tmp/fetch.py
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app .
RUN useradd --system --uid 10001 speaker && python -c "import server; assert len(server.speak('Ready.', 'af_heart', 1)) > 1000"
USER speaker
EXPOSE 8200
CMD ["uvicorn", "server:app", "--host", "0.0.0.0", "--port", "8200", "--no-access-log"]
