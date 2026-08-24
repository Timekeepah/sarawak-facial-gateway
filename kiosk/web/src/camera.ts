const VIDEO_CONSTRAINTS: MediaStreamConstraints = {
  video: { facingMode: "user", width: { ideal: 1280 }, height: { ideal: 720 } },
  audio: false
};

export async function waitForVideoReady(video: HTMLVideoElement, timeoutMs = 5000): Promise<void> {
  if (video.videoWidth && video.videoHeight) return;
  await new Promise<void>((resolve, reject) => {
    let settled = false;
    const finish = (reason?: Error) => {
      if (settled) return;
      settled = true;
      window.clearInterval(poll);
      window.clearTimeout(expiry);
      video.removeEventListener("loadedmetadata", check);
      video.removeEventListener("loadeddata", check);
      if (reason) reject(reason); else resolve();
    };
    const check = () => { if (video.videoWidth && video.videoHeight) finish(); };
    const poll = window.setInterval(check, 100);
    const expiry = window.setTimeout(() => finish(new Error("camera_not_ready")), timeoutMs);
    video.addEventListener("loadedmetadata", check);
    video.addEventListener("loadeddata", check);
    check();
  });
}

async function startPlayback(video: HTMLVideoElement): Promise<void> {
  try {
    await video.play();
  } catch (error) {
    // The autoPlay attribute still starts playback when a new load interrupts play().
    if ((error as DOMException | null)?.name !== "AbortError") throw error;
  }
  await waitForVideoReady(video);
}

/** Re-bind an already-open stream after the video element remounts. */
export async function attachStream(video: HTMLVideoElement, stream: MediaStream): Promise<void> {
  video.srcObject = stream;
  await startPlayback(video);
}

export async function openCamera(video: HTMLVideoElement): Promise<MediaStream> {
  if (!navigator.mediaDevices?.getUserMedia) throw new Error("camera_unavailable");
  const stream = await navigator.mediaDevices.getUserMedia(VIDEO_CONSTRAINTS);
  try {
    video.srcObject = stream;
    await startPlayback(video);
    return stream;
  } catch (error) {
    stream.getTracks().forEach((track) => track.stop());
    video.srcObject = null;
    throw error;
  }
}

export function isStreamLive(stream: MediaStream | null): boolean {
  return !!stream && stream.getTracks().some((track) => track.readyState === "live");
}

export function stopCamera(stream: MediaStream | null, video?: HTMLVideoElement | null): void {
  stream?.getTracks().forEach((track) => track.stop());
  if (video) video.srcObject = null;
}

export async function captureFrame(video: HTMLVideoElement): Promise<Blob> {
  if (!video.videoWidth || !video.videoHeight) throw new Error("camera_not_ready");
  const canvas = document.createElement("canvas");
  canvas.width = video.videoWidth;
  canvas.height = video.videoHeight;
  const context = canvas.getContext("2d", { alpha: false });
  if (!context) throw new Error("capture_unavailable");
  context.drawImage(video, 0, 0);
  const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, "image/jpeg", 0.86));
  context.clearRect(0, 0, canvas.width, canvas.height);
  canvas.width = 1;
  canvas.height = 1;
  if (!blob) throw new Error("capture_unavailable");
  return blob;
}
