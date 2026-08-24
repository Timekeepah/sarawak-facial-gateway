import { describe, expect, it, vi } from "vitest";
import { attachStream, isStreamLive, openCamera, stopCamera, waitForVideoReady } from "./camera";

describe("transient camera handling", () => {
  it("stops every track and clears the video element on reset", () => {
    const stop = vi.fn();
    const stream = { getTracks: () => [{ stop }] } as unknown as MediaStream;
    const video = { srcObject: stream } as HTMLVideoElement;
    stopCamera(stream, video);
    expect(stop).toHaveBeenCalledOnce();
    expect(video.srcObject).toBeNull();
  });

  it("releases the stream when video startup fails", async () => {
    const stop = vi.fn();
    const stream = { getTracks: () => [{ stop }] } as unknown as MediaStream;
    Object.defineProperty(navigator, "mediaDevices", {
      configurable: true,
      value: { getUserMedia: vi.fn().mockResolvedValue(stream) },
    });
    const video = { srcObject: null, play: vi.fn().mockRejectedValue(new Error("play failed")) } as unknown as HTMLVideoElement;
    await expect(openCamera(video)).rejects.toThrow("play failed");
    expect(stop).toHaveBeenCalledOnce();
    expect(video.srcObject).toBeNull();
  });
});

function fakeVideo() {
  const listeners: Record<string, Array<() => void>> = {};
  return {
    videoWidth: 0,
    videoHeight: 0,
    srcObject: null as MediaStream | null,
    play: vi.fn().mockResolvedValue(undefined),
    addEventListener(type: string, handler: () => void) { (listeners[type] ||= []).push(handler); },
    removeEventListener(type: string, handler: () => void) {
      listeners[type] = (listeners[type] || []).filter((entry) => entry !== handler);
    },
    fire(type: string) { (listeners[type] || []).forEach((handler) => handler()); },
  };
}

describe("camera readiness", () => {
  it("resolves only once the video reports real frame dimensions", async () => {
    const video = fakeVideo();
    const pending = waitForVideoReady(video as unknown as HTMLVideoElement, 1000);
    video.videoWidth = 1280;
    video.videoHeight = 720;
    video.fire("loadedmetadata");
    await expect(pending).resolves.toBeUndefined();
  });

  it("fails closed with camera_not_ready when dimensions never arrive", async () => {
    const video = fakeVideo();
    await expect(waitForVideoReady(video as unknown as HTMLVideoElement, 50)).rejects.toThrow("camera_not_ready");
  });

  it("re-binds an open stream after the video element remounts", async () => {
    const video = fakeVideo();
    video.videoWidth = 640;
    video.videoHeight = 480;
    const stream = { getTracks: () => [] } as unknown as MediaStream;
    await attachStream(video as unknown as HTMLVideoElement, stream);
    expect(video.srcObject).toBe(stream);
    expect(video.play).toHaveBeenCalledOnce();
  });

  it("treats ended tracks as not live so a fresh camera is opened", () => {
    const live = { getTracks: () => [{ readyState: "live" }] } as unknown as MediaStream;
    const ended = { getTracks: () => [{ readyState: "ended" }] } as unknown as MediaStream;
    expect(isStreamLive(live)).toBe(true);
    expect(isStreamLive(ended)).toBe(false);
    expect(isStreamLive(null)).toBe(false);
  });
});
