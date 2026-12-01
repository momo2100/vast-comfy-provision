#!/bin/bash
# provision.sh - ตั้งค่า ComfyUI สำหรับสร้างวิดีโอบน Vast.ai (เหมาะกับ RTX 3090 24GB)
#
# ใช้กับ template "ComfyUI" ของ Vast.ai โดยตั้ง env var:
#   PROVISIONING_SCRIPT=<URL แบบ raw ของไฟล์นี้>
# (โฮสต์ใน repo public เท่านั้น และห้ามใส่ secret ในไฟล์นี้)
#
# ตัวเลือก (ตั้งเป็น env var ใน template หรือ Account Settings):
#   INSTALL_WAN5B=1      ติดตั้ง Wan 2.2 TI2V 5B (ภาพ/ข้อความ -> วิดีโอ)      [ค่าเริ่มต้น: 1]
#   INSTALL_S2V=1        ติดตั้ง Wan 2.2 S2V 14B GGUF (ภาพ + เสียง -> วิดีโอ lip-sync) [ค่าเริ่มต้น: 0]
#   S2V_QUANT=Q5_K_M     ระดับ quantization ของ S2V GGUF                      [ค่าเริ่มต้น: Q5_K_M]
#                        เลือกได้: Q2_K Q3_K_S Q3_K_M Q4_0 Q4_K_S Q4_1 Q4_K_M Q5_0 Q5_K_S
#                        Q5_K_M Q5_1 Q6_K Q8_0 (ไฟล์ ~9.5-19.6 GB; Q8_0 อาจตึงบน 24GB)
#   INSTALL_LTX=1        ติดตั้ง LTX-Video 2B distilled (ร่างงานเร็ว)   [ค่าเริ่มต้น: 0]
#   HF_TOKEN=<token>     ใช้เมื่อโหลดโมเดล gated เท่านั้น (ตั้งใน Account Settings ไม่ใช่ในไฟล์นี้)
#
# หมายเหตุ S2V: โมเดลทำงานที่ 16 fps (77 เฟรมต่อช่วง ~4.8 วินาที) และต้องมีไฟล์เสียงเป็นอินพุต
#   ใช้โหลดเดอร์ GGUF จาก ComfyUI-GGUF (โมเดลอยู่ใน models/unet/) และ VAE คือ wan_2.1_vae
#
# สคริปต์รันซ้ำได้ (ข้ามไฟล์ที่ดาวน์โหลดครบแล้ว) และ log อยู่ที่ $WORKSPACE/provision.log

set -eo pipefail

WORKSPACE="${WORKSPACE:-/workspace}"
COMFY="${WORKSPACE}/ComfyUI"
MODELS="${COMFY}/models"
NODES="${COMFY}/custom_nodes"
INSTALL_LTX="${INSTALL_LTX:-0}"
INSTALL_WAN5B="${INSTALL_WAN5B:-1}"
INSTALL_S2V="${INSTALL_S2V:-0}"
S2V_QUANT="${S2V_QUANT:-Q5_K_M}"

exec > >(tee -a "${WORKSPACE}/provision.log") 2>&1
echo "=== provision start: $(date -Is) ==="

# activate venv ของ image Vast (ถ้ามี)
if [ -f /venv/main/bin/activate ]; then
    # shellcheck disable=SC1091
    . /venv/main/bin/activate
fi

# ---------- รายการดาวน์โหลด: "โฟลเดอร์ปลายทาง|URL" ----------
WAN_REPO="https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files"
WAN21_REPO="https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files"

MODEL_LIST=()

if [ "${INSTALL_WAN5B}" = "1" ]; then
    MODEL_LIST+=(
        # Wan 2.2 TI2V 5B (text-to-video และ image-to-video ในโมเดลเดียว)
        "diffusion_models|${WAN_REPO}/diffusion_models/wan2.2_ti2v_5B_fp16.safetensors"
        "vae|${WAN_REPO}/vae/wan2.2_vae.safetensors"
        "text_encoders|${WAN21_REPO}/text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors"
    )
fi

if [ "${INSTALL_S2V}" = "1" ]; then
    case "${S2V_QUANT}" in
        Q2_K|Q3_K_S|Q3_K_M|Q4_0|Q4_K_S|Q4_1|Q4_K_M|Q5_0|Q5_K_S|Q5_K_M|Q5_1|Q6_K|Q8_0) ;;
        *) echo "ERROR: S2V_QUANT='${S2V_QUANT}' ไม่ถูกต้อง (ดูรายการในหัวไฟล์)" >&2; exit 1 ;;
    esac
    MODEL_LIST+=(
        # Wan 2.2 S2V 14B (ภาพ + เสียง -> วิดีโอ) แบบ GGUF จาก QuantStack
        "unet|https://huggingface.co/QuantStack/Wan2.2-S2V-14B-GGUF/resolve/main/Wan2.2-S2V-14B-${S2V_QUANT}.gguf"
        "vae|${WAN_REPO}/vae/wan_2.1_vae.safetensors"
        "audio_encoders|${WAN_REPO}/audio_encoders/wav2vec2_large_english_fp16.safetensors"
        "text_encoders|${WAN21_REPO}/text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors"
    )
fi

if [ "${INSTALL_LTX}" = "1" ]; then
    MODEL_LIST+=(
        "checkpoints|https://huggingface.co/Lightricks/LTX-Video/resolve/main/ltxv-2b-0.9.8-distilled.safetensors"
        "text_encoders|https://huggingface.co/comfyanonymous/flux_text_encoders/resolve/main/t5xxl_fp8_e4m3fn_scaled.safetensors"
    )
fi

# ---------- custom nodes ----------
NODE_LIST=(
    "https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite"  # บันทึก/พรีวิววิดีโอ
    "https://github.com/city96/ComfyUI-GGUF"                    # โหลดโมเดล GGUF (ใช้กับ Wan 2.2 S2V 14B)
)

# ---------- ฟังก์ชัน ----------
download() {
    local dir="$1" url="$2"
    local dest="${MODELS}/${dir}"
    local file="${dest}/$(basename "${url%%\?*}")"
    mkdir -p "${dest}"

    if [ -s "${file}" ] && [ ! -e "${file}.part" ]; then
        echo "skip (exists): ${file}"
        return 0
    fi

    echo "download: ${url}"
    local auth=()
    if [ -n "${HF_TOKEN:-}" ] && [[ "${url}" == https://huggingface.co/* ]]; then
        auth=(-H "Authorization: Bearer ${HF_TOKEN}")
    fi
    # -C - ต่อไฟล์เดิมได้, ลองใหม่เมื่อเครือข่ายหลุด, เขียนลง .part ก่อนแล้วค่อยเปลี่ยนชื่อ
    curl -fL --retry 5 --retry-delay 5 --retry-all-errors -C - \
        "${auth[@]}" -o "${file}.part" "${url}"
    mv "${file}.part" "${file}"
}

install_node() {
    local repo="$1"
    local name
    name="$(basename "${repo}")"
    local path="${NODES}/${name}"
    if [ -d "${path}/.git" ]; then
        echo "update node: ${name}"
        git -C "${path}" pull --ff-only || true
    else
        echo "install node: ${name}"
        git clone --depth 1 "${repo}" "${path}"
    fi
    if [ -f "${path}/requirements.txt" ]; then
        # ไม่ใช้ --upgrade เพื่อไม่ให้ทับ PyTorch ที่ image ติดตั้งไว้
        pip install -r "${path}/requirements.txt" || echo "WARN: requirements ของ ${name} ติดตั้งไม่ครบ"
    fi
}

# ---------- ตรวจเครื่อง ----------
echo "--- GPU ---"
nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv || true
echo "--- ดิสก์ว่าง ---"
df -h "${WORKSPACE}" | tail -n 1

mkdir -p "${NODES}" "${MODELS}"

# ---------- ติดตั้ง ----------
for repo in "${NODE_LIST[@]}"; do
    install_node "${repo%% *}"
done

for item in "${MODEL_LIST[@]}"; do
    download "${item%%|*}" "${item#*|}"
done

# รีสตาร์ท ComfyUI ให้เห็น node และโมเดลใหม่ (ถ้ามี supervisor)
if command -v supervisorctl >/dev/null 2>&1; then
    supervisorctl restart comfyui || true
fi

echo "=== provision done: $(date -Is) ==="
