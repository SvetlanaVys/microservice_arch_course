#!/bin/sh
set -e

until mc alias set local http://minio:9000 "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD"; do
  echo "Waiting for MinIO..."
  sleep 2
done

mc mb --ignore-existing local/staging-bucket
mc mb --ignore-existing local/permanent-bucket

echo "MinIO buckets initialized successfully!"
