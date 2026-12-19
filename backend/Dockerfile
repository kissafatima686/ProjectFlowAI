FROM python:3.12-slim

WORKDIR /app

COPY pyproject.toml ./
COPY app ./app
COPY shared ./shared
COPY services ./services
COPY gateway ./gateway

RUN pip install --no-cache-dir -e .

EXPOSE 8000
CMD ["uvicorn", "gateway.main:app", "--host", "0.0.0.0", "--port", "8000"]
