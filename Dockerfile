# --
# Edits have been made by the LLM since the last human review:
#   - package list
#   - storage mount targets
#   - managed Claude settings
ARG BASE_IMAGE=quay.io/jupyter/pytorch-notebook:python-3.13
FROM ${BASE_IMAGE}

# The base image defines NB_USER (jovyan); the group is set here.
ARG NB_GROUP=users
ARG CLAUDE_CODE_VERSION=latest

USER root

# Node is required by Claude Code. Keep it in the base conda environment so
# the `claude` binary and JupyterLab share one Node runtime.
RUN conda install -y -n base 'nodejs>=22' \
 && conda clean -afy

# ttyd backs the "Claude Code" launcher button; Emacs is the user's terminal
# editor inside JupyterLab. The build and scientific tools support compiling
# and testing native extensions and Fortran/MPI/NetCDF projects.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ttyd emacs-nox lsof screen iproute2 ripgrep git socat poppler-utils \
      build-essential gfortran cmake pkg-config jq fd-find \
      libopenmpi-dev openmpi-bin libnetcdf-dev libhdf5-dev \
 && if ! command -v fd >/dev/null 2>&1 && command -v fdfind >/dev/null 2>&1; then \
      ln -s "$(command -v fdfind)" /usr/local/bin/fd; \
    fi \
 && rm -rf /var/lib/apt/lists/*

# Install Claude Code system-wide. The real binary is renamed so that the
# `claude` command can be a small wrapper that points at the key proxy and
# the session config directory. The wrapper holds no secret.
RUN npm install -g --prefix /usr/local \
      "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" \
 && mv /usr/local/bin/claude /usr/local/bin/claude-real \
 && npm cache clean --force
COPY jupyter/claude-wrapper.sh /usr/local/bin/claude
RUN chmod 755 /usr/local/bin/claude

# jovyan must not be able to become root. The Compose service additionally
# sets no-new-privileges, which neutralizes any remaining setuid binary.
RUN rm -f /etc/sudoers.d/jovyan \
 && (chmod u-s /usr/bin/sudo || true)

# Template instructions and skills: baked in as defaults; Compose mounts the
# outer repository's copies over these so edits take effect without a rebuild.
COPY CLAUDE.md /agent/CLAUDE.md
COPY skills /agent/skills

# Jupyter runtime configuration, the Claude Code status line, and the launcher
# entry. The `ServerProxy` section is appended to the main Jupyter server config
# because sections in jupyter_server_config.d are not applied to the proxy's
# Configurable before the extension is instantiated.
COPY jupyter/entrypoint.sh /usr/local/bin/agent-entrypoint.sh
COPY jupyter/claude-terminal.sh /usr/local/bin/claude-terminal.sh
COPY jupyter/statusline.py /usr/local/bin/agent-statusline
COPY jupyter/claude_server_config.py /tmp/claude_server_config.py
RUN printf '\n' >> /etc/jupyter/jupyter_server_config.py \
 && cat /tmp/claude_server_config.py >> /etc/jupyter/jupyter_server_config.py \
 && rm -f /tmp/claude_server_config.py
COPY jupyter/settings.json /usr/local/share/agent/settings.json
COPY jupyter/managed-settings.json /etc/claude-code/managed-settings.json
COPY jupyter/claude-config.json /usr/local/share/agent/claude-config.json
COPY jupyter/claude-icon.svg /usr/local/share/agent/claude-icon.svg
COPY jupyter/themes/high-contrast-black.json /usr/local/share/agent/themes/high-contrast-black.json
COPY jupyter/emacs.el /usr/local/share/agent/emacs.el
COPY jupyter/terminal.jupyterlab-settings.json /usr/local/share/agent/terminal.jupyterlab-settings.json
COPY apptainer/entrypoint.sh /usr/local/bin/agent-apptainer-entrypoint.sh
RUN chmod 755 \
      /usr/local/bin/agent-entrypoint.sh \
      /usr/local/bin/agent-apptainer-entrypoint.sh \
      /usr/local/bin/claude-terminal.sh \
      /usr/local/bin/agent-statusline \
 && mkdir -p /sessions /sock /home/agent /run/keyproxy /.git/modules \
      /cache /store /data /references \
 && chown "${NB_USER}:${NB_GROUP}" /cache /store \
 && chmod 555 /data /references \
 && chmod 644 /usr/local/share/agent/themes/high-contrast-black.json \
 && chmod 644 /etc/claude-code/managed-settings.json

# Build the small JupyterLab extension that groups launcher entries into
# Python / Agent / Other rows, keeps the terminal fallback, and collapses the
# right sidebar after startup.
COPY jupyter/claude-launcher-extension /tmp/claude-launcher-extension
RUN cd /tmp/claude-launcher-extension \
 && npm install --no-audit --no-fund \
 && npm run build \
 && mkdir -p /opt/conda/share/jupyter/labextensions/claude-launcher \
 && cp -a claude_launcher/labextension/. /opt/conda/share/jupyter/labextensions/claude-launcher/ \
 && chown -R "${NB_USER}:${NB_GROUP}" /opt/conda/share/jupyter/labextensions/claude-launcher \
 && rm -rf /tmp/claude-launcher-extension

# Emacs setup (Emacs is available in JupyterLab terminals) and terminal
# appearance.
COPY --chown="${NB_USER}:${NB_GROUP}" jupyter/emacs.el "${HOME}/.emacs"
COPY --chown="${NB_USER}:${NB_GROUP}" \
    jupyter/terminal.jupyterlab-settings.json \
    "${HOME}/.jupyter/lab/user-settings/@jupyterlab/terminal-extension/plugin.jupyterlab-settings"
RUN chmod 644 "${HOME}/.emacs" \
 && mkdir -p "${HOME}/.emacs.d/bak" \
 && chmod 755 "${HOME}/.emacs.d" "${HOME}/.emacs.d/bak" \
 && chown -R "${NB_USER}:${NB_GROUP}" "${HOME}"

# Keep the scientific stack in the base environment: the user runs JupyterLab
# in base and expects code the agent suggests to work there.
USER ${NB_USER}
COPY --chown="${NB_USER}:${NB_GROUP}" requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir -r /tmp/requirements.txt \
 && pip install --no-cache-dir "jupyter-server-proxy>=4.1,<5" \
 && rm -f /tmp/requirements.txt

# Suppress the Jupyter news dialog.
RUN jupyter labextension disable "@jupyterlab/apputils-extension:announcements"

WORKDIR /work
ENTRYPOINT ["tini", "-g", "--", "/usr/local/bin/agent-entrypoint.sh"]
# Clear the base image's CMD so the entrypoint does not receive an extra
# `start-notebook.py` argument. Any explicit `docker compose run ...` command
# is still forwarded to the entrypoint.
CMD []
