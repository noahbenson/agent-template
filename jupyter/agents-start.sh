#! /bin/bash

# Start a screen instance...
screen -dmS openclaw /bin/bash -c "openclaw gateway"

# Then start jupyter.
exec /usr/local/bin/start-notebook.sh
