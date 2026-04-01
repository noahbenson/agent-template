# Start with the pytorch notebook!
FROM quay.io/jupyter/pytorch-notebook:python-3.12

# The NB_USER specifies the username, but the group is not specified.
ARG NB_GROUP=users

USER root
# For the jupyterlab-a11y-checker and openclaw, we need nodejs
# installed by conda.
RUN conda install 'nodejs>=22'
# Install OpenClaw.
RUN npm install -g openclaw@latest
# Install ollama.
RUN bash -c 'curl -fsSL https://ollama.com/install.sh | sh'
# Install emacs.
RUN apt-get update && apt-get install -y emacs-nox lsof screen iproute2
# Copy the agent startup script to local/bin.
COPY jupyter/agents-start.sh /usr/local/bin/agents-start.sh
RUN chmod 755 /usr/local/bin/agents-start.sh
# Make global directories for volume data.
RUN mkdir -p /openclaw/workspace /openclaw/config /share \
 && chown ${NB_USER}:${NB_GROUP} /openclaw/workspace /openclaw/config /share

# Fix ownership.
RUN chown -R "${NB_USER}:${NB_GROUP}" "/home/${NB_USER}"
# Fix the permissions
RUN fix-permissions "/home/${NB_USER}"
# Change startup script
ENTRYPOINT ["tini", "-g", "--", "/usr/local/bin/agents-start.sh"]

USER ${NB_USER}
# We want to make sure that our requirements file is satisfied!
COPY requirements.txt requirements.txt
RUN pip install -r requirements.txt
RUN rm requirements.txt

# Emacs configuration.
# Copy the emacs config file.
COPY --chown="${NB_USER}:${NB_GROUP}" jupyter/emacs.el ${HOME}/.emacs
RUN chmod 644 ~/.emacs \
 && mkdir -p ~/.emacs.d/bak \
 && chmod 755 ~/.emacs.d ~/.emacs.d/bak

# Jupyter configuration.
COPY --chown="${NB_USER}:${NB_GROUP}" \
 jupyter/terminal.jupyterlab-settings.json \
 "${HOME}/.jupyter/lab/user-settings/@jupyterlab/terminal-extension/plugin.jupyterlab-settings"

# Make links from the /share, /openclaw/workspace, and /openclaw/config
# directories into home.
RUN ln -s /openclaw/workspace "${HOME}/workspace" \
 && ln -s /openclaw/config "${HOME}/.openclaw" \
 && ln -s /share "${HOME}/share"

# Suppress the Jupyter News dialog box.
RUN jupyter labextension disable \
      "@jupyterlab/apputils-extension:announcements"

