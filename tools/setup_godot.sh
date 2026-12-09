#!/usr/bin/env bash
# Installe Godot (édition standard) + les export templates depuis les releases officielles GitHub,
# après vérification SHA-512. Sans sudo. Idempotent : ne refait rien si la version est déjà installée.
# Usage : tools/setup_godot.sh [version]   (défaut : version ci-dessous)
set -euo pipefail

VERSION="${1:-4.7.2}"
TAG="${VERSION}-stable"
BASE_URL="https://github.com/godotengine/godot/releases/download/${TAG}"
BIN_ZIP="Godot_v${TAG}_linux.x86_64.zip"
TPZ="Godot_v${TAG}_export_templates.tpz"

OPT_DIR="${HOME}/.local/opt/godot/${VERSION}"
BIN_PATH="${OPT_DIR}/Godot_v${TAG}_linux.x86_64"
LINK="${HOME}/.local/bin/godot4"
TPL_DIR="${HOME}/.local/share/godot/export_templates/${VERSION}.stable"

if [[ -x "${BIN_PATH}" && -f "${TPL_DIR}/version.txt" ]]; then
  echo "Godot ${TAG} déjà installé."
else
  WORK="$(mktemp -d)"
  trap 'rm -rf "${WORK}"' EXIT
  cd "${WORK}"

  echo "Téléchargement de ${TAG}..."
  curl -fL --retry 3 -o SHA512-SUMS.txt "${BASE_URL}/SHA512-SUMS.txt"
  curl -fL --retry 3 -o "${BIN_ZIP}" "${BASE_URL}/${BIN_ZIP}"
  curl -fL --retry 3 -o "${TPZ}" "${BASE_URL}/${TPZ}"

  echo "Vérification SHA-512..."
  grep -E "  (${BIN_ZIP}|${TPZ})$" SHA512-SUMS.txt > to_check.txt
  [[ "$(wc -l < to_check.txt)" -eq 2 ]] || { echo "Sommes SHA-512 introuvables pour ${TAG}" >&2; exit 1; }
  sha512sum -c to_check.txt

  mkdir -p "${OPT_DIR}" "${TPL_DIR}" "$(dirname "${LINK}")"
  unzip -oq "${BIN_ZIP}" -d "${OPT_DIR}"
  chmod +x "${BIN_PATH}"

  unzip -oq "${TPZ}" -d tpl
  cp -r tpl/templates/. "${TPL_DIR}/"
fi

ln -sfn "${BIN_PATH}" "${LINK}"
echo "Installé : $("${LINK}" --version)"
echo "Templates : ${TPL_DIR} ($(cat "${TPL_DIR}/version.txt"))"
