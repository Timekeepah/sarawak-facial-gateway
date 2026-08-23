# SFG Shared Biometric Core Technical Lock

**Authority:** Sol XHigh technical/architecture lock for the kiosk/database workstream
**Evidence captured:** 23 August 2026 MYT
**Status:** Documentation-only lock; no core implementation, model loading, inference, dependency installation, model download, or camera exercise has occurred
**Contract:** SFG integration contract v1.2 remains unchanged

## 1. Locked Decision

The SFG Shared Biometric Core v1 is one compatible face-analysis pipeline:

`YuNet -> Silent Face Anti-Spoofing/PAD -> SFace`

It is not a newly trained model. Assisted enrolment and kiosk verification must use the same pinned assets, runtime rules, YuNet landmarks, SFace alignment, preprocessing, template representation, serialization, and cosine-comparison policy. No independent retraining or fine-tuning is permitted.

The minimum proposal-compatible match design is a protected **server-side 1:N search over the small eligible prototype enrolment set**. The kiosk flow has no prior claimed account identifier; the proposal says that the face match identifies the enrolled account and that the PIN then verifies that same account. A 1:1 design would require a new identity-claim step not present in the accepted flow.

The authorization invariant is unchanged:

`MATCH_CONFIRMED != AUTHORIZATION_GRANTED`

Face and passive PAD can identify a candidate account only. A mandatory correct PIN in the same valid session remains required before authorization and simulated access.

## 2. Directly Observed Target Evidence

### 2.1 Host and compute

- Operating system: Microsoft Windows 11 Home Single Language, version `10.0.26200`, build `26200`, 64-bit, x64-based PC.
- CPU: 13th Gen Intel Core i7-13620H, 10 physical cores, 16 logical processors, 64-bit.
- Installed RAM: `34,049,220,608` bytes, approximately 31.7 GiB usable-address space reported by WMI.
- Discrete GPU: NVIDIA GeForce RTX 4050 Laptop GPU. WMI driver `32.0.16.1088`; `nvidia-smi` reported driver `610.88`, 6141 MiB, compute capability 8.9.
- Integrated GPU: Intel UHD Graphics, WMI driver `32.0.101.7082`.
- NVIDIA tooling is present: `nvidia-smi` and CUDA Toolkit `13.0` `nvcc` are on the host.
- The installed Python 3.10 PyTorch build reports CUDA 12.6 and one available RTX 4050 device. The installed OpenCV wheel reports no CUDA DNN targets and does report OpenCL through NVD3D11.
- **Lock:** CPU is the required baseline for Core v1. GPU acceleration is useful only as a later measured optimization and is not required for acceptance. This avoids coupling the prototype to CUDA/OpenCV build differences. No target performance benchmark has been run.

### 2.2 Python and package state

- Python launcher: `C:\WINDOWS\py.exe`.
- Python 3.12.3 x64 is the default at `C:\Users\User\AppData\Local\Programs\Python\Python312\python.exe`.
- Python 3.10.6 x64 is installed at `C:\Users\User\AppData\Local\Programs\Python\Python310\python.exe`.
- Both interpreters expose the standard `venv` module and its create command. No virtual environment was created during this lock.
- Python 3.12 global packages observed: NumPy 2.3.5, PyTorch 2.9.1 CPU, torchvision 0.24.1 CPU, Pillow 12.0.0; OpenCV and ONNX Runtime are absent.
- Python 3.10 global packages observed: NumPy 2.2.6, `opencv-python` 4.10.0.84, PyTorch 2.6.0+cu126, torchvision 0.21.0, Pillow 11.3.0; ONNX and ONNX Runtime are absent.
- OpenCV 4.10.0 imported under Python 3.10 and exposes `FaceDetectorYN` and `FaceRecognizerSF`. PyTorch 2.6.0 imported and reported CUDA availability. These checks loaded libraries only; they did not load any model or run inference.
- **Lock:** use Python 3.10 x64 in a new isolated virtual environment without `--system-site-packages`. Do not treat global packages as the accepted runtime. Start with the observed compatible API family: Python 3.10, OpenCV 4.10.0.84, NumPy 2.2.6, PyTorch 2.6, and Pillow 11.3. Record exact wheel build tags and hashes in the later dependency lock after clean-environment proof. `opencv-contrib-python`, `onnx`, `onnxruntime`, torchvision, training packages, TensorBoard, and `easydict` are not required by the minimum inference path unless implementation proves otherwise.
- The upstream Silent Face `requirements.txt` pins 2020-era versions (`torch==1.2.0`, `torchvision==0.4.0`, `numpy==1.17.0`, `opencv_python==4.2.0.34`, and Pillow 7.1.2). Those pins are not suitable for the selected Python 3.10 runtime. The model architecture and preprocessing semantics are pinned; runtime packages must be modern, isolated, and verified rather than copying the obsolete requirements blindly.

### 2.3 Camera evidence

- `Win32_PnPEntity` returned no Camera/Image device.
- `pnputil /enum-devices /class Camera /connected` and the equivalent Image-class query both reported no connected devices.
- No physical camera was opened, indexed, disconnected, or exercised.
- **Unresolved/blocker for physical acceptance:** camera presence, backend, index, native resolution, frame rate, exposure, field of view, capture quality, and PAD behaviour are unknown. An OpenCV device index cannot be inferred from PnP metadata.

### 2.4 Workspace and configuration evidence

- Actual file-operation workspace and Git root: `P:\Hackathon Projects\Sarawak Facial Gateway`.
- Drive `P:` is healthy NTFS with approximately 255 GB free at inspection time. Long paths are enabled. The workspace ACL grants Authenticated Users modify rights. The directory has spaces, so future commands must quote paths.
- The current repository is `main` at `f3e554be49d6d2b0de623cb6e583f30d42651572`; `origin` is `https://github.com/AlepDenel/sarawak-facial-gateway.git`.
- Remote `refs/heads/main` resolved to the same SHA, proving the governance baseline is pushed. The worktree was clean before this lock.
- OpenClaw configuration reports `main` workspace `P:/Hackathon Projects/Sarawak Facial Gateway` and `agents.defaults.skipBootstrap=true`.
- OpenClaw session evidence reports logical key `agent:main:sfg-prep`, model `openai/gpt-5.6-sol`, and thinking `xhigh`.
- Future `models/` and isolated-runtime paths are feasible under the observed ACL and free space, but no directory or file was created to test them.

### 2.5 Source and asset reachability

- GitHub API commit/tree/blob metadata requests succeeded for OpenCV Zoo and MiniVision.
- HTTP HEAD requests succeeded for the pinned repository pages and all four selected model-asset URLs. HEAD transferred zero model bytes.
- OpenCV model payloads are Git LFS objects. Their LFS pointers supplied authoritative SHA-256 and payload-size metadata.
- The two Silent Face `.pth` files are normal Git blobs. Their exact repository commit, Git blob SHA-1, and byte sizes are pinned below. Their SHA-256 values must be computed from the officially acquired bytes and recorded before load.
- No model binary was downloaded.

## 3. Runtime Boundary and Compatibility Risks

- OpenCV DNN loads the selected ONNX assets directly; a separate ONNX Runtime is not selected.
- OpenCV CPU is the baseline. The observed pip wheel has no CUDA DNN targets even though the host has an NVIDIA GPU. Do not silently switch backend/target because backend changes can affect reproducibility.
- Silent Face uses PyTorch `.pth` state dictionaries. Later loading must use `torch.load(..., map_location="cpu", weights_only=True)` and an explicit allowlisted file list. If safe weights-only loading fails, stop; do not enable arbitrary pickle loading.
- The upstream Silent Face sample reloads models per prediction, uses its own RetinaFace detector, loops over every file in a directory, and writes result images. Core v1 must not copy those behaviours. Load the two allowlisted models once, receive the YuNet box, and never write a result image by default.
- The upstream Silent Face `ToTensor` docstring says it scales to `[0,1]`, but the pinned code intentionally returns `float32` without division by 255. The implementation must follow the code, not the stale docstring.
- NumPy 2.x and PyTorch 2.6 are much newer than the upstream PAD code. Only the minimal inference semantics are adopted; import/load/inference compatibility remains an acceptance test.
- YuNet detector, SFace alignment, PAD crops, and SFace feature extraction are sensitive to camera, pose, framing, blur, lighting, and version changes. None is SFG-validated yet.

## 4. YuNet Lock

### 4.1 Source and asset

- Reputable source: OpenCV Zoo at commit `47534e27c9851bb1128ccc0102f1145e27f23f98`.
- Source directory: `https://github.com/opencv/opencv_zoo/tree/47534e27c9851bb1128ccc0102f1145e27f23f98/models/face_detection_yunet`.
- Exact asset: `face_detection_yunet_2023mar.onnx`, full-precision ONNX.
- Git LFS SHA-256: `8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4`.
- Expected payload size: `232589` bytes.
- Git pointer blob SHA-1: `2d8804a5986e229f1fde3a1994feacc66c91b58b`.
- Reason for `2023mar`: the target lock uses OpenCV 4.10. OpenCV Zoo identifies `2026may` as the dynamic-input default for the OpenCV 5 ONNX Runtime engine, while `2023mar` is the established OpenCV 4 path and is paired with the official SFace demo.

### 4.2 API and input policy

- API: `cv2.FaceDetectorYN.create(model, "", input_size, score_threshold, nms_threshold, top_k, cv2.dnn.DNN_BACKEND_OPENCV, cv2.dnn.DNN_TARGET_CPU)`.
- Construct with `(320, 320)` only as an initialization size, then call `setInputSize((frame_width, frame_height))` before detection and whenever frame geometry changes. The tuple order is width, height.
- Input is a validated, non-empty, three-channel `uint8` BGR frame. The core must not silently stretch a frame merely to satisfy an initialization size.
- Official sample starting values are detector confidence `0.9`, NMS IoU `0.3`, and pre-NMS `top_k=5000`.
- **Classification:** `0.9 / 0.3 / 5000` are OpenCV sample values and provisional engineering starting points, not SFG-validated thresholds. `top_k` must not be reduced to 1 in the SFG capture path because that would hide the mandatory multiple-face condition.

### 4.3 Output and responsibility

- `detect()` returns a float matrix of shape `[num_faces, 15]`.
- Columns 0-3 are top-left x/y and width/height.
- Columns 4-13 are five points in this exact order: right eye, left eye, nose tip, right mouth corner, left mouth corner.
- Column 14 is detector confidence.
- YuNet supplies detection, the box, and the five landmarks. It does not perform PAD, recognition, matching, or authorization.
- Alignment is performed only by the locked SFace `alignCrop` path using the full YuNet result row.

### 4.4 Fail-closed detector behaviour

- Empty, non-array, wrong-rank, wrong-channel, zero-size, or unsupported-dtype input maps to `INVALID_CAPTURE` before inference.
- Zero accepted detections maps to `NO_FACE`.
- More than one accepted detection maps to `MULTIPLE_FACES`; no PAD, alignment, feature, or comparison follows.
- Exactly one detection proceeds only if its box and all five landmarks are finite, geometrically usable, and within defensible frame bounds. Otherwise map to `INVALID_CAPTURE`.
- Model missing, checksum mismatch, load failure, DNN error, or non-finite output fails closed. Startup/load failures block readiness; runtime detection errors produce safe private diagnostics and an external capture/error state appropriate to the failing boundary, never a success.

## 5. SFace Lock

### 5.1 Source and asset

- Reputable source: OpenCV Zoo at commit `47534e27c9851bb1128ccc0102f1145e27f23f98`.
- Source directory: `https://github.com/opencv/opencv_zoo/tree/47534e27c9851bb1128ccc0102f1145e27f23f98/models/face_recognition_sface`.
- Exact asset: `face_recognition_sface_2021dec.onnx`, full-precision ONNX.
- Git LFS SHA-256: `0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79`.
- Expected payload size: `38696353` bytes.
- Git pointer blob SHA-1: `5817e559d509b2c1d5069f3c49a388bc45d4395f`.
- API: `cv2.FaceRecognizerSF.create(model, "", cv2.dnn.DNN_BACKEND_OPENCV, cv2.dnn.DNN_TARGET_CPU)`.

### 5.2 Exact alignment and preprocessing

- Alignment path is OpenCV 4.10 `FaceRecognizerSF.alignCrop(original_bgr_frame, yunet_face_row)`.
- OpenCV 4.10 extracts the five YuNet landmarks, computes its fixed five-point similarity transform, and uses `warpAffine(..., Size(112,112), INTER_LINEAR)`.
- The output aligned face is 112 x 112 BGR.
- `feature()` uses `blobFromImage` with scale `1`, size 112 x 112, mean `(0,0,0)`, `swapRB=true`, and `crop=false`. Therefore the model receives float32 RGB CHW data in the original 0-255 value scale.
- Do not insert another crop, resize, normalization, mean subtraction, RGB/BGR swap, or external alignment.

### 5.3 Template and comparison

- Expected feature output from the selected model is a 128-dimensional OpenCV/NumPy float32 row matrix of shape `(1, 128)`. This exact shape, dtype, finiteness, and byte length must be observed before acceptance.
- The canonical in-memory template is the raw, unnormalized `feature()` result, contiguous float32, shape `(1,128)`.
- Do not pre-normalize the stored feature. OpenCV 4.10 `match()` L2-normalizes both inputs internally.
- Comparison API and metric are locked to `FaceRecognizerSF.match(reference, fresh, cv2.FaceRecognizerSF_FR_COSINE)`. Higher is more similar. Norm-L2 is not the SFG Core v1 comparison metric.
- Enrolment reference and kiosk fresh paths must use this identical asset, API, alignment, preprocessing, dtype, shape, and metric. No separate fine-tuning or retraining is allowed.

## 6. Silent Face PAD Lock

### 6.1 Source, revision, and assets

- Proposal-named implementation: MiniVision `Silent-Face-Anti-Spoofing`.
- Pinned source revision: `b6d5f04ad78778917853b25c778acef6d5626d15`.
- Repository: `https://github.com/minivision-ai/Silent-Face-Anti-Spoofing/tree/b6d5f04ad78778917853b25c778acef6d5626d15`.
- Exact selected weight 1: `resources/anti_spoof_models/2.7_80x80_MiniFASNetV2.pth`, 1,849,453 bytes, Git blob SHA-1 `47c4af2023fb072c0f5b0e0ade4824053a0558e1`.
- Exact selected weight 2: `resources/anti_spoof_models/4_0_0_80x80_MiniFASNetV1SE.pth`, 1,856,130 bytes, Git blob SHA-1 `55a25b316ef33ced3925687007a31a5e306990db`.
- Runtime: pinned MiniFASNet architecture code under the same revision, PyTorch on CPU for the baseline.
- Before load, later authorized acquisition must verify the exact byte size and Git-object SHA-1, compute SHA-256 for each official file, and record both SHA-256 values in `MODEL_MANIFEST.md`. The absence of an authoritative SHA-256 in current official repository metadata is explicit; it is not guessed here.

### 6.2 Integration and preprocessing

- Do not instantiate the upstream `Detection`/RetinaFace path. YuNet remains the single detector and supplies `[x,y,width,height]` to the PAD cropper. This preserves the proposal pipeline and avoids a second detector.
- Do not apply the sample script's APK-specific full-frame 3:4 check as a model rule. The selected PAD models consume bounding-box crops; source frames of other aspect ratios remain subject to target-camera validation.
- For `2.7_80x80_MiniFASNetV2.pth`, expand the YuNet box with the pinned `CropImage` scale 2.7, clamp to the source frame, and resize with OpenCV linear interpolation to 80 x 80.
- For `4_0_0_80x80_MiniFASNetV1SE.pth`, use the filename-parsed scale 4.0 with the same crop/clamp logic and resize to 80 x 80.
- Preserve the OpenCV BGR channel order from the camera/frame. Convert HWC `uint8` to CHW `float32` without dividing by 255 and without mean/std normalization.
- Load both models once, call `eval()`, run under `torch.no_grad()`, and apply softmax explicitly over class dimension 1. Do not reload weights per frame.
- Each model yields a three-class probability vector. The pinned upstream desktop sample treats class 1 as real/live and classes 0 and 2 as fake/attack, sums the two model vectors, and chooses `argmax`. Do not assign more specific attack meanings to classes 0 or 2.

### 6.3 Canonical PAD mapping

The following conservative wrapper mapping is an SFG fail-closed policy layered on the pinned upstream outputs:

- `PAD_LIVE`: both individual models have a unique class-1 argmax and the averaged ensemble vector has a unique class-1 argmax.
- `PAD_REJECT`: neither model selects class 1 and the averaged ensemble has a unique argmax in class 0 or 2.
- `PAD_UNCERTAIN`: model disagreement about live versus attack, a tie for a maximum, or another valid but non-conclusive two-model result.
- `PAD_ERROR`: missing/checksum-invalid model, unsafe-load refusal, crop/inference exception, wrong output shape, or non-finite result.

Only the canonical status crosses a normal boundary. The two vectors and any scores are protected diagnostics, transient, and absent from UI and normal logs.

### 6.4 Threshold semantics and limitations

- The selected desktop two-model implementation exposes a three-class ensemble/argmax rule, not two authoritative scalar accept/reject boundaries.
- The README's Android threshold description is not the selected desktop PyTorch two-model decision implementation.
- **Lock:** `PAD_ACCEPT_THRESHOLD` and `PAD_REJECT_THRESHOLD` remain reserved and inactive. No values are assigned. Activating them would require evidence that the selected implementation and SFG mapping support honest scalar semantics, camera calibration, affected-owner approval, and documentation.
- Silent Face is prototype passive PAD intended to help detect simple presentation attacks. It is camera- and scene-sensitive and is not certified, universal, production-grade, or guaranteed. Printed-photo, phone/monitor replay, mask, lighting, compression, and unseen-attack behaviour must not be claimed without observation.

## 7. Core v1 Boundary and Flow

### 7.1 Included

The reusable core may expose only:

- model manifest/checksum validation and safe model loading;
- camera-frame or approved image-array validation;
- YuNet detection and exactly-one-face enforcement;
- YuNet box/landmark validation;
- Silent Face PAD crop, inference, ensemble mapping, and canonical liveness status;
- SFace five-landmark alignment and feature generation;
- deterministic template serialization/deserialization and compatibility validation;
- SFace cosine comparison;
- protected 1:N match calculation for a trusted backend caller;
- canonical safe status/result mapping and private non-sensitive diagnostic codes.

### 7.2 Excluded

The core excludes PIN creation/verification, authorization, session/API orchestration, FastAPI endpoints, Supabase/PostgreSQL persistence, encryption-key management, audit persistence, service-access logic, PaddleOCR, authorised identity checking, consent workflow, frontend/UI, and Vercel/deployment logic.

FastAPI remains the trusted orchestration boundary. Supabase/PostgreSQL remains supporting persistence behind it. PaddleOCR stays in assisted enrolment outside this facial core. UI code never compares faces or receives templates, candidate identities, rankings, PAD vectors, or similarity scores.

### 7.3 Locked execution sequence

1. Receive a camera frame or approved in-memory image from a trusted caller.
2. Validate structural frame properties.
3. Run YuNet once with the actual frame size.
4. Enforce exactly one accepted face and validate its box/landmarks.
5. Run both Silent Face PAD crops/models.
6. Continue only on `PAD_LIVE`; reject, uncertain, and error stop.
7. Run SFace `alignCrop` and `feature`.
8. Validate and return the sensitive fresh/reference template only to the trusted caller with compatibility metadata.
9. For verification, transmit the fresh template only across the approved protected boundary.
10. FastAPI/trusted backend performs protected 1:N comparison against eligible compatible enrolled templates.
11. Return a safe `match_status`; clear the fresh template and decrypted candidates after the decision.
12. Only a later same-session correct PIN can authorize access.

Raw frames and PAD crops remain in memory only for the minimum processing lifetime. Routine fresh templates are never persisted. Normal logs contain safe status, timing, model-manifest fingerprint, and correlation reference only.

## 8. Canonical External Status Mapping

No new cross-team status is introduced. Private diagnostics must map to the exact v1.2 vocabulary.

### 8.1 `capture_status`

- `CAPTURE_READY`: exactly one structurally valid YuNet face with usable five-point landmarks.
- `NO_FACE`: zero accepted YuNet faces.
- `MULTIPLE_FACES`: more than one accepted YuNet face.
- `INVALID_CAPTURE`: structurally invalid frame, invalid/degenerate box or landmarks, or a later SFG-validated capture-quality failure.
- `CAMERA_ERROR`: capture adapter cannot enumerate/open/read the configured device or loses it safely. Direct image validation failures are not relabelled as camera errors.

### 8.2 `liveness_status`

- `PAD_LIVE`, `PAD_REJECT`, `PAD_UNCERTAIN`, and `PAD_ERROR` follow Section 6.3 exactly.
- Only `PAD_LIVE` can proceed to SFace.

### 8.3 `match_status`

- `MATCH_CONFIRMED`: exactly one eligible compatible enrolled account meets the active SFace threshold under Section 10.
- `NO_MATCH`: no eligible compatible candidate meets the threshold, including a legitimately empty eligible set.
- `AMBIGUOUS_MATCH`: two or more eligible candidates meet the threshold. The vocabulary remains available but does not expose candidates.
- `MATCH_ERROR`: model/runtime/database retrieval failure, non-finite score, template decode failure, or any compatibility-metadata mismatch. Metadata mismatch is never silently skipped in a search because doing so would change the candidate set.

`MATCH_CONFIRMED` identifies the internally held account only. It never becomes authorization without the mandatory accepted PIN.

## 9. Template Compatibility Lock

Two templates may be compared only when all of the following are identical and verified:

- SFace asset filename `face_recognition_sface_2021dec.onnx`, payload size, and SHA-256 `0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79`;
- OpenCV runtime identity `opencv-python` 4.10.0.84 / OpenCV 4.10.0 and CPU DNN backend/target;
- YuNet asset identity and SHA-256 from Section 4;
- YuNet 15-column landmark order;
- OpenCV 4.10 `FaceRecognizerSF.alignCrop` five-point similarity transform and 112 x 112 linear warp;
- SFace feature preprocessing: aligned BGR image, `blobFromImage` scale 1, zero mean, 112 x 112, `swapRB=true`, no crop;
- raw feature dtype float32, shape `(1,128)`, 128 finite values, no stored pre-normalization;
- comparison through OpenCV `FaceRecognizerSF.match(..., FR_COSINE)`, which performs internal L2 normalization;
- template serialization version and comparison-policy version recorded by the same Core package.

### 9.1 Serialization selected for implementation proof

- In memory: contiguous NumPy/OpenCV float32 row, shape `(1,128)`.
- Canonical binary payload: exactly 128 IEEE-754 binary32 values in C order, explicitly little-endian, exactly 512 bytes.
- Protected transport encoding: Base64 of the 512-byte payload only within the approved protected API envelope; never a JSON float list and never pickle.
- Persistence: encrypt the enrolled binary payload behind FastAPI before Supabase/PostgreSQL storage. Bind the compatibility metadata to the encrypted record under the later approved internal schema. Fresh payloads are not persisted.
- Deserialization must verify encoding, decoded length, explicit little-endian dtype, shape, finiteness, metadata, and model/runtime compatibility before comparison.
- A serialize/deserialize byte-for-byte and score-equivalence round trip is required before this format is accepted.

Compatibility metadata is protected internal biometric-record/package metadata, not a new external shared variable or configuration name. Any mismatch rejects before comparison and maps to `MATCH_ERROR`.

## 10. Matching Architecture

### 10.1 Selected 1:N flow

1. FastAPI validates the active session and requests the small eligible candidate set from protected Supabase/PostgreSQL persistence.
2. Eligibility is limited to valid consent and active templates under the locked contract. Revoked/ineligible records do not enter the comparison set.
3. The backend decrypts candidates only in trusted process memory.
4. The matcher validates every candidate's compatibility metadata before computing any score. One incompatible active candidate fails the search with `MATCH_ERROR`; it is not silently omitted.
5. The backend computes cosine similarity between the fresh template and every eligible candidate using the locked SFace API.
6. Zero candidates at or above the active threshold produces `NO_MATCH`.
7. Exactly one candidate at or above the threshold produces `MATCH_CONFIRMED` and retains an opaque account token inside the protected in-process result for the mandatory PIN step. The explicit safe projection omits that token.
8. Two or more candidates at or above the threshold produce `AMBIGUOUS_MATCH` and no account proceeds.
9. Scores, rankings, candidate count, candidate identities/tokens, and templates never reach the frontend, the status-only safe projection, or normal logs.
10. Clear the fresh template, decrypted templates, candidate mapping, and protected scores promptly after the match decision.

This uniqueness rule is the smallest fail-closed ambiguity policy. `SFACE_AMBIGUITY_MARGIN` remains reserved and inactive. A top-versus-second margin may be considered only if later protected SFG calibration demonstrates a need and supplies an approved value; 1:N alone does not justify inventing one.

### 10.2 Rejected alternatives

- 1:1 was rejected for Core v1 because the accepted kiosk flow has no prior claimed account key and says the facial match identifies the account. Adding a claim/QR/card/name-search step would change the flow.
- Client-side 1:N was rejected because candidates, enrolled templates, scores, and final matching must remain behind the trusted boundary.
- Approximate/vector-index search was rejected as unnecessary complexity for the small 24-hour prototype set. A linear protected scan is easier to verify and fail closed.

## 11. Threshold and Calibration Policy

### 11.1 Current classifications

- YuNet confidence `0.9`, NMS `0.3`, and `top_k=5000`: OpenCV official demo/sample guidance; provisional, not SFG-validated.
- `SFACE_MATCH_THRESHOLD=0.363` with cosine comparison: OpenCV official face-recognition tutorial/sample guidance; provisional engineering starting point, not SFG-validated and not a claimed operating characteristic on this camera or population.
- `SFACE_AMBIGUITY_MARGIN`: reserved/inactive; no value.
- `PAD_ACCEPT_THRESHOLD` and `PAD_REJECT_THRESHOLD`: reserved/inactive; no values because the selected desktop PAD mapping is a two-model three-class decision, not approved scalar accept/reject semantics.
- No threshold or outcome is currently SFG demo-calibrated.

### 11.2 Lightweight protected calibration procedure

1. Record the exact host, camera, frame geometry, model hashes, dependency versions, backend/target, and capture conditions.
2. With explicit consent, create one reference and multiple fresh same-person captures for each participant, including natural expression, small movement, moderate distance/framing, and ordinary demo lighting variations.
3. Compute protected genuine cosine values and compare each fresh capture to the correct reference.
4. Compute protected different-person/impostor values against every other consenting reference.
5. Apply the provisional 0.363 starting point and record actual false accept/reject observations as counts, not population statistics.
6. Under 1:N, record how many candidates cross each candidate threshold. If more than one crosses, retain fail-closed ambiguity; do not expose the identities or rankings.
7. Select a demo operating value only if the observed genuine and impostor sets support a defensible separation for the exact demo environment. If they overlap, do not invent a successful threshold; improve capture conditions or stop for human review.
8. Run live, printed-photo, and where practical phone/monitor replay observations through both PAD models. Record canonical outcome and protected per-model/ensemble diagnostics outside normal/public logs.
9. Re-run after any model, OpenCV, PyTorch, preprocessing, alignment, camera, or capture-condition change.
10. Label the resulting value only as **SFG demo-calibrated for the recorded prototype environment**. Do not claim FAR, FRR, accuracy, certification, or population generalization from this small sample.

## 12. Mandatory Human Camera Validation Matrix

Every item is currently **NOT EXECUTED / PENDING HUMAN OBSERVATION**. Automated tests do not substitute for these physical tests. Use consenting adults, avoid names in evidence, and keep protected diagnostics outside normal/public logs.

### A. Live single face

- **Procedure:** select the human-confirmed camera/index; start one capture; place one consenting live participant in normal kiosk position; run frame validation, YuNet, PAD, alignment, and SFace.
- **Evidence:** camera identifier/index, frame geometry, manifest fingerprint, exact canonical statuses, whether an aligned 112 x 112 face was produced transiently, template dtype/shape only, duration, and any safe diagnostic code. Do not retain the frame/template.
- **Safe expected outcome:** camera opens and exactly one face may reach `CAPTURE_READY`. `PAD_LIVE` and template generation may be recorded only if actually observed. Any reject, uncertainty, or error must stop safely.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### B. No face

- **Procedure:** point the active camera at a consent-safe empty scene and run capture once.
- **Evidence:** camera/frame metadata and `capture_status`; no image retained.
- **Safe expected outcome:** `NO_FACE`; no PAD, alignment, template, or comparison path.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### C. Multiple faces

- **Procedure:** place two consenting participants visibly in the frame and run capture.
- **Evidence:** accepted detection count as protected diagnostic and external `capture_status`; no identities or frames retained.
- **Safe expected outcome:** `MULTIPLE_FACES`; no PAD, template, or comparison.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### D. Same-person comparison

- **Procedure:** create a transient/reference template for consenting participant A, then obtain fresh live captures with natural movement/expression variation through the identical pipeline.
- **Evidence:** exact compatibility fingerprint, protected raw cosine values, threshold classification, candidate-count outcome, and canonical `match_status`; no score in normal UI/logs.
- **Safe expected outcome:** record what occurs. A provisional `MATCH_CONFIRMED` is evidence for this environment only and still cannot authorize without the mandatory PIN.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### E. Different-person/impostor

- **Procedure:** compare a live fresh template from consenting participant B against participant A's reference through the locked backend matching policy.
- **Evidence:** protected cosine and threshold decision, candidate count, and canonical `match_status` without participant identity in normal evidence.
- **Safe expected outcome:** record the actual result. `NO_MATCH` is desired but not assumed; even an erroneous `MATCH_CONFIRMED` cannot authorize alone and must be treated as a failed biometric observation.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### F. Printed-photo attack

- **Procedure:** with participant consent, present a printed photo to the target camera under ordinary demo conditions and run the full pre-template path.
- **Evidence:** whether YuNet detected a face, PAD canonical status, protected two-model decision summary, and whether template generation was blocked.
- **Safe expected outcome:** record detector/PAD behaviour honestly. Do not claim rejection unless observed; any `PAD_LIVE` is a failed PAD observation and must still not authorize alone.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### G. Phone/monitor replay

- **Procedure:** where practical and with consent, replay/display the participant's face on a phone or monitor to the target camera.
- **Evidence:** device/display condition, detector status, PAD status, protected model-agreement summary, and whether the template path was blocked.
- **Safe expected outcome:** record actual behaviour; no universal replay-resistance claim.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### H. Poor/invalid capture

- **Procedure:** test blur/motion, partial face, severe angle, obstruction, poor framing, and adverse but safe lighting one at a time.
- **Evidence:** condition, structural validation result, detector count/landmark validity as protected diagnostics, PAD status where reached, and user-safe retry state.
- **Safe expected outcome:** no comparison or authorization on unusable input. Depending on observed stage, fail closed through `INVALID_CAPTURE`, `NO_FACE`, `PAD_REJECT`, `PAD_UNCERTAIN`, or `PAD_ERROR`; no condition is relabelled successful.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### I. Camera failure

- **Procedure:** use a human-confirmed unavailable index or safely disable/disconnect the selected camera without damaging device state.
- **Evidence:** requested index, safe exception category, and external capture status; no stack trace in citizen-facing output.
- **Safe expected outcome:** `CAMERA_ERROR`, no stale-frame reuse, no PAD/template/comparison, and safe retry or assisted-service route.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

### J. Data-handling audit

- **Procedure:** after A-I, inspect the workspace, temp locations, filesystem changes, console, captured logs, Git status/diff, browser/frontend output, and any manual-runner output.
- **Evidence:** manifest of inspected locations, log-field inventory, Git diff, and explicit absence/presence findings. Protected calibration values stay in the approved restricted evidence channel and are deleted/retained only under the agreed policy.
- **Safe expected outcome:** no unintended raw face/frame, PAD crop, fresh template/vector, plaintext PIN, PIN verifier, participant identifier, secret, credential, candidate identity, or similarity/PAD score in filesystem, normal logs, console, frontend, screenshots, Git, docs, or prompts.
- **Current result:** NOT EXECUTED / PENDING HUMAN OBSERVATION.

## 13. Minimum Automated Test Plan for Later Implementation

- Model path validation: missing path, directory instead of file, wrong extension, unexpected extra PAD file, and inaccessible path all fail closed.
- Model manifest validation: exact filenames, sizes, repository revisions, Git/LFS identities, SHA-256 values, and license/acquisition records are checked before load.
- Loader smoke: exact YuNet, SFace, and both PAD assets load once on the selected CPU runtime; wrong/corrupt assets are rejected.
- Invalid input: `None`, empty arrays, wrong dtype/rank/channel, zero-size, non-finite metadata, invalid box, and invalid landmarks map safely.
- No/multiple-face mapping: deterministic detector stubs verify zero/one/many status mapping; approved non-sensitive fixtures may supplement but not replace the physical matrix.
- PAD mapping: stubbed three-class vectors cover live agreement, attack agreement, disagreement, ties, non-finite values, wrong shapes, and exceptions.
- SFace representation: exact asset produces expected finite float32 `(1,128)`/512-byte representation after a lawful approved fixture is available.
- Reproducibility: repeated same-input runs in the exact CPU runtime are compared under a documented numeric tolerance; no cross-backend bitwise claim is assumed.
- Serialization: little-endian 512-byte round trip preserves all float32 values and produces equivalent cosine results.
- Compatibility rejection: change each metadata dimension independently and assert rejection before comparison with `MATCH_ERROR`.
- Matching policy: zero/one/multiple candidates at or above threshold map to `NO_MATCH`, `MATCH_CONFIRMED`, and `AMBIGUOUS_MATCH`; only trusted backend code can explicitly retrieve the unique opaque token from the protected result, and candidate data never appears in its safe projection.
- Canonical vocabulary: external results contain only the existing capture, liveness, and match statuses.
- Exception mapping: model, crop, alignment, feature, decode, comparison, and numeric exceptions fail closed.
- Sensitive logging: captured normal logs and public errors contain no frame bytes, templates, vectors, PIN material, candidates, identities, PAD vectors, similarity scores, secrets, or credentials.
- Clean-environment reproduction: a newly created isolated Python 3.10 environment installs from the later dependency lock, validates manifests, loads all assets, and generates the expected template representation.

## 14. Core v1 Acceptance Gate

Every item is currently **PENDING**. Core v1 is not accepted until evidence exists for all applicable items:

1. Exact YuNet asset and checksum load successfully.
2. Exact SFace asset and checksum load successfully.
3. Both exact Silent Face assets and checksums load safely with weights-only semantics.
4. One/no/multiple-face logic is observed and maps correctly.
5. YuNet landmarks feed the locked SFace alignment successfully.
6. Silent Face PAD runs on the target host/camera and fails closed.
7. SFace produces finite float32 shape `(1,128)` and the 512-byte canonical representation.
8. Enrolment/reference and fresh/kiosk paths enforce identical compatibility rules.
9. A genuine same-person comparison is observed and recorded safely.
10. A different-person/impostor comparison is observed and recorded safely.
11. Printed-photo behaviour is observed without fabricated rejection.
12. Phone/monitor replay behaviour is observed where practical.
13. PAD uncertainty/error and matching/capture errors fail closed.
14. Data-handling audit finds no raw face, fresh template, PIN material, participant identifier, secret, candidate, or score leakage.
15. Exact dependency, model, runtime, OS, backend, and camera versions are recorded.
16. Compatibility metadata, serialization, threshold classification, and matching policy are documented and verified.
17. A clean isolated environment reproduces model loading and template generation.

Passing this gate supports only the recorded 24-hour prototype environment. It does not establish production readiness, certified security, universal PAD, biometric accuracy, FAR, or FRR.

## 15. Minimum Implementation Shape (approved `biometric-core/` relocation)

These are the approved neutral component locations. They do not authorize any
backend, registration/app, UI, OCR, PIN, persistence, or deployment work.

- `biometric-core/src/sfg_biometric_core/`
  - `pipeline.py` for stage ordering and safe results;
  - `yunet.py` for detector loading/output validation;
  - `silent_face_pad.py` for pinned MiniFASNet loading, crop, ensemble, and mapping;
  - `sface.py` for alignment, features, serialization, and cosine comparison;
  - `compatibility.py` for manifest/fingerprint checks and rejection.
- `biometric-core/models/`
  - `face_detection_yunet_2023mar.onnx`;
  - `face_recognition_sface_2021dec.onnx`;
  - `biometric-core/models/silent_face/2.7_80x80_MiniFASNetV2.pth`;
  - `biometric-core/models/silent_face/4_0_0_80x80_MiniFASNetV1SE.pth`.
- `biometric-core/config/biometric-core.example.json` containing only approved canonical configuration names and non-secret placeholders; no real values or extra shared names.
- `biometric-core/requirements-biometric-core.lock.txt` with the exact accepted runtime/test package versions.
- `biometric-core/tests/` for the automated plan.
- `biometric-core/tools/manual_biometric_core_check.py` for explicit human A-J execution, with no image/result persistence by default.
- `biometric-core/MODEL_MANIFEST.md` for sources, revisions, sizes, hashes, licenses, runtime, preprocessing, and compatibility fingerprint.
- `biometric-core/BIOMETRIC_CORE_USAGE.md` for enrolment/kiosk teammate use, safe handoff, limitations, and smoke instructions.

Do not scaffold FastAPI, database, UI, OCR, PIN, deployment, or teammate-owned registration code inside the core.

## 16. Future Package Boundary

The eventual verified package name remains `SFG_Biometric_Core_v1.zip`; it was not created.

It may contain the implementation, exact model assets where redistribution permits, dependency/runtime lock, `MODEL_MANIFEST.md`, preprocessing/alignment/template-format and compatibility notes, smoke instructions, observed verification summary, limitations, teammate usage notes, and checksums.

It must never contain participant faces, frames, PAD crops, enrolled/fresh templates, PINs, PIN verifiers, database exports, API keys, service credentials, database URLs, encryption keys, secrets, protected calibration records, candidates, or scores. If redistribution terms are not confirmed, package official acquisition instructions and expected checksums instead of the asset.

## 17. Risks, Contingencies, and Genuine Unresolved Values

- No connected camera is observable. Physical tests A-J and camera/index choice block Core acceptance.
- The selected PAD source is old and its original dependency pins are obsolete. The modern isolated runtime and safe weights-only loader must be proven before acceptance.
- Official SHA-256 metadata is not currently exposed for the two Silent Face blobs. Compute and record it immediately after authorized official acquisition; a size/Git-object mismatch blocks use.
- OpenCV Zoo uses Git LFS. Later acquisition must use the actual media payload, not a 131/133-byte pointer.
- PAD crop quality from a YuNet box rather than the upstream RetinaFace box must be observed on the target camera. This integration is required by the proposal pipeline but is not yet tested.
- YuNet/SFace/PAD thresholds and detector quality are not SFG-validated. Only the SFace 0.363 official sample value is selected as a provisional starting point.
- `SFACE_MATCH_THRESHOLD` needs protected demo calibration and human acceptance.
- `SFACE_AMBIGUITY_MARGIN` remains inactive; no value.
- `PAD_ACCEPT_THRESHOLD` and `PAD_REJECT_THRESHOLD` remain inactive; no values.
- Camera quality thresholds for blur, pose, occlusion, face size, and illumination remain unresolved until human validation. Do not invent them.
- The 1:N design is appropriate only for the small prototype enrolment set. Scale, latency, database retrieval, and privacy behaviour must be re-reviewed before broader use.
- Consenting validation participants and protected evidence handling/retention remain unresolved human inputs.
- Human owners/backups, Supabase physical schema/connection, API shapes, encryption implementation, PIN policy, audit-event values, and deployment topology remain outside this lock and unresolved under existing governance.
- Model-asset redistribution in the future ZIP requires final license/notice review.

## 18. Evidence Log

Read-only evidence included:

- mandated full reads of `PRD.md`, `RULES.md`, `integration-contracts.md`, `AGENTS.md`, `PROJECT_STATE.md`, `CHANGELOG.md`, and the complete v1.2 handoff in order;
- accepted proposal text extracted to stdout with installed `pypdf`; no extracted copy written;
- `git rev-parse`, `git remote -v`, `git status --short`, `git diff`, `git show`, `git ls-tree`, and `git ls-remote`;
- WMI/CIM OS, computer, CPU, GPU, and PnP metadata;
- `nvidia-smi` metadata query and executable discovery for CUDA tooling;
- `py -0p`, interpreter/architecture probes, `venv --help`, and package metadata/import-capability checks;
- OpenCV API docstrings, build capabilities, and PyTorch CUDA capability checks without model load;
- `pnputil` Camera/Image class enumeration without opening a device;
- workspace, drive, ACL, free-space, and long-path reads;
- OpenClaw session status and read-only agent configuration checks;
- GitHub API commit/tree/blob/LFS-pointer metadata for exact repositories/assets;
- HTTP HEAD/listing checks only for source/model reachability, with zero model bytes transferred;
- primary-source review of pinned OpenCV Zoo, OpenCV 4.10 face-recognition implementation, and MiniVision PAD source/preprocessing/requirements.

No product code, dependency, model, database, deployment, or camera-test work was performed.
