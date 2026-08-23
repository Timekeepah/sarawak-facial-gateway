import { describe, expect, it, vi } from "vitest";
import { openCamera, stopCamera } from "./camera";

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
