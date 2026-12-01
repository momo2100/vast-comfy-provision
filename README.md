# vast-comfy-provision

Provisioning script for the Vast.ai **ComfyUI** template, aimed at video generation
on a 24GB GPU (e.g. RTX 3090). It installs a few custom nodes and downloads the
Wan 2.2 TI2V 5B models. Optionally it also installs LTX-Video 2B distilled.

The script contains no secrets and is safe to host publicly.

## What it does

- Installs custom nodes: ComfyUI-VideoHelperSuite, ComfyUI-GGUF
- Downloads into `/workspace/ComfyUI/models/`:
  - `diffusion_models/wan2.2_ti2v_5B_fp16.safetensors`
  - `vae/wan2.2_vae.safetensors`
  - `text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors`
- With `INSTALL_LTX=1`: also `checkpoints/ltxv-2b-0.9.8-distilled.safetensors`
  and `text_encoders/t5xxl_fp8_e4m3fn_scaled.safetensors`
- Safe to re-run: existing files are skipped, partial downloads resume
- Log: `/workspace/provision.log`

It does not include any ComfyUI workflow. Load a Wan 2.2 5B workflow from
ComfyUI's built-in templates.

## Use with Vast.ai

1. Edit the Vast.ai **ComfyUI** template and save it as your own (My Templates).
2. Add an environment variable:

   ```
   PROVISIONING_SCRIPT=https://raw.githubusercontent.com/momo2100/vast-comfy-provision/main/provision.sh
   ```

3. Optional variables: `INSTALL_LTX=1`
4. Set the disk size when creating the instance (100-150 GB suggested). It cannot
   be changed afterwards.
5. Pick an image tag whose CUDA version is not higher than the host's Max CUDA.

## Notes

- Do not put tokens in this repo. For gated models set `HF_TOKEN` in your Vast.ai
  Account Settings, not in the script or the template.
- Ampere GPUs (RTX 3090) have no hardware fp8, so fp8 files save VRAM but do not
  run faster.
- Wan 2.2 needs a recent ComfyUI. If nodes are missing, choose a newer version
  tag in the template.
- Status: syntax-checked only. Not yet tested on a live Vast.ai instance.
