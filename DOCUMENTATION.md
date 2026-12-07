# FFmpeg Service — Documentation

> The video transcoding worker. Turns an uploaded video into multiple
> lower‑resolution variants for smooth playback on any connection.

- **Port:** 8567
- **Stack:** Node.js, Express, Bull (Redis‑backed queue), FFmpeg, Hetzner S3
- **Owns:** no DB tables — it's a media worker.

---

## 1. How transcoding works

1. **post‑service** uploads the original video to Hetzner S3 (`public/uploads/<userId>-<ts>-<name>.mp4`) and calls `POST /transcode` with `{ fileKey, mediaContent (base64) }`.
2. ffmpeg‑service adds a job to a **Bull queue** (Redis‑backed).
3. The worker writes the input into its own private per-job directory (`mkdtemp` under `VIDEO_WORK_DIR`, default the container's `os.tmpdir()`).
4. `ffprobe` (installed in this image, run via `execFile`, no shell) reads the file for real dimensions.
5. `getTargetsBelowSource(sourceHeight, …)` decides which variants to create — **only resolutions strictly below the source height** (the source is already uploaded and never re‑created). E.g. 1080p → 720p, 480p, 360p.
6. For each variant, up to **5 FFmpeg strategies** are tried (optimal → conservative → simple → fast re‑encode → last resort). All use `scale=-2:HEIGHT` to preserve aspect ratio for both landscape and portrait.
7. On success the variant is uploaded to Hetzner S3 and the temp file deleted.

---

## 2. Storage and scaling

ffmpeg/ffprobe run **inside this image** — no `ffmpeg-worker` container, no Docker socket, no host bind mount (the old `/tmp/xclusively-videos` setup is gone). Each job uses a private temp directory that is removed afterwards; inputs and outputs go through Hetzner S3, and jobs through the Bull queue. Any number of ffmpeg-service containers on any host can share the work, as long as they reach Redis.

Limits (ARCH-014, Jenkinsfile): 3 CPUs max, low CPU priority, 2 GB memory. ffmpeg child processes count against this.

---

## 3. Operational notes

- **Env / infra:** Redis (Bull queue), Hetzner S3 credentials. Optional `FFMPEG_PATH`, `FFPROBE_PATH`, `VIDEO_WORK_DIR`.
- CommonJS (converted from ESM); Node 20 global `fetch` (no `node-fetch`).
- Correct aspect‑ratio handling (`scale=-2:HEIGHT`) is critical — earlier bugs distorted portrait video.
